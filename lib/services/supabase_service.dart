import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/config/env_config.dart';

/// Distinguishes local SDK initialization from verified live cloud connectivity.
enum SupabaseStatus {
  /// Neither `SUPABASE_URL` nor `SUPABASE_PUBLISHABLE_KEY` was supplied.
  notConfigured,

  /// `Supabase.initialize()` succeeded locally, but cloud reachability failed
  /// or has not yet been verified.
  initialized,

  /// SDK initialized AND a non-destructive live cloud health check succeeded.
  connected,

  /// Initialization failed with an error.
  error,
}

@immutable
class SupabaseState {
  const SupabaseState({
    required this.status,
    this.healthStatusCode,
    this.errorMessage,
  });

  final SupabaseStatus status;
  final int? healthStatusCode;
  final String? errorMessage;

  /// True whenever the shared `SupabaseClient` instance is initialized locally.
  bool get isInitialized =>
      status == SupabaseStatus.initialized ||
      status == SupabaseStatus.connected;

  /// True only when a live cloud health check returned HTTP 200.
  bool get isCloudConnected => status == SupabaseStatus.connected;

  /// Kept for backward compatibility; checks whether the client can be read.
  bool get isReady => isInitialized;
}

/// Centralized Supabase initializer shared by Flutter Web and Android.
///
/// Boots safely without fake credentials when config values are omitted, and
/// explicitly distinguishes local initialization from live cloud connectivity.
abstract final class SupabaseService {
  static SupabaseState _state = const SupabaseState(
    status: SupabaseStatus.notConfigured,
  );

  static SupabaseState get state => _state;

  static SupabaseClient? get clientOrNull =>
      _state.isInitialized ? Supabase.instance.client : null;

  static Future<SupabaseState> initialize({bool verifyCloud = true}) async {
    if (!EnvConfig.isSupabaseConfigured) {
      _state = const SupabaseState(status: SupabaseStatus.notConfigured);
      return _state;
    }

    try {
      await Supabase.initialize(
        url: EnvConfig.supabaseUrl,
        publishableKey: EnvConfig.supabasePublishableKey,
        debug: !EnvConfig.isProduction && kDebugMode,
      );
      _state = const SupabaseState(status: SupabaseStatus.initialized);
    } catch (error) {
      _state = SupabaseState(
        status: SupabaseStatus.error,
        errorMessage: error.toString(),
      );
      return _state;
    }

    if (verifyCloud) {
      await verifyConnectivity();
    }

    return _state;
  }

  /// Performs a read-only, non-destructive check against Supabase's built-in
  /// `/auth/v1/health` endpoint (requires no database tables).
  static Future<SupabaseState> verifyConnectivity({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    if (!_state.isInitialized) return _state;

    final baseUri = Uri.parse(EnvConfig.supabaseUrl);
    final healthUri = baseUri.resolve('/auth/v1/health');

    try {
      final response = await http
          .get(healthUri, headers: {'apikey': EnvConfig.supabasePublishableKey})
          .timeout(timeout);

      if (response.statusCode == 200) {
        _state = SupabaseState(
          status: SupabaseStatus.connected,
          healthStatusCode: response.statusCode,
        );
      } else {
        _state = SupabaseState(
          status: SupabaseStatus.initialized,
          healthStatusCode: response.statusCode,
          errorMessage:
              'Cloud health check returned HTTP ${response.statusCode}',
        );
      }
    } catch (error) {
      _state = SupabaseState(
        status: SupabaseStatus.initialized,
        errorMessage: 'Cloud health check failed: $error',
      );
    }

    if (kDebugMode) {
      debugPrint(
        '[SupabaseService] status=${_state.status.name} '
        'http=${_state.healthStatusCode ?? 'n/a'} '
        '${_state.errorMessage ?? ''}',
      );
    }

    return _state;
  }
}
