import 'package:shilphub/core/constants/app_enums.dart';

/// Mirrors the unified `profiles` table (UUID `id` == Supabase Auth user ID)
/// combined with authoritative role assignments from `public.user_roles`.
class ProfileModel {
  const ProfileModel({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.location,
    required this.role,
    this.roles = const [],
    this.accountStatus = AccountStatus.active,
    this.isVerified = false,
    this.avatarUrl,
    this.companyName,
    this.bio,
    this.latitude,
    this.longitude,
    this.createdAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String phoneNumber;
  final String location;

  /// Primary display role derived from `user_roles` (never trusted from
  /// `profiles` or user-editable metadata on live backends).
  final UserRole role;

  /// All authoritative roles assigned in `public.user_roles`.
  final List<UserRole> roles;

  /// Server-protected account status (`active`, `pending_verification`, `suspended`).
  final AccountStatus accountStatus;

  /// Server-protected verification badge managed only by Super Admin RPCs.
  final bool isVerified;

  final String? avatarUrl;
  final String? companyName;
  final String? bio;
  final double? latitude;
  final double? longitude;
  final DateTime? createdAt;

  /// Effective roles list, falling back to `[role]` for mock preview instances.
  List<UserRole> get effectiveRoles => roles.isNotEmpty ? roles : [role];

  bool get isActive => accountStatus == AccountStatus.active;

  bool get isSuspended => accountStatus == AccountStatus.suspended;

  bool hasRole(UserRole target) => effectiveRoles.contains(target);

  /// True only when the user actually holds `super_admin` in `user_roles`.
  bool get isSuperAdmin => hasRole(UserRole.superAdmin);

  /// Strict runtime authorization check matching backend `public.is_super_admin()`.
  bool get isActiveSuperAdmin => isSuperAdmin && isActive;

  ProfileModel copyWith({
    String? fullName,
    String? email,
    String? phoneNumber,
    String? location,
    UserRole? role,
    List<UserRole>? roles,
    AccountStatus? accountStatus,
    bool? isVerified,
    String? avatarUrl,
    String? companyName,
    String? bio,
    double? latitude,
    double? longitude,
    DateTime? createdAt,
  }) {
    return ProfileModel(
      id: id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      location: location ?? this.location,
      role: role ?? this.role,
      roles: roles ?? this.roles,
      accountStatus: accountStatus ?? this.accountStatus,
      isVerified: isVerified ?? this.isVerified,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      companyName: companyName ?? this.companyName,
      bio: bio ?? this.bio,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Parses live Supabase `profiles` + authoritative `user_roles` rows.
  factory ProfileModel.fromSupabase({
    required Map<String, dynamic> profileJson,
    required List<Map<String, dynamic>> roleRows,
    String? fallbackEmail,
  }) {
    final parsedRoles = <UserRole>[];
    for (final row in roleRows) {
      final raw = row['role'] as String?;
      if (raw == null || raw.isEmpty) continue;
      final role = UserRole.fromDb(raw);
      if (!parsedRoles.contains(role)) {
        parsedRoles.add(role);
      }
    }

    // `user_roles` is the authoritative role source; prioritize `super_admin`
    // only when explicitly returned by the backend table.
    final primaryRole = parsedRoles.contains(UserRole.superAdmin)
        ? UserRole.superAdmin
        : (parsedRoles.isNotEmpty ? parsedRoles.first : UserRole.contractor);

    return ProfileModel(
      id: profileJson['id'] as String,
      fullName: (profileJson['full_name'] as String?) ?? 'ShilpHub User',
      email: (profileJson['email'] as String?) ?? fallbackEmail ?? '',
      phoneNumber: (profileJson['phone_number'] as String?) ?? '',
      location: (profileJson['location'] as String?) ?? '',
      role: primaryRole,
      roles: parsedRoles,
      accountStatus: AccountStatus.fromDb(
        profileJson['account_status'] as String?,
      ),
      isVerified: (profileJson['is_verified'] as bool?) ?? false,
      avatarUrl: profileJson['avatar_url'] as String?,
      companyName: profileJson['company_name'] as String?,
      bio: profileJson['bio'] as String?,
      latitude: (profileJson['latitude'] as num?)?.toDouble(),
      longitude: (profileJson['longitude'] as num?)?.toDouble(),
      createdAt: profileJson['created_at'] != null
          ? DateTime.tryParse(profileJson['created_at'] as String)
          : null,
    );
  }

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    final role = UserRole.fromDb((json['role'] as String?) ?? 'contractor');
    return ProfileModel(
      id: json['id'] as String,
      fullName: json['full_name'] as String,
      email: json['email'] as String,
      phoneNumber: (json['phone_number'] as String?) ?? '',
      location: (json['location'] as String?) ?? '',
      role: role,
      roles: [role],
      accountStatus: AccountStatus.fromDb(json['account_status'] as String?),
      isVerified: (json['is_verified'] as bool?) ?? false,
      avatarUrl: json['avatar_url'] as String?,
      companyName: json['company_name'] as String?,
      bio: json['bio'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'full_name': fullName,
    'email': email,
    'phone_number': phoneNumber,
    'location': location,
    'role': role.dbValue,
    'account_status': accountStatus.dbValue,
    'is_verified': isVerified,
    'avatar_url': avatarUrl,
    'company_name': companyName,
    'bio': bio,
    if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
  };
}
