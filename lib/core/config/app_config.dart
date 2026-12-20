import 'package:shilphub/core/config/env_config.dart';

/// Application-level configuration toggles.
abstract final class AppConfig {
  /// Use clearly-labeled in-memory mock repositories during the UI phase.
  ///
  /// When live Supabase integration begins (Phase 4+), switch this to `false`
  /// when credentials are supplied via `--dart-define-from-file=config/env.json`.
  static const bool useMockRepositories = bool.fromEnvironment(
    'USE_MOCK_REPOSITORIES',
    defaultValue: true,
  );

  /// Development-only flag allowing UI review of the Super Admin layout before
  /// live Supabase Auth + `user_roles` RLS verification is connected.
  ///
  /// Always `false` in production builds and never grants real backend access.
  static const bool _adminUiPreviewFlag = bool.fromEnvironment(
    'ADMIN_UI_PREVIEW',
    defaultValue: false,
  );

  static bool get allowAdminUiPreview =>
      !EnvConfig.isProduction && _adminUiPreviewFlag;
}
