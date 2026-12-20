import 'package:shilphub/core/constants/app_enums.dart';

/// Mirrors the planned `user_roles` table.
///
/// Backend RLS and trusted server-side admin tooling enforce role assignments.
/// Ordinary users must never be able to assign themselves `super_admin`.
class UserRoleRecord {
  const UserRoleRecord({
    required this.id,
    required this.userId,
    required this.role,
    required this.assignedAt,
    this.assignedBy,
  });

  final String id;
  final String userId;
  final UserRole role;
  final String? assignedBy;
  final DateTime assignedAt;
}

/// Mirrors the planned `audit_logs` table.
///
/// Never stores plaintext passwords, authentication tokens, or private messages.
class AuditLogModel {
  const AuditLogModel({
    required this.id,
    required this.actorId,
    required this.action,
    required this.targetType,
    required this.targetId,
    required this.createdAt,
    this.summary,
  });

  final String id;
  final String actorId;
  final String action;
  final String targetType;
  final String targetId;
  final String? summary;
  final DateTime createdAt;
}

/// Mirrors the planned `reports` table for content & account moderation.
class ReportModel {
  const ReportModel({
    required this.id,
    required this.reporterId,
    required this.targetType,
    required this.targetId,
    required this.reason,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String reporterId;
  final String targetType;
  final String targetId;
  final String reason;
  final ReportStatus status;
  final DateTime createdAt;
}
