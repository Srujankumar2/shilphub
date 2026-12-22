import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/responsive/breakpoints.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_footer.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';

class HowItWorksScreen extends StatelessWidget {
  const HowItWorksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = Breakpoints.isMobile(context);

    const steps = [
      (
        '01',
        'Create One Account',
        'Register on Web or Android as a Contractor, Worker, Supplier, or Equipment Owner. One Supabase Auth identity works across both platforms.',
        Icons.person_add_alt_1_outlined,
      ),
      (
        '02',
        'Discover or Post',
        'Search verified listings or post Jobs, Materials, and Equipment with validated shared forms backed by PostgreSQL Row Level Security.',
        Icons.search_rounded,
      ),
      (
        '03',
        'Book, Order & Message',
        'Request rentals with conflict checks, place material orders, manage job applications, and communicate directly via real-time chat.',
        Icons.forum_outlined,
      ),
      (
        '04',
        'AI-Assisted Decisions (Rule-Based)',
        'Use integrated Worker–Job Matching and Material & Supplier Recommendations directly inside the marketplace modules via a secure shared backend.',
        Icons.auto_graph_outlined,
      ),
    ];

    return SingleChildScrollView(
      child: Column(
        children: [
          ContentContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'How ${AppConstants.appName} Works',
                  style: theme.textTheme.headlineLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Text(
                    'One shared Flutter codebase. One Supabase PostgreSQL database. '
                    'Web and Android stay synchronized for every role.',
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                ResponsiveCardGrid(
                  minDesktopColumns: 2,
                  children: [
                    for (final (numLabel, title, desc, icon) in steps)
                      AppCard(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: const BoxDecoration(
                                color: AppColors.primaryNavy,
                                borderRadius: AppSpacing.borderRadiusSm,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                numLabel,
                                style: const TextStyle(
                                  color: AppColors.constructionYellow,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        icon,
                                        size: 18,
                                        color: AppColors.yellowHover,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          title,
                                          style: theme.textTheme.titleMedium,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(desc, style: theme.textTheme.bodyMedium),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                AppCard(
                  backgroundColor: AppColors.primaryNavy,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.md,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ready to explore the platform?',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Browse sample workers, jobs, materials, and equipment.',
                            style: TextStyle(color: Color(0xFFCBD5E1)),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: [
                          AppButton(
                            label: 'Register',
                            variant: AppButtonVariant.accent,
                            onPressed: () => context.push(RoutePaths.register),
                          ),
                          AppButton(
                            label: 'Browse Materials',
                            variant: AppButtonVariant.outline,
                            onPressed: () => context.go(RoutePaths.materials),
                          ),
                        ],
                      ),
                    ],
                  ),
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
