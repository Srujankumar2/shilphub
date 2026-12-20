import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/errors/app_exception.dart';

/// Fetches safe public display metadata (`id`, `full_name`, `company_name`,
/// `location`, `avatar_url`, `is_verified`) via the approved
/// `get_marketplace_profiles()` RPC without exposing private phone/email/coords.
Future<Map<String, Map<String, dynamic>>> fetchPublicProfileMap(
  SupabaseClient client, {
  Iterable<String>? userIds,
}) async {
  try {
    final ids = userIds?.where((id) => id.isNotEmpty).toSet().toList();
    final response = await client.rpc<dynamic>(
      'get_marketplace_profiles',
      params: ids != null && ids.isNotEmpty ? {'p_ids': ids} : const {},
    );
    final rows = (response as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    return {
      for (final row in rows)
        if (row['id'] is String) row['id'] as String: row,
    };
  } on PostgrestException {
    // Graceful fallback if optional `p_ids` param name differs on older DBs.
    try {
      final response = await client.rpc<dynamic>('get_marketplace_profiles');
      final rows = (response as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>();
      return {
        for (final row in rows)
          if (row['id'] is String) row['id'] as String: row,
      };
    } catch (_) {
      return const {};
    }
  } catch (_) {
    return const {};
  }
}

/// Converts Supabase/PostgREST failures into clean user-facing [AppException]s.
AppException mapPostgrestError(PostgrestException error) {
  final code = error.code;
  final msg = error.message;
  if (code == '42501') {
    return const UnauthorizedException(
      'You do not have permission for this action (check your role or active account status).',
    );
  }
  if (code == '23505') {
    if (msg.contains('job_applications')) {
      return const ValidationException('You have already applied to this job.');
    }
    if (msg.contains('worker_profiles')) {
      return const ValidationException(
        'A worker profile already exists for this account.',
      );
    }
    return const ValidationException('This record already exists.');
  }
  if (code == '23514') {
    return ValidationException('Invalid input value: $msg');
  }
  return AppException(msg, code: code);
}
