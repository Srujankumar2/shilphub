import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/models/worker_profile_model.dart';
import 'package:shilphub/repositories/interfaces/marketplace_repositories.dart';
import 'package:shilphub/repositories/supabase/supabase_marketplace_helpers.dart';

/// Explicit safe column projection matching migration 008 least-privilege grants.
/// Never requests exact `latitude`, `longitude`, `geo_point`, or `approx_geo_point`.
const String _kWorkerSafeColumns =
    'id, profile_id, skills, experience_years, expected_wage, wage_unit, '
    'location, service_radius_km, is_available, bio, rating, completed_jobs, '
    'approx_latitude, approx_longitude, archived_at, created_at, updated_at';

class SupabaseWorkerRepository implements WorkerRepository {
  SupabaseWorkerRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<WorkerProfileModel>> getWorkers({
    String? query,
    String? skill,
    bool? availableOnly,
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
          'find_nearby_workers',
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
          .from('worker_profiles')
          .select(_kWorkerSafeColumns)
          .isFilter('archived_at', null);

      if (orderedIds != null) {
        req = req.inFilter('id', orderedIds);
      }
      if (availableOnly == true) {
        req = req.eq('is_available', true);
      }
      if (skill != null && skill.isNotEmpty) {
        req = req.contains('skills', [skill]);
      }

      final data = await req.order('created_at', ascending: false);
      final rows = (data as List<dynamic>).whereType<Map<String, dynamic>>();
      final profiles = await fetchPublicProfileMap(_client);

      final result = rows
          .map(
            (row) => WorkerProfileModel.fromSupabase(
              row,
              publicProfile: profiles[row['profile_id']],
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
      return result.where((w) {
        final haystack =
            '${w.fullName} ${w.location} ${w.skills.join(' ')} ${w.bio ?? ''}'
                .toLowerCase();
        return haystack.contains(q);
      }).toList();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load workers: $error');
    }
  }

  @override
  Future<WorkerProfileModel?> getWorkerById(String id) async {
    try {
      final row = await _client
          .from('worker_profiles')
          .select(_kWorkerSafeColumns)
          .eq('id', id)
          .maybeSingle();
      if (row == null) return null;
      final profiles = await fetchPublicProfileMap(_client);
      return WorkerProfileModel.fromSupabase(
        row,
        publicProfile: profiles[row['profile_id']],
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load worker profile: $error');
    }
  }

  @override
  Future<WorkerProfileModel?> getMyWorkerProfile(String profileId) async {
    try {
      final row = await _client
          .from('worker_profiles')
          .select(_kWorkerSafeColumns)
          .eq('profile_id', profileId)
          .maybeSingle();
      if (row == null) return null;
      final profiles = await fetchPublicProfileMap(_client);
      return WorkerProfileModel.fromSupabase(
        row,
        publicProfile: profiles[profileId],
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load your worker profile: $error');
    }
  }

  @override
  Future<WorkerProfileModel> createWorkerProfile(
    WorkerProfileModel worker,
  ) async {
    try {
      final row = await _client
          .from('worker_profiles')
          .insert(worker.toInsertPayload())
          .select(_kWorkerSafeColumns)
          .single();
      final profiles = await fetchPublicProfileMap(_client);
      return WorkerProfileModel.fromSupabase(
        row,
        publicProfile: profiles[worker.profileId],
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to create worker profile: $error');
    }
  }

  @override
  Future<WorkerProfileModel> updateWorkerProfile(
    WorkerProfileModel worker,
  ) async {
    try {
      final row = await _client
          .from('worker_profiles')
          .update(worker.toUpdatePayload())
          .eq('id', worker.id)
          .select(_kWorkerSafeColumns)
          .maybeSingle();
      if (row == null) {
        throw const UnauthorizedException(
          'Worker profile update was rejected. Verify ownership and active account status.',
        );
      }
      final profiles = await fetchPublicProfileMap(_client);
      return WorkerProfileModel.fromSupabase(
        row,
        publicProfile: profiles[worker.profileId],
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to update worker profile: $error');
    }
  }
}
