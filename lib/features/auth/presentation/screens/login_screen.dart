import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/config/env_config.dart';
import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/validators.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_logo.dart';
import 'package:shilphub/core/widgets/app_text_field.dart';
import 'package:shilphub/core/widgets/status_badge.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _submitting = false;
  bool _resending = false;
  String? _infoMessage;
  String? _errorMessage;
  bool _showResendVerification = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _onLogin() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final authService = ref.read(authServiceProvider);
    if (!authService.isConfigured) {
      setState(() {
        _errorMessage = 'Supabase is not configured. Launch with --dart-define-from-file=config/env.staging.json.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
      _infoMessage = null;
      _showResendVerification = false;
    });

    final profile = await ref
        .read(authStateProvider.notifier)
        .signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );

    if (!mounted) return;

    setState(() => _submitting = false);

    if (profile != null) {
      final target = RoleNavigation.homeRouteFor(profile);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Signed in as ${profile.fullName} (${profile.role.label}).',
          ),
        ),
      );
      context.go(target);
      return;
    }

    final authState = ref.read(authStateProvider);
    setState(() {
      _errorMessage = authState.errorMessage ?? 'Unable to sign in.';
      _showResendVerification = authState.isEmailNotConfirmedError;
    });
  }

  Future<void> _onResendVerification() async {
    final email = _emailController.text.trim();
    final emailErr = Validators.email(email);
    if (emailErr != null) {
      setState(() => _errorMessage = emailErr);
      return;
    }

    setState(() {
      _resending = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    final err = await ref
        .read(authStateProvider.notifier)
        .resendVerificationEmail(email);

    if (!mounted) return;
    setState(() {
      _resending = false;
      if (err != null) {
        _errorMessage = err;
      } else {
        _infoMessage = 'Verification email sent to $email. Check your inbox.';
        _showResendVerification = false;
      }
    });
  }

  Future<void> _onForgotPassword() async {
    final resetEmailController = TextEditingController(
      text: _emailController.text.trim(),
    );
    final dialogFormKey = GlobalKey<FormState>();

    final submittedEmail = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset password'),
        content: Form(
          key: dialogFormKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter your registered email and we will send a Supabase password reset link.',
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: resetEmailController,
                label: 'Email',
                hintText: 'you@company.com',
                prefixIcon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                validator: Validators.email,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (dialogFormKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext)
                    .pop(resetEmailController.text.trim());
              }
            },
            child: const Text('Send reset link'),
          ),
        ],
      ),
    );

    resetEmailController.dispose();
    if (submittedEmail == null || !mounted) return;

    final err = await ref
        .read(authStateProvider.notifier)
        .sendPasswordResetEmail(submittedEmail);
    if (!mounted) return;

    setState(() {
      if (err != null) {
        _errorMessage = err;
        _infoMessage = null;
      } else {
        _infoMessage =
            'If an account exists for $submittedEmail, a password reset link has been sent.';
        _errorMessage = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final supabaseState = ref.watch(supabaseStateProvider);
    final envLabel = EnvConfig.appEnv.toUpperCase();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(RoutePaths.home),
        ),
        title: const AppLogo(size: 28),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AppCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: StatusBadge(
                          label: supabaseState.isCloudConnected
                              ? '$envLabel · Live Supabase Auth'
                              : supabaseState.isInitialized
                              ? '$envLabel · Auth Initialized'
                              : 'Auth Preview · Not Configured',
                          tone: supabaseState.isCloudConnected
                              ? StatusBadgeTone.success
                              : StatusBadgeTone.warning,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Sign in to ${AppConstants.appName}',
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'One account works across Flutter Web and Android. Sessions stay signed in automatically.',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (_errorMessage != null) ...[
                        _FeedbackBanner(message: _errorMessage!, isError: true),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (_infoMessage != null) ...[
                        _FeedbackBanner(message: _infoMessage!, isError: false),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (_showResendVerification) ...[
                        AppButton(
                          label: _resending
                              ? 'Sending verification email...'
                              : 'Resend Verification Email',
                          variant: AppButtonVariant.outline,
                          isExpanded: true,
                          onPressed: _resending ? null : _onResendVerification,
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      AppTextField(
                        controller: _emailController,
                        label: 'Email',
                        hintText: 'you@company.com',
                        prefixIcon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                        validator: Validators.email,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        controller: _passwordController,
                        label: 'Password',
                        hintText: 'Enter password',
                        prefixIcon: Icons.lock_outline_rounded,
                        obscureText: true,
                        validator: Validators.password,
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _submitting ? null : _onForgotPassword,
                          child: const Text('Forgot password?'),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      AppButton(
                        label: _submitting ? 'Signing in...' : 'Sign In',
                        variant: AppButtonVariant.accent,
                        isExpanded: true,
                        onPressed: _submitting ? null : _onLogin,
                      ),
                      if (_submitting) ...[
                        const SizedBox(height: AppSpacing.sm),
                        const Center(
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'New to ShilpHub?',
                            style: theme.textTheme.bodySmall,
                          ),
                          TextButton(
                            onPressed: () =>
                                context.pushReplacement(RoutePaths.register),
                            child: const Text('Create account'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedbackBanner extends StatelessWidget {
  const _FeedbackBanner({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? Colors.red.shade700 : AppColors.success;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: AppSpacing.borderRadiusSm,
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_outline,
            color: color,
            size: 18,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
