import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/models/job_model.dart';
import 'package:shilphub/repositories/interfaces/marketplace_repositories.dart';
import 'package:shilphub/repositories/supabase/supabase_marketplace_helpers.dart';

/// Explicit safe column projection matching migration 008 least-privilege grants.
/// Never requests exact `latitude`, `longitude`, `geo_point`, or `approx_geo_point`.
const String _kJobSafeColumns =
    'id, contractor_id, title, description, required_skills, salary, salary_unit, '
    'location, workers_required, start_date, duration, status, '
    'approx_latitude, approx_longitude, archived_at, created_at, updated_at';

const String _kApplicationColumns =
    'id, job_id, worker_id, cover_note, status, created_at, updated_at';

class SupabaseJobRepository implements JobRepository {
  SupabaseJobRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<JobModel>> getJobs({
    String? query,
    String? skill,
    JobStatus? status,
    double? nearLat,
    double? nearLng,
    double? maxRadiusKm,
  }) async {
    try {
      final useNearbyRpc =
          nearLat != null && nearLng != null && maxRadiusKm != null;
      final distanceById = <String, double>{};
      List<String>? orderedIds;

      if (useNearbyRpc) {
        final rpcRes = await _client.rpc<dynamic>(
          'find_nearby_jobs',
          params: {
            'p_lat': nearLat,
            'p_lng': nearLng,
            'p_radius_km': maxRadiusKm,
            'p_skill': (skill != null && skill.isNotEmpty) ? skill : null,
          },
        );
        final rpcRows = (rpcRes as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList(growable: false);
        if (rpcRows.isEmpty) return const [];
        orderedIds = [];
        for (final row in rpcRows) {
          final id = row['id'] as String;
          orderedIds.add(id);
          final d = (row['distance_km'] as num?)?.toDouble();
          if (d != null) distanceById[id] = d;
        }
      }

      var req = _client
          .from('jobs')
          .select(_kJobSafeColumns)
          .isFilter('archived_at', null);

      if (orderedIds != null) {
        req = req.inFilter('id', orderedIds);
      }
      if (status != null) {
        req = req.eq('status', status.dbValue);
      }
      if (skill != null && skill.isNotEmpty) {
        req = req.contains('required_skills', [skill]);
      }

      final data = await req.order('created_at', ascending: false);
      final rows = (data as List<dynamic>).whereType<Map<String, dynamic>>();
      final profiles = await fetchPublicProfileMap(_client);

      final result = rows
          .map(
            (row) => JobModel.fromSupabase(
              row,
              publicProfile: profiles[row['contractor_id']],
              distanceKm: distanceById[row['id']],
            ),
          )
          .toList();

      if (orderedIds != null) {
        final orderIndex = {
          for (var i = 0; i < orderedIds.length; i++) orderedIds[i]: i,
        };
        result.sort(
          (a, b) => (orderIndex[a.id] ?? 999999).compareTo(
            orderIndex[b.id] ?? 999999,
          ),
        );
      }

      final q = (query ?? '').trim().toLowerCase();
      if (q.isEmpty) return result;
      return result.where((j) {
        final haystack =
            '${j.title} ${j.description} ${j.location} ${j.contractorName} ${j.requiredSkills.join(' ')}'
                .toLowerCase();
        return haystack.contains(q);
      }).toList();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load jobs: $error');
    }
  }

  @override
  Future<JobModel?> getJobById(String id) async {
    try {
      final row = await _client
          .from('jobs')
          .select(_kJobSafeColumns)
          .eq('id', id)
          .maybeSingle();
      if (row == null) return null;
      final profiles = await fetchPublicProfileMap(_client);
      return JobModel.fromSupabase(
        row,
        publicProfile: profiles[row['contractor_id']],
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load job details: $error');
    }
  }

  @override
  Future<List<JobModel>> getMyJobs(String contractorId) async {
    try {
      final data = await _client
          .from('jobs')
          .select(_kJobSafeColumns)
          .eq('contractor_id', contractorId)
          .isFilter('archived_at', null)
          .order('created_at', ascending: false);
      final rows = (data as List<dynamic>).whereType<Map<String, dynamic>>();
      final profiles = await fetchPublicProfileMap(_client);
      return rows
          .map(
            (row) => JobModel.fromSupabase(
              row,
              publicProfile: profiles[row['contractor_id']],
            ),
          )
          .toList();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load your jobs: $error');
    }
  }

  @override
  Future<JobModel> createJob(JobModel job) async {
    try {
      final row = await _client
          .from('jobs')
          .insert(job.toInsertPayload())
          .select(_kJobSafeColumns)
          .single();
      final profiles = await fetchPublicProfileMap(_client);
      return JobModel.fromSupabase(
        row,
        publicProfile: profiles[job.contractorId],
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to post job: $error');
    }
  }

  @override
  Future<JobModel> updateJob(JobModel job) async {
    try {
      final row = await _client
          .from('jobs')
          .update(job.toUpdatePayload())
          .eq('id', job.id)
          .select(_kJobSafeColumns)
          .maybeSingle();
      if (row == null) {
        throw const UnauthorizedException(
          'Job update was rejected. Verify ownership and active account status.',
        );
      }
      final profiles = await fetchPublicProfileMap(_client);
      return JobModel.fromSupabase(
        row,
        publicProfile: profiles[row['contractor_id']],
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to update job: $error');
    }
  }

  @override
  Future<void> archiveJob(String jobId) async {
    try {
      final row = await _client
          .from('jobs')
          .update({
            'archived_at': DateTime.now().toUtc().toIso8601String(),
            'status': JobStatus.closed.dbValue,
          })
          .eq('id', jobId)
          .select('id')
          .maybeSingle();
      if (row == null) {
        throw const UnauthorizedException(
          'Job archival was rejected. Verify ownership and active account status.',
        );
      }
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to archive job: $error');
    }
  }

  @override
  Future<List<JobApplicationModel>> getApplicationsForJob(String jobId) async {
    try {
      final data = await _client
          .from('job_applications')
          .select(_kApplicationColumns)
          .eq('job_id', jobId)
          .order('created_at', ascending: false);
      final rows = (data as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
      if (rows.isEmpty) return const [];

      final workerIds = rows
          .map((r) => r['worker_id'] as String)
          .toSet()
          .toList();

      final wpData = await _client
          .from('worker_profiles')
          .select('id, profile_id, skills, experience_years')
          .inFilter('id', workerIds);
      final wpById = {
        for (final wp
            in (wpData as List<dynamic>).whereType<Map<String, dynamic>>())
          wp['id'] as String: wp,
      };
      final profiles = await fetchPublicProfileMap(_client);

      return rows.map((row) {
        final wp = wpById[row['worker_id']];
        final prof = wp != null ? profiles[wp['profile_id']] : null;
        final rawSkills = wp?['skills'] as List<dynamic>? ?? const [];
        return JobApplicationModel.fromSupabase(
          row,
          workerName: prof?['full_name'] as String?,
          workerSkills: rawSkills.map((e) => e.toString()).toList(),
          workerExperienceYears: (wp?['experience_years'] as num?)?.toInt(),
        );
      }).toList();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load job applications: $error');
    }
  }

  @override
  Future<List<JobApplicationModel>> getMyApplications(
    String workerProfileId,
  ) async {
    try {
      final data = await _client
          .from('job_applications')
          .select(_kApplicationColumns)
          .eq('worker_id', workerProfileId)
          .order('created_at', ascending: false);
      final rows = (data as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
      if (rows.isEmpty) return const [];

      final jobIds = rows.map((r) => r['job_id'] as String).toSet().toList();
      final jobData = await _client
          .from('jobs')
          .select('id, title, location')
          .inFilter('id', jobIds);
      final jobById = {
        for (final j
            in (jobData as List<dynamic>).whereType<Map<String, dynamic>>())
          j['id'] as String: j,
      };

      return rows.map((row) {
        final j = jobById[row['job_id']];
        return JobApplicationModel.fromSupabase(
          row,
          jobTitle: j?['title'] as String?,
          jobLocation: j?['location'] as String?,
        );
      }).toList();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load your applications: $error');
    }
  }

  @override
  Future<JobApplicationModel> applyToJob({
    required String jobId,
    required String workerId,
    required String coverNote,
  }) async {
    try {
      // RLS enforces active worker role, owning worker_profiles.id, and status = 'pending'.
      final row = await _client
          .from('job_applications')
          .insert({
            'job_id': jobId,
            'worker_id': workerId,
            'cover_note': coverNote.trim(),
            'status': ApplicationStatus.pending.dbValue,
          })
          .select(_kApplicationColumns)
          .single();
      return JobApplicationModel.fromSupabase(row);
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to submit application: $error');
    }
  }

  @override
  Future<void> updateApplicationStatus({
    required String applicationId,
    required ApplicationStatus status,
  }) async {
    try {
      final row = await _client
          .from('job_applications')
          .update({'status': status.dbValue})
          .eq('id', applicationId)
          .select('id')
          .maybeSingle();
      if (row == null) {
        throw const UnauthorizedException(
          'Only the job owner contractor (or active Super Admin) can update application status.',
        );
      }
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to update application status: $error');
    }
  }
}
