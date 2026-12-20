import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/responsive/breakpoints.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/geo_utils.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_footer.dart';
import 'package:shilphub/core/widgets/distance_filter_bar.dart';
import 'package:shilphub/core/widgets/empty_state_view.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/providers/app_providers.dart';

class SuppliersScreen extends ConsumerStatefulWidget {
  const SuppliersScreen({super.key});

  @override
  ConsumerState<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends ConsumerState<SuppliersScreen> {
  String _query = '';
  double? _maxDistanceKm;
  bool _sortByNearest = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = Breakpoints.isMobile(context);
    final isLive = ref.watch(isLiveMarketplaceProvider);
    final suppliersAsync = ref.watch(suppliersProvider);
    final activeLocation = ref.watch(activeLocationProvider);

    return SingleChildScrollView(
      child: Column(
        children: [
          ContentContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'Suppliers',
                  subtitle: 'Discover construction material suppliers and view their catalogs.',
                ),
                const SizedBox(height: AppSpacing.md),
                if (!isLive) ...[
                  const DemoDataBanner(),
                  const SizedBox(height: AppSpacing.sm),
                ],
                const AiFeatureNotice(
                  icon: Icons.auto_graph_outlined,
                  title: 'AI Material & Supplier Recommendation (Rule-Based)',
                  description: 'Suppliers are ranked using explainable stock, price, approximate distance, and verification signals. Not a trained ML model.',
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: isMobile ? double.infinity : 340,
                  child: SearchInput(
                    hintText: 'Search supplier name or city…',
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                DistanceFilterBar(
                  maxDistanceKm: _maxDistanceKm,
                  sortByNearest: _sortByNearest,
                  onMaxDistanceChanged: (v) =>
                      setState(() => _maxDistanceKm = v),
                  onSortByNearestChanged: (v) =>
                      setState(() => _sortByNearest = v),
                ),
                const SizedBox(height: AppSpacing.lg),
                suppliersAsync.when(
                  loading: () => const LoadingSkeleton(height: 180),
                  error: (e, _) => Text('Error loading suppliers: $e'),
                  data: (suppliers) {
                    double? distOf(double? lat, double? lng) =>
                        activeLocation?.hasValidCoordinates == true
                        ? GeoUtils.haversineDistanceKm(
                            lat1: activeLocation!.latitude,
                            lng1: activeLocation.longitude,
                            lat2: lat,
                            lng2: lng,
                          )
                        : null;

                    final filtered = suppliers.where((s) {
                      if (_maxDistanceKm != null) {
                        final d = distOf(s.latitude, s.longitude);
                        if (d == null || d > _maxDistanceKm!) return false;
                      }
                      final q = _query.trim().toLowerCase();
                      if (q.isEmpty) return true;
                      return '${s.fullName} ${s.companyName ?? ''} ${s.location}'
                          .toLowerCase()
                          .contains(q);
                    }).toList();

                    if (_sortByNearest &&
                        activeLocation?.hasValidCoordinates == true) {
                      filtered.sort((a, b) {
                        final da =
                            distOf(a.latitude, a.longitude) ?? double.infinity;
                        final db =
                            distOf(b.latitude, b.longitude) ?? double.infinity;
                        return da.compareTo(db);
                      });
                    }

                    if (filtered.isEmpty) {
                      return const EmptyStateView(
                        icon: Icons.store_mall_directory_outlined,
                        title: 'No matching suppliers',
                        description: 'Try a different search query.',
                      );
                    }

                    return ResponsiveCardGrid(
                      children: [
                        for (final supplier in filtered)
                          AppCard(
                            onTap: () => context.go(
                              RoutePaths.supplierDetail(supplier.id),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primaryNavy,
                                    borderRadius: AppSpacing.borderRadiusSm,
                                  ),
                                  child: const Icon(
                                    Icons.store_mall_directory_outlined,
                                    color: AppColors.constructionYellow,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  supplier.fullName,
                                  style: theme.textTheme.titleMedium,
                                ),
                                if (supplier.companyName != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    supplier.companyName!,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  supplier.bio ?? '',
                                  style: theme.textTheme.bodySmall,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                InfoRow(
                                  icon: Icons.location_on_outlined,
                                  label: [
                                    supplier.location,
                                    if (distOf(
                                          supplier.latitude,
                                          supplier.longitude,
                                        ) !=
                                        null)
                                      GeoUtils.formatDistance(
                                        distOf(
                                          supplier.latitude,
                                          supplier.longitude,
                                        ),
                                        isRoadDistance: false,
                                      )!,
                                  ].join(' · '),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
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
