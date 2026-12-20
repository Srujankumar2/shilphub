import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';

/// Hub screen for mobile bottom navigation providing direct access to
/// Workers, Materials, Suppliers, Equipment, Rentals, and Orders.
class MarketplaceScreen extends StatelessWidget {
  const MarketplaceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    const items = [
      (
        'Workers',
        'Skilled trades, wages & availability',
        Icons.engineering_outlined,
        RoutePaths.workers,
      ),
      (
        'Materials',
        'Cement, steel, blocks, sand & fittings',
        Icons.inventory_2_outlined,
        RoutePaths.materials,
      ),
      (
        'Suppliers',
        'Discover verified material suppliers',
        Icons.store_mall_directory_outlined,
        RoutePaths.suppliers,
      ),
      (
        'Equipment',
        'Excavators, cranes, mixers & generators',
        Icons.precision_manufacturing_outlined,
        RoutePaths.equipment,
      ),
      (
        'Rentals',
        'Bookings, approvals & rental history',
        Icons.event_available_outlined,
        RoutePaths.rentals,
      ),
      (
        'Orders',
        'Material orders & delivery status',
        Icons.receipt_long_outlined,
        RoutePaths.orders,
      ),
    ];

    return SingleChildScrollView(
      child: ContentContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(
              title: 'Marketplace',
              subtitle: 'Browse construction talent, supplies, vendors, and heavy equipment.',
            ),
            const SizedBox(height: AppSpacing.md),
            const DemoDataBanner(),
            const SizedBox(height: AppSpacing.lg),
            ResponsiveCardGrid(
              minDesktopColumns: 3,
              children: [
                for (final (title, subtitle, icon, path) in items)
                  AppCard(
                    onTap: () => context.go(path),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            color: AppColors.primaryNavy,
                            borderRadius: AppSpacing.borderRadiusSm,
                          ),
                          child: Icon(
                            icon,
                            color: AppColors.constructionYellow,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: theme.textTheme.titleMedium),
                              const SizedBox(height: 2),
                              Text(subtitle, style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
