import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_logo.dart';
import 'package:shilphub/core/widgets/status_badge.dart';

/// Shown whenever an unauthenticated or non-admin user requests `/admin*`.
///
/// Offers zero self-elevation controls; `super_admin` privileges are strictly
/// enforced through backend `user_roles` and Supabase RLS in Phases 4–5.
class AdminAccessDeniedScreen extends StatelessWidget {
  const AdminAccessDeniedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to Home',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go(RoutePaths.home),
        ),
        title: const AppLogo(size: 28),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: AppCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: AppColors.primaryNavy,
                        borderRadius: AppSpacing.borderRadiusMd,
                        border: Border.all(
                          color: AppColors.constructionYellow,
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Icons.lock_outline_rounded,
                        color: AppColors.constructionYellow,
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const StatusBadge(
                      label: 'Protected Route · Super Admin Only',
                      tone: StatusBadgeTone.warning,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Access Restricted',
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'This Super Admin area is restricted to trusted accounts '
                      'provisioned with the super_admin role in user_roles. '
                      'Public registration cannot grant administrative privileges, '
                      'and suspended admin accounts are automatically denied by '
                      'Supabase Row Level Security.',
                      style: theme.textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      alignment: WrapAlignment.center,
                      children: [
                        AppButton(
                          label: 'Return to Home',
                          icon: Icons.home_outlined,
                          onPressed: () => context.go(RoutePaths.home),
                        ),
                        AppButton(
                          label: 'Sign In',
                          variant: AppButtonVariant.outline,
                          onPressed: () => context.go(RoutePaths.login),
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
    );
  }
}
