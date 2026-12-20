import 'package:shilphub/core/constants/app_enums.dart';

/// Mirrors the `jobs` table using safe public column projections.
class JobModel {
  const JobModel({
    required this.id,
    required this.contractorId,
    required this.contractorName,
    required this.title,
    required this.description,
    required this.requiredSkills,
    required this.salary,
    required this.salaryUnit,
    required this.location,
    required this.workersRequired,
    required this.startDate,
    required this.duration,
    required this.status,
    required this.createdAt,
    this.contractorVerified = false,
    this.latitude,
    this.longitude,
    this.distanceKm,
    this.archivedAt,
    this.applicantsCount = 0,
  });

  final String id;
  final String contractorId;
  final String contractorName;
  final bool contractorVerified;
  final String title;
  final String description;
  final List<String> requiredSkills;
  final double salary;
  final String salaryUnit;
  final String location;
  final int workersRequired;
  final DateTime startDate;
  final String duration;
  final JobStatus status;
  final DateTime createdAt;

  /// Approximate public discovery coordinates (`approx_latitude`/`approx_longitude`)
  /// when loaded from Supabase; exact coordinates are never selected publicly.
  final double? latitude;
  final double? longitude;

  /// Straight-line PostGIS distance in kilometres from `find_nearby_jobs`.
  final double? distanceKm;

  final DateTime? archivedAt;
  final int applicantsCount;

  bool get isArchived => archivedAt != null;

  static String formatSqlDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Parses a row from `jobs` joined with safe `get_marketplace_profiles()`.
  factory JobModel.fromSupabase(
    Map<String, dynamic> json, {
    Map<String, dynamic>? publicProfile,
    double? distanceKm,
    int? applicantsCount,
  }) {
    final rawSkills = json['required_skills'] as List<dynamic>? ?? const [];
    final company = publicProfile?['company_name'] as String?;
    final fullName = publicProfile?['full_name'] as String?;
    final displayContractor = (company != null && company.trim().isNotEmpty)
        ? company.trim()
        : (fullName ?? (json['contractor_name'] as String?) ?? 'Contractor');

    return JobModel(
      id: json['id'] as String,
      contractorId: json['contractor_id'] as String,
      contractorName: displayContractor,
      contractorVerified: (publicProfile?['is_verified'] as bool?) ?? false,
      title: json['title'] as String,
      description: (json['description'] as String?) ?? '',
      requiredSkills: rawSkills
          .map((e) => e.toString())
          .toList(growable: false),
      salary: (json['salary'] as num).toDouble(),
      salaryUnit: (json['salary_unit'] as String?) ?? 'day',
      location: (json['location'] as String?) ?? '',
      workersRequired: (json['workers_required'] as num?)?.toInt() ?? 1,
      startDate: DateTime.parse(json['start_date'] as String),
      duration: (json['duration'] as String?) ?? '',
      status: JobStatus.fromDb((json['status'] as String?) ?? 'open'),
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      latitude: (json['approx_latitude'] as num?)?.toDouble(),
      longitude: (json['approx_longitude'] as num?)?.toDouble(),
      distanceKm: distanceKm ?? (json['distance_km'] as num?)?.toDouble(),
      archivedAt: json['archived_at'] != null
          ? DateTime.tryParse(json['archived_at'] as String)
          : null,
      applicantsCount:
          applicantsCount ?? (json['applicants_count'] as num?)?.toInt() ?? 0,
    );
  }

  /// Explicitly whitelisted INSERT columns matching migration 008 grants.
  Map<String, dynamic> toInsertPayload() => {
    'contractor_id': contractorId,
    'title': title.trim(),
    'description': description.trim(),
    'required_skills': requiredSkills,
    'salary': salary,
    'salary_unit': salaryUnit,
    'location': location.trim(),
    'workers_required': workersRequired,
    'start_date': formatSqlDate(startDate),
    'duration': duration.trim(),
    'status': status.dbValue,
    if (latitude != null && longitude != null) 'latitude': latitude,
    if (latitude != null && longitude != null) 'longitude': longitude,
  };

