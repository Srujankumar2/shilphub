import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/config/env_config.dart';
import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/widgets/app_logo.dart';
import 'package:shilphub/providers/app_providers.dart';

/// Shared website footer rendered at the bottom of desktop/web pages.
class AppFooter extends ConsumerWidget {
  const AppFooter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final supabase = ref.watch(supabaseStateProvider);
    final envLabel = EnvConfig.appEnv.toUpperCase();
    final footerStatus = supabase.isCloudConnected
        ? '$envLabel · Connected to Supabase'
        : supabase.isInitialized
        ? '$envLabel · Supabase Initialized'
        : 'UI Preview Mode (no backend configured)';

    return Container(
      width: double.infinity,
      color: AppColors.primaryNavy,
      child: ContentContainer(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.xxl,
              runSpacing: AppSpacing.lg,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const AppLogo(inverse: true),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        AppConstants.tagline,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.constructionYellow,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Formerly ${AppConstants.formerName}. Shared Flutter Web & Android architecture connected to one Supabase cloud backend.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
                const _FooterColumn(
                  title: 'Marketplace',
                  links: [
                    ('Workers', RoutePaths.workers),
                    ('Jobs', RoutePaths.jobs),
                    ('Materials', RoutePaths.materials),
                    ('Suppliers', RoutePaths.suppliers),
                    ('Equipment', RoutePaths.equipment),
                  ],
                ),
                const _FooterColumn(
                  title: 'Platform',
                  links: [
                    ('Rentals', RoutePaths.rentals),
                    ('Orders', RoutePaths.orders),
                    ('Chat', RoutePaths.chat),
                    ('How It Works', RoutePaths.howItWorks),
                    ('Download App', RoutePaths.download),
                  ],
                ),
                const _FooterColumn(
                  title: 'Account',
                  links: [
                    ('Sign In', RoutePaths.login),
                    ('Register', RoutePaths.register),
                    ('Profile', RoutePaths.profile),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            const Divider(color: Color(0xFF1E293B)),
            const SizedBox(height: AppSpacing.md),
            Text(
              '© 2026 ShilpHub · $footerStatus',
              style: theme.textTheme.bodySmall?.copyWith(
                color: const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FooterColumn extends StatelessWidget {
  const _FooterColumn({required this.title, required this.links});

  final String title;
  final List<(String, String)> links;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final (label, path) in links)
          InkWell(
            onTap: () => context.go(path),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                label,
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
              ),
            ),
          ),
      ],
    );
  }
}
