import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/routing/app_router.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/theme/app_theme.dart';
import 'package:shilphub/core/utils/validators.dart';
import 'package:shilphub/core/widgets/app_text_field.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';

/// Root widget wiring centralized routing, adaptive layout, and theme.
class ShilpHubApp extends ConsumerWidget {
  const ShilpHubApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: '${AppConstants.appName} — ${AppConstants.tagline}',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) => _PasswordRecoveryOverlay(
        navigatorKey: router.routerDelegate.navigatorKey,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}

/// Shows a one-shot modal when Supabase redirects back from a password-reset
/// email (`AuthChangeEvent.passwordRecovery`).
class _PasswordRecoveryOverlay extends ConsumerStatefulWidget {
  const _PasswordRecoveryOverlay({
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  ConsumerState<_PasswordRecoveryOverlay> createState() =>
      _PasswordRecoveryOverlayState();
}

class _PasswordRecoveryOverlayState
    extends ConsumerState<_PasswordRecoveryOverlay> {
  bool _dialogOpen = false;

  Future<void> _openResetDialog() async {
    final navContext = widget.navigatorKey.currentContext;
    if (_dialogOpen || !mounted || navContext == null) return;
    _dialogOpen = true;

    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final newPassword = await showDialog<String>(
      context: navContext,
      barrierDismissible: false,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Set a new password'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(
                controller: passCtrl,
                label: 'New Password',
                obscureText: true,
                validator: Validators.password,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: confirmCtrl,
                label: 'Confirm New Password',
                obscureText: true,
                validator: (v) => Validators.confirmPassword(v, passCtrl.text),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogCtx).pop(passCtrl.text);
              }
            },
            child: const Text('Save password'),
          ),
        ],
      ),
    );

    passCtrl.dispose();
    confirmCtrl.dispose();
    _dialogOpen = false;
    if (!mounted) return;

    if (newPassword == null) {
      ref.read(authStateProvider.notifier).dismissPasswordRecovery();
      return;
    }

    final err = await ref
        .read(authStateProvider.notifier)
        .updatePassword(newPassword);
    final messengerCtx = widget.navigatorKey.currentContext;
    if (!mounted || messengerCtx == null || !messengerCtx.mounted) return;
    ScaffoldMessenger.of(messengerCtx).showSnackBar(
      SnackBar(
        content: Text(
          err ?? 'Password updated. You are now signed in securely.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      authStateProvider.select((s) => s.passwordRecoveryRequested),
      (prev, next) {
        if (next && !(prev ?? false)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _openResetDialog();
          });
        }
      },
    );
    return widget.child;
  }
}