  /// Explicitly whitelisted UPDATE columns matching migration 008 grants.
  Map<String, dynamic> toUpdatePayload() => {
    'title': title.trim(),
    'description': description.trim(),
    'required_skills': requiredSkills,
    'salary': salary,
    'salary_unit': salaryUnit,
    'location': location.trim(),
    'workers_required': workersRequired,
    'start_date': formatSqlDate(startDate),
    'duration': duration.trim(),
    'status': status.dbValue,
    if (latitude != null && longitude != null) 'latitude': latitude,
    if (latitude != null && longitude != null) 'longitude': longitude,
  };

  factory JobModel.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['required_skills'] as List<dynamic>? ?? const [];
    return JobModel(
      id: json['id'] as String,
      contractorId: json['contractor_id'] as String,
      contractorName: (json['contractor_name'] as String?) ?? 'Contractor',
      title: json['title'] as String,
      description: (json['description'] as String?) ?? '',
      requiredSkills: rawSkills.map((e) => e.toString()).toList(),
      salary: (json['salary'] as num).toDouble(),
      salaryUnit: (json['salary_unit'] as String?) ?? 'day',
      location: (json['location'] as String?) ?? '',
      workersRequired: (json['workers_required'] as num?)?.toInt() ?? 1,
      startDate: DateTime.parse(json['start_date'] as String),
      duration: (json['duration'] as String?) ?? '',
      status: JobStatus.fromDb((json['status'] as String?) ?? 'open'),
      createdAt: DateTime.parse(json['created_at'] as String),
      applicantsCount: (json['applicants_count'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'contractor_id': contractorId,
    'title': title,
    'description': description,
    'required_skills': requiredSkills,
    'salary': salary,
    'salary_unit': salaryUnit,
    'location': location,
    'workers_required': workersRequired,
    'start_date': formatSqlDate(startDate),
    'duration': duration,
    'status': status.dbValue,
    'created_at': createdAt.toIso8601String(),
  };
}

/// Mirrors the `job_applications` table.
class JobApplicationModel {
  const JobApplicationModel({
    required this.id,
    required this.jobId,
    required this.workerId,
    required this.workerName,
    required this.coverNote,
    required this.status,
    required this.createdAt,
    this.jobTitle,
    this.jobLocation,
    this.workerSkills = const [],
    this.workerExperienceYears,
  });

  final String id;
  final String jobId;
  final String workerId;
  final String workerName;
  final String coverNote;
  final ApplicationStatus status;
  final DateTime createdAt;
  final String? jobTitle;
  final String? jobLocation;
  final List<String> workerSkills;
  final int? workerExperienceYears;

  factory JobApplicationModel.fromSupabase(
    Map<String, dynamic> json, {
    String? workerName,
    List<String>? workerSkills,
    int? workerExperienceYears,
    String? jobTitle,
    String? jobLocation,
  }) {
    return JobApplicationModel(
      id: json['id'] as String,
      jobId: json['job_id'] as String,
      workerId: json['worker_id'] as String,
      workerName: workerName ?? (json['worker_name'] as String?) ?? 'Worker',
      coverNote: (json['cover_note'] as String?) ?? '',
      status: ApplicationStatus.fromDb(
        (json['status'] as String?) ?? 'pending',
      ),
      createdAt: DateTime.parse(json['created_at'] as String),
      jobTitle: jobTitle,
      jobLocation: jobLocation,
      workerSkills: workerSkills ?? const [],
      workerExperienceYears: workerExperienceYears,
    );
  }

  factory JobApplicationModel.fromJson(Map<String, dynamic> json) {
    return JobApplicationModel(
      id: json['id'] as String,
      jobId: json['job_id'] as String,
      workerId: json['worker_id'] as String,
      workerName: (json['worker_name'] as String?) ?? 'Worker',
      coverNote: (json['cover_note'] as String?) ?? '',
      status: ApplicationStatus.fromDb(
        (json['status'] as String?) ?? 'pending',
      ),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'job_id': jobId,
    'worker_id': workerId,
    'cover_note': coverNote,
    'status': status.dbValue,
    'created_at': createdAt.toIso8601String(),
  };
}
