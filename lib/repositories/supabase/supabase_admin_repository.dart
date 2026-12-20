import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/repositories/supabase/supabase_marketplace_helpers.dart';

/// Live Super Admin repository reading authorized tables and calling audited
/// server RPCs (`admin_assign_role`, `admin_revoke_role`,
/// `admin_set_account_status`, `admin_set_verification`).
///
/// Never exposes passwords, tokens, private messages, or unrestricted impersonation.
class SupabaseAdminRepository {
  SupabaseAdminRepository(this._client);

  final SupabaseClient _client;

  Future<Map<String, int>> fetchOverviewCounts() async {
    Future<int> safeCount(String table) async {
      try {
        final rows = await _client.from(table).select('id');
        return (rows as List<dynamic>).length;
      } catch (_) {
        return 0;
      }
    }

    final results = await Future.wait([
      safeCount('profiles'),
      safeCount('jobs'),
      safeCount('materials'),
      safeCount('equipment'),
      safeCount('orders'),
      safeCount('rentals'),
      safeCount('reports'),
    ]);
    return {
      'users': results[0],
      'jobs': results[1],
      'materials': results[2],
      'equipment': results[3],
      'orders': results[4],
      'rentals': results[5],
      'reports': results[6],
    };
  }

  Future<List<Map<String, dynamic>>> fetchUsersWithRoles() async {
    try {
      final profiles = await _client
          .from('profiles')
          .select(
            'id, full_name, email, phone_number, location, company_name, '
            'account_status, is_verified, created_at',
          )
          .order('created_at', ascending: false);
      final rolesRaw = await _client
          .from('user_roles')
          .select('user_id, role, assigned_at');
      final roleRows = (rolesRaw as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);

      return (profiles as List<dynamic>).whereType<Map<String, dynamic>>().map((
        p,
      ) {
        final uid = p['id'] as String;
        final roles = roleRows
            .where((r) => r['user_id'] == uid)
            .map((r) => r['role'] as String)
            .toList(growable: false);
        return {...p, 'roles': roles};
      }).toList();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }

  Future<List<Map<String, dynamic>>> fetchReports() async {
    try {
      final rows = await _client
          .from('reports')
          .select(
            'id, reporter_id, target_type, target_id, reason, status, '
            'resolution_note, resolved_at, created_at',
          )
          .order('created_at', ascending: false);
      return (rows as List<dynamic>).whereType<Map<String, dynamic>>().toList(
        growable: false,
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }

  Future<List<Map<String, dynamic>>> fetchAuditLogs() async {
    try {
      final rows = await _client
          .from('audit_logs')
          .select(
            'id, actor_id, action, target_type, target_id, summary, created_at',
          )
          .order('created_at', ascending: false)
          .limit(100);
      return (rows as List<dynamic>).whereType<Map<String, dynamic>>().toList(
        growable: false,
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }

  Future<List<Map<String, dynamic>>> fetchTablePreview(
    String table,
    String columns,
  ) async {
    try {
      final rows = await _client
          .from(table)
          .select(columns)
          .order('created_at', ascending: false)
          .limit(50);
      return (rows as List<dynamic>).whereType<Map<String, dynamic>>().toList(
        growable: false,
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }

  Future<void> assignRole(String userId, UserRole role) async {
    try {
      await _client.rpc<dynamic>(
        'admin_assign_role',
        params: {'p_user_id': userId, 'p_role': role.dbValue},
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }

  Future<void> revokeRole(String userId, UserRole role) async {
    try {
      await _client.rpc<dynamic>(
        'admin_revoke_role',
        params: {'p_user_id': userId, 'p_role': role.dbValue},
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }

  Future<void> setAccountStatus(
    String userId,
    AccountStatus status, {
    String? reason,
  }) async {
    try {
      await _client.rpc<dynamic>(
        'admin_set_account_status',
        params: {
          'p_user_id': userId,
          'p_status': status.dbValue,
          'p_reason': reason,
        },
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }

  Future<void> setVerification(
    String userId,
    bool verified, {
    String? note,
  }) async {
    try {
      await _client.rpc<dynamic>(
        'admin_set_verification',
        params: {'p_user_id': userId, 'p_verified': verified, 'p_note': note},
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }

  Future<void> updateReportStatus({
    required String reportId,
    required ReportStatus status,
    String? note,
  }) async {
    try {
      final me = _client.auth.currentUser?.id;
      await _client
          .from('reports')
          .update({
            'status': status.dbValue,
            'reviewed_by': me,
            'resolution_note': note,
            'resolved_at':
                (status == ReportStatus.resolved ||
                    status == ReportStatus.dismissed)
                ? DateTime.now().toUtc().toIso8601String()
                : null,
          })
          .eq('id', reportId);
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to update report: $error');
    }
  }
}
