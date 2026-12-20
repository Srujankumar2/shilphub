import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/config/env_config.dart';
import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/constants/app_enums.dart';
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

/// Shared Registration form containing all 7 required fields and strictly the
/// 4 public roles: Contractor, Worker, Supplier, Equipment Owner.
/// `super_admin` is never offered here and is also blocked by the DB trigger.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _locationController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  UserRole _selectedRole = UserRole.contractor;

  bool _submitting = false;
  bool _resending = false;
  String? _errorMessage;
  String? _confirmationEmail;
  String? _infoMessage;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _locationController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _onRegister() async {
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
    });

    final result = await ref
        .read(authStateProvider.notifier)
        .signUp(
          fullName: _fullNameController.text.trim(),
          email: _emailController.text.trim(),
          phoneNumber: _phoneController.text.trim(),
          password: _passwordController.text,
          location: _locationController.text.trim(),
          role: _selectedRole,
        );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (result == null) {
      final authState = ref.read(authStateProvider);
      setState(() {
        _errorMessage = authState.errorMessage ?? 'Unable to create account.';
      });
      return;
    }

    if (result.requiresEmailConfirmation) {
      setState(() {
        _confirmationEmail = result.email;
      });
      return;
    }

    final profile = result.profile;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Welcome to ${AppConstants.appName}, ${profile?.fullName ?? result.email}!',
        ),
      ),
    );
    context.go(
      profile != null
          ? RoleNavigation.homeRouteFor(profile)
          : RoutePaths.profile,
    );
  }

  Future<void> _onResend() async {
    final email = _confirmationEmail;
    if (email == null) return;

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
        _infoMessage = 'Verification email resent to $email.';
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
              constraints: const BoxConstraints(maxWidth: 480),
              child: AppCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: _confirmationEmail != null
                    ? _EmailConfirmationView(
                        email: _confirmationEmail!,
                        roleLabel: _selectedRole.label,
                        resending: _resending,
                        errorMessage: _errorMessage,
                        infoMessage: _infoMessage,
                        onResend: _onResend,
                        onGoToLogin: () =>
                            context.pushReplacement(RoutePaths.login),
                      )
                    : Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: StatusBadge(
                                label: supabaseState.isCloudConnected
                                    ? '$envLabel · Live Supabase Registration'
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
                              'Create ${AppConstants.appName} Account',
                              style: theme.textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'One shared identity for Flutter Web and Android.',
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            if (_errorMessage != null) ...[
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.sm),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade700.withValues(
                                    alpha: 0.09,
                                  ),
                                  borderRadius: AppSpacing.borderRadiusSm,
                                  border: Border.all(
                                    color: Colors.red.shade700.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  _errorMessage!,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: Colors.red.shade700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            AppTextField(
                              controller: _fullNameController,
                              label: 'Full Name',
                              prefixIcon: Icons.person_outline_rounded,
                              validator: (v) => Validators.requiredField(
                                v,
                                fieldName: 'Full name',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            AppTextField(
                              controller: _emailController,
                              label: 'Email',
                              prefixIcon: Icons.email_outlined,
                              keyboardType: TextInputType.emailAddress,
                              validator: Validators.email,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            AppTextField(
                              controller: _phoneController,
                              label: 'Phone Number',
                              prefixIcon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                              validator: Validators.phone,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            AppTextField(
                              controller: _locationController,
                              label: 'Location',
                              hintText: 'City, State',
                              prefixIcon: Icons.location_on_outlined,
                              validator: (v) => Validators.requiredField(
                                v,
                                fieldName: 'Location',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text('Role', style: theme.textTheme.labelLarge),
                            const SizedBox(height: AppSpacing.xs),
                            DropdownButtonFormField<UserRole>(
                              initialValue: _selectedRole,
                              isExpanded: true,
                              items: [
                                for (final role in UserRole.publicRoles)
                                  DropdownMenuItem(
                                    value: role,
                                    child: Text(role.label),
                                  ),
                              ],
                              onChanged: (role) {
                                if (role != null && role.isPublic) {
                                  setState(() => _selectedRole = role);
                                }
                              },
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            AppTextField(
                              controller: _passwordController,
                              label: 'Password',
                              prefixIcon: Icons.lock_outline_rounded,
                              obscureText: true,
                              validator: Validators.password,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            AppTextField(
                              controller: _confirmPasswordController,
                              label: 'Confirm Password',
                              prefixIcon: Icons.lock_outline_rounded,
                              obscureText: true,
                              validator: (v) => Validators.confirmPassword(
                                v,
                                _passwordController.text,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            AppButton(
                              label: _submitting
                                  ? 'Creating Account...'
                                  : 'Create Account',
                              variant: AppButtonVariant.accent,
                              isExpanded: true,
                              onPressed: _submitting ? null : _onRegister,
                            ),
                            if (_submitting) ...[
                              const SizedBox(height: AppSpacing.sm),
                              const Center(
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.md),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Already have an account?',
                                  style: theme.textTheme.bodySmall,
                                ),
                                TextButton(
                                  onPressed: () =>
                                      context.pushReplacement(RoutePaths.login),
                                  child: const Text('Sign in'),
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

class _EmailConfirmationView extends StatelessWidget {
  const _EmailConfirmationView({
    required this.email,
    required this.roleLabel,
    required this.resending,
    required this.onResend,
    required this.onGoToLogin,
    this.errorMessage,
    this.infoMessage,
  });

  final String email;
  final String roleLabel;
  final bool resending;
  final String? errorMessage;
  final String? infoMessage;
  final VoidCallback onResend;
  final VoidCallback onGoToLogin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(
          child: CircleAvatar(
            radius: 28,
            backgroundColor: AppColors.primaryNavy,
            child: Icon(
              Icons.mark_email_read_outlined,
              color: AppColors.constructionYellow,
              size: 28,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Confirm Your Email',
          style: theme.textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'We sent a verification link to $email for your $roleLabel account. '
          'Click the link in your inbox, then sign in.',
          style: theme.textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.md),
        if (errorMessage != null) ...[
          Text(
            errorMessage!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.red.shade700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (infoMessage != null) ...[
          Text(
            infoMessage!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.success,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        AppButton(
          label: 'Go to Sign In',
          variant: AppButtonVariant.accent,
          isExpanded: true,
          onPressed: onGoToLogin,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: resending ? 'Sending...' : 'Resend Verification Email',
          variant: AppButtonVariant.outline,
          isExpanded: true,
          onPressed: resending ? null : onResend,
        ),
      ],
    );
  }
}
