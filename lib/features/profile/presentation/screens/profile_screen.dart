import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/responsive/breakpoints.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/validators.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_footer.dart';
import 'package:shilphub/core/widgets/app_text_field.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/core/widgets/status_badge.dart';
import 'package:shilphub/models/profile_model.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';
import 'package:shilphub/services/auth_service.dart';
import 'package:shilphub/services/supabase_service.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _editFormKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _locationController = TextEditingController();
  final _companyController = TextEditingController();
  final _bioController = TextEditingController();
  bool _editing = false;
  bool _saving = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _locationController.dispose();
    _companyController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _startEditing(ProfileModel profile) {
    _nameController.text = profile.fullName;
    _phoneController.text = profile.phoneNumber;
    _locationController.text = profile.location;
    _companyController.text = profile.companyName ?? '';
    _bioController.text = profile.bio ?? '';
    setState(() {
      _editing = true;
      _statusMessage = null;
    });
  }

  Future<void> _saveProfile() async {
    if (!(_editFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _statusMessage = null;
    });

    final err = await ref
        .read(authStateProvider.notifier)
        .updateProfile(
          ProfileUpdateInput(
            fullName: _nameController.text,
            phoneNumber: _phoneController.text,
            location: _locationController.text,
            companyName: _companyController.text,
            bio: _bioController.text,
          ),
        );

    if (!mounted) return;
    setState(() {
      _saving = false;
      if (err != null) {
        _statusMessage = err;
        _statusIsError = true;
      } else {
        _editing = false;
        _statusMessage = 'Profile updated successfully.';
        _statusIsError = false;
      }
    });
  }

  Future<void> _showChangePasswordDialog() async {
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final newPassword = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Change password'),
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
            child: const Text('Update Password'),
          ),
        ],
      ),
    );

    passCtrl.dispose();
    confirmCtrl.dispose();
    if (newPassword == null || !mounted) return;

    final err = await ref
        .read(authStateProvider.notifier)
        .updatePassword(newPassword);
    if (!mounted) return;
    setState(() {
      _statusMessage = err ?? 'Password updated successfully.';
      _statusIsError = err != null;
    });
  }

  Future<void> _signOut() async {
    await ref.read(authStateProvider.notifier).signOut();
    if (!mounted) return;
    setState(() {
      _editing = false;
      _statusMessage = null;
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Signed out of ShilpHub.')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = Breakpoints.isMobile(context);
    final supabaseState = ref.watch(supabaseStateProvider);
    final authState = ref.watch(authStateProvider);
    final liveProfile = ref.watch(authenticatedProfileProvider);
    final isLive = supabaseState.isInitialized;
    final profile = isLive ? liveProfile : ref.watch(currentProfileProvider);

    return SingleChildScrollView(
      child: Column(
        children: [
          ContentContainer(
            maxWidth: 880,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isLive) ...[
                  const DemoDataBanner(
                    message: 'Offline UI preview profile. Run with --dart-define-from-file=config/env.staging.json for live Supabase Auth.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (isLive && authState.isLoading)
                  const AppCard(
                    padding: EdgeInsets.all(AppSpacing.xl),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (isLive && profile == null)
                  _SignedOutProfileCard(
                    supabaseState: supabaseState,
                    pendingEmail: authState.pendingEmail,
                    errorMessage: authState.errorMessage,
                  )
                else if (profile != null)
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: AppColors.primaryNavy,
                              child: Text(
                                profile.fullName.trim().isNotEmpty
                                    ? profile.fullName
                                          .trim()
                                          .characters
                                          .first
                                          .toUpperCase()
                                    : 'S',
                                style: const TextStyle(
                                  color: AppColors.constructionYellow,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    profile.fullName,
                                    style: theme.textTheme.headlineSmall,
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: AppSpacing.xs,
                                    runSpacing: AppSpacing.xs,
                                    children: [
                                      for (final role in profile.effectiveRoles)
                                        StatusBadge(
                                          label: role.label,
                                          tone: role.isAdmin
                                              ? StatusBadgeTone.warning
                                              : StatusBadgeTone.info,
                                        ),
                                      StatusBadge(
                                        label: profile.accountStatus.label,
                                        tone: switch (profile.accountStatus) {
                                          AccountStatus.active =>
                                            StatusBadgeTone.success,
                                          AccountStatus.pendingVerification =>
                                            StatusBadgeTone.warning,
                                          AccountStatus.suspended =>
                                            StatusBadgeTone.error,
                                        },
                                      ),
                                      if (profile.isVerified)
                                        const StatusBadge(
                                          label: 'Verified',
                                          tone: StatusBadgeTone.success,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (profile.isSuspended) ...[
                          const SizedBox(height: AppSpacing.md),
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
                              'This account is suspended. Profile edits, posting, ordering, and privileged actions are disabled by server security policies.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.red.shade700,
                              ),
                            ),
                          ),
                        ],
                        if (_statusMessage != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            _statusMessage!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: _statusIsError
                                  ? Colors.red.shade700
                                  : AppColors.success,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        if (_editing && isLive)
                          Form(
                            key: _editFormKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AppTextField(
                                  controller: _nameController,
                                  label: 'Full Name',
                                  validator: (v) => Validators.requiredField(
                                    v,
                                    fieldName: 'Full name',
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                AppTextField(
                                  controller: _phoneController,
                                  label: 'Phone Number',
                                  keyboardType: TextInputType.phone,
                                  validator: Validators.phone,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                AppTextField(
                                  controller: _locationController,
                                  label: 'Location',
                                  validator: (v) => Validators.requiredField(
                                    v,
                                    fieldName: 'Location',
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                AppTextField(
                                  controller: _companyController,
                                  label: 'Company Name (optional)',
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                AppTextField(
                                  controller: _bioController,
                                  label: 'Bio (optional)',
                                  maxLines: 3,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Email, role(s), verification badge, and account status are protected by server RLS and cannot be edited here.',
                                  style: theme.textTheme.bodySmall,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Wrap(
                                  spacing: AppSpacing.sm,
                                  runSpacing: AppSpacing.sm,
                                  children: [
                                    AppButton(
                                      label: _saving
                                          ? 'Saving...'
                                          : 'Save Changes',
                                      variant: AppButtonVariant.accent,
                                      onPressed: _saving ? null : _saveProfile,
                                    ),
                                    AppButton(
                                      label: 'Cancel',
                                      variant: AppButtonVariant.outline,
                                      onPressed: _saving
                                          ? null
                                          : () => setState(
                                              () => _editing = false,
                                            ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          )
                        else ...[
                          Wrap(
                            spacing: AppSpacing.lg,
                            runSpacing: AppSpacing.xs,
                            children: [
                              InfoRow(
                                icon: Icons.email_outlined,
                                label: profile.email,
                              ),
                              InfoRow(
                                icon: Icons.phone_outlined,
                                label: profile.phoneNumber.isNotEmpty
                                    ? profile.phoneNumber
                                    : 'Not provided',
                              ),
                              InfoRow(
                                icon: Icons.location_on_outlined,
                                label: profile.location.isNotEmpty
                                    ? profile.location
                                    : 'Not provided',
                              ),
                              if (profile.companyName != null &&
                                  profile.companyName!.isNotEmpty)
                                InfoRow(
                                  icon: Icons.business_outlined,
                                  label: profile.companyName!,
                                ),
                            ],
                          ),
                          if (profile.bio != null &&
                              profile.bio!.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              profile.bio!,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          StatusBadge(
                            label: switch (supabaseState.status) {
                              SupabaseStatus.connected =>
                                'Supabase Cloud Connected (HTTP ${supabaseState.healthStatusCode ?? 200})',
                              SupabaseStatus.initialized =>
                                'Supabase Initialized',
                              SupabaseStatus.error =>
                                'Supabase Initialization Error',
                              SupabaseStatus.notConfigured =>
                                'Supabase Not Configured',
                            },
                            tone: switch (supabaseState.status) {
                              SupabaseStatus.connected =>
                                StatusBadgeTone.success,
                              SupabaseStatus.initialized =>
                                StatusBadgeTone.info,
                              SupabaseStatus.error => StatusBadgeTone.error,
                              SupabaseStatus.notConfigured =>
                                StatusBadgeTone.warning,
                            },
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              if (isLive) ...[
                                if (!profile.isSuspended)
                                  AppButton(
                                    label: 'Edit Profile',
                                    icon: Icons.edit_outlined,
                                    onPressed: () => _startEditing(profile),
                                  ),
                                AppButton(
                                  label: 'Change Password',
                                  variant: AppButtonVariant.outline,
                                  onPressed: _showChangePasswordDialog,
                                ),
                                if (profile.isActiveSuperAdmin)
                                  AppButton(
                                    label: 'Super Admin Panel',
                                    variant: AppButtonVariant.accent,
                                    icon: Icons.admin_panel_settings_outlined,
                                    onPressed: () =>
                                        context.go(RoutePaths.admin),
                                  ),
                                AppButton(
                                  label: 'Sign Out',
                                  variant: AppButtonVariant.ghost,
                                  icon: Icons.logout_rounded,
                                  onPressed: _signOut,
                                ),
                              ] else ...[
                                AppButton(
                                  label: 'Login Screen',
                                  onPressed: () =>
                                      context.push(RoutePaths.login),
                                ),
                                AppButton(
                                  label: 'Register Screen',
                                  variant: AppButtonVariant.outline,
                                  onPressed: () =>
                                      context.push(RoutePaths.register),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.lg),
                ResponsiveCardGrid(
                  minDesktopColumns: 2,
                  children: [
                    AppCard(
                      onTap: () => context.go(RoutePaths.orders),
                      child: const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.receipt_long_outlined),
                        title: Text('Orders'),
                        subtitle: Text('View material orders & status'),
                        trailing: Icon(Icons.chevron_right_rounded),
                      ),
                    ),
                    AppCard(
                      onTap: () => context.go(RoutePaths.rentals),
                      child: const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.event_available_outlined),
                        title: Text('Rentals'),
                        subtitle: Text('View equipment bookings & dates'),
                        trailing: Icon(Icons.chevron_right_rounded),
                      ),
                    ),
                    AppCard(
                      onTap: () => context.go(RoutePaths.chat),
                      child: const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.chat_bubble_outline_rounded),
                        title: Text('Chat'),
                        subtitle: Text('Direct user-to-user messaging'),
                        trailing: Icon(Icons.chevron_right_rounded),
                      ),
                    ),
                    AppCard(
                      onTap: () => context.go(RoutePaths.howItWorks),
                      child: const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.info_outline_rounded),
                        title: Text('How It Works'),
                        subtitle: Text('Platform overview & roles'),
                        trailing: Icon(Icons.chevron_right_rounded),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!isMobile) const AppFooter(),
        ],
      ),
    );
  }
}

class _SignedOutProfileCard extends StatelessWidget {
  const _SignedOutProfileCard({
    required this.supabaseState,
    this.pendingEmail,
    this.errorMessage,
  });

  final SupabaseState supabaseState;
  final String? pendingEmail;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatusBadge(
            label: supabaseState.isCloudConnected
                ? 'Supabase Connected · Not Signed In'
                : 'Not Signed In',
            tone: StatusBadgeTone.info,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Sign in to view your profile',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            pendingEmail != null
                ? 'Your account for $pendingEmail is awaiting email verification.'
                : 'Your name, contact details, assigned role from user_roles, and account status load securely from Supabase after sign in.',
            style: theme.textTheme.bodyMedium,
          ),
          if (errorMessage != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              errorMessage!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: Colors.red.shade700,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              AppButton(
                label: 'Sign In',
                variant: AppButtonVariant.accent,
                onPressed: () => context.push(RoutePaths.login),
              ),
              AppButton(
                label: 'Create Account',
                variant: AppButtonVariant.outline,
                onPressed: () => context.push(RoutePaths.register),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
