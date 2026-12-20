/// Compile-time environment configuration loaded via `--dart-define`
/// or `--dart-define-from-file=.env`.
///
/// Both Flutter Web and Android connect to the same Supabase project per
/// environment. Never embed private API keys or `service_role` keys here.
abstract final class EnvConfig {
  static const String appEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  static const String _publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static const String _legacyAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// Prefers `SUPABASE_PUBLISHABLE_KEY` with fallback to `SUPABASE_ANON_KEY`.
  static String get supabasePublishableKey =>
      _publishableKey.trim().isNotEmpty ? _publishableKey : _legacyAnonKey;

  static bool get isSupabaseConfigured =>
      supabaseUrl.trim().isNotEmpty && supabasePublishableKey.trim().isNotEmpty;

  static bool get isProduction => appEnv == 'production';
}
