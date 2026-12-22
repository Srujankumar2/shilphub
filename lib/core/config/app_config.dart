import 'package:shilphub/core/config/env_config.dart';

/// Application-level configuration toggles.
abstract final class AppConfig {
  /// Use clearly-labeled in-memory mock repositories during the UI phase
  /// and offline development/tests.
  ///
  /// Always `false` in production builds (`APP_ENV=production`) so production
  /// never silently falls back to mock repositories.
  static const bool _useMockFlag = bool.fromEnvironment(
    'USE_MOCK_REPOSITORIES',
    defaultValue: true,
  );

  static bool get useMockRepositories =>
      EnvConfig.isProduction ? false : _useMockFlag;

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
