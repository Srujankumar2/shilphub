import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/responsive/breakpoints.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/formatters.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_footer.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/core/widgets/status_badge.dart';
import 'package:shilphub/providers/app_providers.dart';

/// Shared responsive Home page for Flutter Web and Android.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _searchController = TextEditingController();
  String _searchTarget = 'materials';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _runSearch() {
    final target = switch (_searchTarget) {
      'workers' => RoutePaths.workers,
      'jobs' => RoutePaths.jobs,
      'equipment' => RoutePaths.equipment,
      _ => RoutePaths.materials,
    };
    context.go(target);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = Breakpoints.isMobile(context);
    final isUsingMock = ref.watch(isUsingMockDataProvider);
    final jobsAsync = ref.watch(jobsProvider);
    final materialsAsync = ref.watch(materialsProvider);
    final equipmentAsync = ref.watch(equipmentListProvider);

    return SingleChildScrollView(
      child: Column(
        children: [
          // 1. Hero Section
          Container(
            width: double.infinity,
            color: AppColors.primaryNavy,
            child: ContentContainer(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 16 : 32,
                vertical: isMobile ? 32 : 56,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isUsingMock) ...[
                    const StatusBadge(
                      label: AppConstants.versionLabel,
                      tone: StatusBadgeTone.warning,
                      icon: Icons.construction_rounded,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Text(
                      AppConstants.tagline,
                      style:
                          (isMobile
                                  ? theme.textTheme.headlineLarge
                                  : theme.textTheme.displaySmall)
                              ?.copyWith(color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Text(
                      AppConstants.description,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: const Color(0xFFCBD5E1),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  // Search bar panel
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 780),
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.xs + 2),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: AppSpacing.borderRadiusMd,
                      ),
                      child: Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: isMobile ? double.infinity : 360,
                            child: TextField(
                              controller: _searchController,
                              onSubmitted: (_) => _runSearch(),
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                              ),
                              decoration: const InputDecoration(
                                hintText:
                                    'Search cement, excavators, masons, jobs…',
                                prefixIcon: Icon(
                                  Icons.search_rounded,
                                  color: AppColors.textSecondary,
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                isDense: true,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: isMobile ? 168 : 172,
                            child: DropdownButtonFormField<String>(
                              initialValue: _searchTarget,
                              isDense: true,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 8,
                                ),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'materials',
                                  child: Text('Materials'),
                                ),
                                DropdownMenuItem(
                                  value: 'workers',
                                  child: Text('Workers'),
                                ),
                                DropdownMenuItem(
                                  value: 'jobs',
                                  child: Text('Jobs'),
                                ),
                                DropdownMenuItem(
                                  value: 'equipment',
                                  child: Text('Equipment'),
                                ),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() => _searchTarget = value);
                                }
                              },
                            ),
                          ),
                          AppButton(
                            label: 'Explore',
                            variant: AppButtonVariant.accent,
                            icon: Icons.arrow_forward_rounded,
                            onPressed: _runSearch,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      AppButton(
                        label: 'Post a Job',
                        variant: AppButtonVariant.accent,
                        icon: Icons.add_rounded,
                        onPressed: () => context.go(RoutePaths.postJob),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.go(RoutePaths.howItWorks),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Color(0xFF475569)),
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          shape: const RoundedRectangleBorder(
                            borderRadius: AppSpacing.borderRadiusSm,
                          ),
                        ),
                        icon: const Icon(Icons.play_circle_outline_rounded),
                        label: const Text('How It Works'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Main Content
          ContentContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isUsingMock) ...[
                  const DemoDataBanner(),
                  const SizedBox(height: AppSpacing.xl),
                ],

                // 2. Marketplace Categories
                const SectionHeader(
                  title: 'Marketplace Modules',
                  subtitle: 'One unified platform for contractors, workers, suppliers, and equipment owners.',
                ),
                const SizedBox(height: AppSpacing.md),
                ResponsiveCardGrid(
                  minDesktopColumns: 4,
                  children: [
                    _CategoryTile(
                      icon: Icons.engineering_outlined,
                      title: 'Workers',
                      subtitle: 'Skilled trades & availability',
                      onTap: () => context.go(RoutePaths.workers),
                    ),
                    _CategoryTile(
                      icon: Icons.work_outline_rounded,
                      title: 'Jobs',
                      subtitle: 'Active site requirements',
                      onTap: () => context.go(RoutePaths.jobs),
                    ),
                    _CategoryTile(
                      icon: Icons.inventory_2_outlined,
                      title: 'Materials',
                      subtitle: 'Bulk cement, steel, blocks',
                      onTap: () => context.go(RoutePaths.materials),
                    ),
                    _CategoryTile(
                      icon: Icons.precision_manufacturing_outlined,
                      title: 'Equipment',
                      subtitle: 'Hourly, daily & weekly hire',
                      onTap: () => context.go(RoutePaths.equipment),
                    ),
                    _CategoryTile(
                      icon: Icons.store_mall_directory_outlined,
                      title: 'Suppliers',
                      subtitle: 'Verified supply partners',
                      onTap: () => context.go(RoutePaths.suppliers),
                    ),
                    _CategoryTile(
                      icon: Icons.event_available_outlined,
                      title: 'Rentals',
                      subtitle: 'Bookings & approvals',
                      onTap: () => context.go(RoutePaths.rentals),
                    ),
                    _CategoryTile(
                      icon: Icons.receipt_long_outlined,
                      title: 'Orders',
                      subtitle: 'Material order tracking',
                      onTap: () => context.go(RoutePaths.orders),
                    ),
                    _CategoryTile(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'Chat',
                      subtitle: 'Direct stakeholder messaging',
                      onTap: () => context.go(RoutePaths.chat),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxl),

                // 3. Featured Listings
                SectionHeader(
                  title: 'Featured Materials',
                  subtitle: 'Explore materials from registered suppliers.',
                  actionLabel: 'View all',
                  onAction: () => context.go(RoutePaths.materials),
                ),
                const SizedBox(height: AppSpacing.md),
                materialsAsync.when(
                  loading: () => const LoadingSkeleton(height: 180),
                  error: (e, _) => Text('Unable to load materials: $e'),
                  data: (materials) => ResponsiveCardGrid(
                    children: [
                      for (final item in materials.take(3))
                        AppCard(
                          padding: EdgeInsets.zero,
                          onTap: () =>
                              context.go(RoutePaths.materialDetail(item.id)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ConstructionVisual(
                                icon: Icons.inventory_2_outlined,
                                label: item.category,
                                height: 112,
                              ),
                              Padding(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: theme.textTheme.titleMedium,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '${Formatters.currency(item.price)} / ${item.unit}',
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            color:
                                                theme.brightness ==
                                                    Brightness.dark
                                                ? AppColors.constructionYellow
                                                : AppColors.primaryNavy,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    InfoRow(
                                      icon: Icons.location_on_outlined,
                                      label: item.location,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),

                // Featured Jobs & Equipment snapshot
                SectionHeader(
                  title: 'Open Construction Jobs',
                  subtitle: 'Explore open job postings from contractors.',
                  actionLabel: 'Browse jobs',
                  onAction: () => context.go(RoutePaths.jobs),
                ),
                const SizedBox(height: AppSpacing.md),
                jobsAsync.when(
                  loading: () => const LoadingSkeleton(height: 150),
                  error: (e, _) => Text('Unable to load jobs: $e'),
                  data: (jobs) => ResponsiveCardGrid(
                    minDesktopColumns: 2,
                    children: [
                      for (final job in jobs.take(2))
                        AppCard(
                          onTap: () => context.go(RoutePaths.jobDetail(job.id)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      job.title,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                  ),
                                  StatusBadge(
                                    label: job.status.label,
                                    tone: job.status == JobStatus.open
                                        ? StatusBadgeTone.success
                                        : StatusBadgeTone.info,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                job.contractorName,
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: AppSpacing.md,
                                runSpacing: 6,
                                children: [
                                  InfoRow(
                                    icon: Icons.payments_outlined,
                                    label:
                                        '${Formatters.currency(job.salary)}/${job.salaryUnit}',
                                  ),
                                  InfoRow(
                                    icon: Icons.location_on_outlined,
                                    label: job.location,
                                  ),
                                  InfoRow(
                                    icon: Icons.groups_outlined,
                                    label: '${job.workersRequired} workers',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),

                SectionHeader(
                  title: 'Heavy Equipment for Hire',
                  subtitle: 'Explore equipment listed by verified owners.',
                  actionLabel: 'All equipment',
                  onAction: () => context.go(RoutePaths.equipment),
                ),
                const SizedBox(height: AppSpacing.md),
                equipmentAsync.when(
                  loading: () => const LoadingSkeleton(height: 160),
                  error: (e, _) => Text('Unable to load equipment: $e'),
                  data: (list) => ResponsiveCardGrid(
                    children: [
                      for (final item in list.take(3))
                        AppCard(
                          onTap: () =>
                              context.go(RoutePaths.equipmentDetail(item.id)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      item.category,
                                      style: theme.textTheme.labelSmall,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  StatusBadge(
                                    label: item.isAvailable
                                        ? 'Available'
                                        : 'Booked',
                                    tone: item.isAvailable
                                        ? StatusBadgeTone.success
                                        : StatusBadgeTone.neutral,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                item.name,
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${Formatters.currency(item.rentalPrice)} ${item.priceUnit.label}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: theme.brightness == Brightness.dark
                                      ? AppColors.constructionYellow
                                      : AppColors.primaryNavy,
                                ),
                              ),
                              const SizedBox(height: 8),
                              InfoRow(
                                icon: Icons.location_on_outlined,
                                label: item.location,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),

                // 4. Approved AI Features (clearly labeled preview — exactly two)
                const SectionHeader(
                  title: 'Planned AI Capabilities',
                  subtitle: 'Two transparent rule-based recommendation features built directly into the marketplace.',
                ),
                const SizedBox(height: AppSpacing.md),
                ResponsiveCardGrid(
                  minDesktopColumns: 2,
                  children: [
                    _AiFeatureCard(
                      icon: Icons.handshake_outlined,
                      title: 'AI Worker–Job Matching',
                      description: 'Match contractor site requirements with skilled workers inside the Workers and Jobs modules by trade, location, and availability.',
                      actionLabel: 'Explore Workers',
                      onTap: () => context.go(RoutePaths.workers),
                    ),
                    _AiFeatureCard(
                      icon: Icons.auto_graph_outlined,
                      title: 'AI Material & Supplier Recommendation',
                      description: 'Surface relevant suppliers and bulk material options inside the Materials and Suppliers modules using authorized listings.',
                      actionLabel: 'Explore Materials',
                      onTap: () => context.go(RoutePaths.materials),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxl),

                // 5. Built for 4 Roles / Platform Benefits
                const SectionHeader(
                  title: 'One Platform for Four Roles',
                  subtitle: 'Consistent role mapping shared across Web, Android, and PostgreSQL RLS.',
                ),
                const SizedBox(height: AppSpacing.md),
                ResponsiveCardGrid(
                  minDesktopColumns: 4,
                  children: [
                    for (final (role, desc, icon) in const [
                      (
                        UserRole.contractor,
                        'Post jobs, hire crews, order bulk materials, and book equipment.',
                        Icons.apartment_rounded,
                      ),
                      (
                        UserRole.worker,
                        'Showcase verified skills, set expected wages, and apply to nearby jobs.',
                        Icons.handyman_outlined,
                      ),
                      (
                        UserRole.supplier,
                        'Publish material catalogs, manage stock quantities, and fulfill orders.',
                        Icons.local_shipping_outlined,
                      ),
                      (
                        UserRole.equipmentOwner,
                        'List machinery with hourly/daily/weekly rates and approve rentals.',
                        Icons.agriculture_outlined,
                      ),
                    ])
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(icon, color: AppColors.yellowHover, size: 24),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              role.label,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(desc, style: theme.textTheme.bodySmall),
                          ],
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

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurfaceVariant
                  : AppColors.yellowSoft,
              borderRadius: AppSpacing.borderRadiusSm,
            ),
            child: Icon(
              icon,
              size: 22,
              color: isDark
                  ? AppColors.constructionYellow
                  : AppColors.primaryNavy,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AiFeatureCard extends StatelessWidget {
  const _AiFeatureCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StatusBadge(
            label: 'Rule-Based',
            tone: StatusBadgeTone.info,
            icon: Icons.auto_graph_outlined,
          ),
          const SizedBox(height: AppSpacing.sm),
          Icon(icon, size: 26, color: AppColors.yellowHover),
          const SizedBox(height: AppSpacing.xs),
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(description, style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                actionLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.brightness == Brightness.dark
                      ? AppColors.constructionYellow
                      : AppColors.primaryNavy,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.arrow_forward_rounded, size: 15),
            ],
          ),
        ],
      ),
    );
  }
}
