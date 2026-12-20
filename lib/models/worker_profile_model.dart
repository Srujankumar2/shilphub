/// Mirrors the `worker_profiles` table joined with safe public profile info
/// returned by `public.get_marketplace_profiles()`.
class WorkerProfileModel {
  const WorkerProfileModel({
    required this.id,
    required this.profileId,
    required this.fullName,
    required this.skills,
    required this.experienceYears,
    required this.expectedWage,
    required this.wageUnit,
    required this.location,
    required this.isAvailable,
    required this.phoneNumber,
    this.serviceRadiusKm = 25,
    this.isVerified = false,
    this.bio,
    this.avatarUrl,
    this.latitude,
    this.longitude,
    this.distanceKm,
    this.rating = 0,
    this.completedJobs = 0,
    this.archivedAt,
  });

  final String id;
  final String profileId;
  final String fullName;
  final List<String> skills;
  final int experienceYears;
  final double expectedWage;
  final String wageUnit;
  final String location;
  final int serviceRadiusKm;
  final bool isAvailable;
  final bool isVerified;

  /// Only populated in offline mock mode; never exposed publicly via Supabase.
  final String phoneNumber;
  final String? bio;
  final String? avatarUrl;

  /// Approximate public discovery coordinates (`approx_latitude`/`approx_longitude`)
  /// when loaded from Supabase; exact coordinates are never selected publicly.
  final double? latitude;
  final double? longitude;

  /// Straight-line PostGIS distance in kilometres from `find_nearby_workers`.
  final double? distanceKm;

  final double rating;
  final int completedJobs;
  final DateTime? archivedAt;

  /// Parses a row from `worker_profiles` using safe column projections.
  factory WorkerProfileModel.fromSupabase(
    Map<String, dynamic> json, {
    Map<String, dynamic>? publicProfile,
    double? distanceKm,
  }) {
    final rawSkills = json['skills'] as List<dynamic>? ?? const [];
    return WorkerProfileModel(
      id: json['id'] as String,
      profileId: json['profile_id'] as String,
      fullName:
          (publicProfile?['full_name'] as String?) ??
          (json['full_name'] as String?) ??
          'ShilpHub Worker',
      skills: rawSkills.map((e) => e.toString()).toList(growable: false),
      experienceYears: (json['experience_years'] as num?)?.toInt() ?? 0,
      expectedWage: (json['expected_wage'] as num?)?.toDouble() ?? 0,
      wageUnit: (json['wage_unit'] as String?) ?? 'day',
      location:
          (json['location'] as String?) ??
          (publicProfile?['location'] as String?) ??
          '',
      serviceRadiusKm: (json['service_radius_km'] as num?)?.toInt() ?? 25,
      isAvailable: (json['is_available'] as bool?) ?? true,
      isVerified: (publicProfile?['is_verified'] as bool?) ?? false,
      phoneNumber: '',
      bio: json['bio'] as String?,
      avatarUrl: publicProfile?['avatar_url'] as String?,
      latitude: (json['approx_latitude'] as num?)?.toDouble(),
      longitude: (json['approx_longitude'] as num?)?.toDouble(),
      distanceKm: distanceKm ?? (json['distance_km'] as num?)?.toDouble(),
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      completedJobs: (json['completed_jobs'] as num?)?.toInt() ?? 0,
      archivedAt: json['archived_at'] != null
          ? DateTime.tryParse(json['archived_at'] as String)
          : null,
    );
  }

  /// Explicitly whitelisted INSERT columns matching migration 008 grants.
  /// Never writes `rating`, `completed_jobs`, `geo_point`, or `approx_*`.
  Map<String, dynamic> toInsertPayload() => {
    'profile_id': profileId,
    'skills': skills,
    'experience_years': experienceYears,
    'expected_wage': expectedWage,
    'wage_unit': wageUnit,
    'location': location.trim(),
    'service_radius_km': serviceRadiusKm,
    'is_available': isAvailable,
    'bio': (bio?.trim().isEmpty ?? true) ? null : bio!.trim(),
    if (latitude != null && longitude != null) 'latitude': latitude,
    if (latitude != null && longitude != null) 'longitude': longitude,
  };

  /// Explicitly whitelisted UPDATE columns matching migration 008 grants.
  Map<String, dynamic> toUpdatePayload() => {
    'skills': skills,
    'experience_years': experienceYears,
    'expected_wage': expectedWage,
    'wage_unit': wageUnit,
    'location': location.trim(),
    'service_radius_km': serviceRadiusKm,
    'is_available': isAvailable,
    'bio': (bio?.trim().isEmpty ?? true) ? null : bio!.trim(),
    if (latitude != null && longitude != null) 'latitude': latitude,
    if (latitude != null && longitude != null) 'longitude': longitude,
  };

  factory WorkerProfileModel.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['skills'] as List<dynamic>? ?? const [];
    return WorkerProfileModel(
      id: json['id'] as String,
      profileId: json['profile_id'] as String,
      fullName: (json['full_name'] as String?) ?? 'Worker',
      skills: rawSkills.map((e) => e.toString()).toList(),
      experienceYears: (json['experience_years'] as num?)?.toInt() ?? 0,
      expectedWage: (json['expected_wage'] as num?)?.toDouble() ?? 0,
      wageUnit: (json['wage_unit'] as String?) ?? 'day',
      location: (json['location'] as String?) ?? '',
      serviceRadiusKm: (json['service_radius_km'] as num?)?.toInt() ?? 25,
      isAvailable: (json['is_available'] as bool?) ?? true,
      phoneNumber: (json['phone_number'] as String?) ?? '',
      bio: json['bio'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      completedJobs: (json['completed_jobs'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'profile_id': profileId,
    'skills': skills,
    'experience_years': experienceYears,
    'expected_wage': expectedWage,
    'wage_unit': wageUnit,
    'location': location,
    'service_radius_km': serviceRadiusKm,
    'is_available': isAvailable,
    'bio': bio,
  };
}
