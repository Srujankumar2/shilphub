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
import 'package:shilphub/core/utils/geo_utils.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_footer.dart';
import 'package:shilphub/core/widgets/distance_filter_bar.dart';
import 'package:shilphub/core/widgets/empty_state_view.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';
import 'package:shilphub/services/explainable_ai_services.dart';

class MaterialsScreen extends ConsumerStatefulWidget {
  const MaterialsScreen({super.key});

  @override
  ConsumerState<MaterialsScreen> createState() => _MaterialsScreenState();
}

class _MaterialsScreenState extends ConsumerState<MaterialsScreen> {
  String _query = '';
  String? _category;
  double? _maxDistanceKm;
  bool _sortByNearest = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = Breakpoints.isMobile(context);
    final isLive = ref.watch(isLiveMarketplaceProvider);
    final authUser = ref.watch(authenticatedProfileProvider);
    final canPostMaterial =
        !isLive ||
        (authUser != null &&
            authUser.isActive &&
            (authUser.hasRole(UserRole.supplier) ||
                authUser.isActiveSuperAdmin));
    final materialsAsync = ref.watch(materialsProvider);
    final activeLocation = ref.watch(activeLocationProvider);

    return SingleChildScrollView(
      child: Column(
        children: [
          ContentContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.sm,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Materials', style: theme.textTheme.headlineSmall),
                        const SizedBox(height: 4),
                        Text(
                          'Browse bulk construction materials from verified suppliers.',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                    if (canPostMaterial)
                      AppButton(
                        label: 'Post Material',
                        variant: AppButtonVariant.accent,
                        icon: Icons.add_rounded,
                        onPressed: () => context.go(RoutePaths.postMaterial),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (!isLive) ...[
                  const DemoDataBanner(),
                  const SizedBox(height: AppSpacing.sm),
                ],
                const AiFeatureNotice(
                  icon: Icons.auto_graph_outlined,
                  title: 'AI Material & Supplier Recommendation (Rule-Based)',
                  description: 'Ranks materials using explainable weights: stock (35 pts), price (30 pts), approximate proximity (25 pts), and verification (10 pts). Not a trained ML model.',
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    SizedBox(
                      width: isMobile ? double.infinity : 320,
                      child: SearchInput(
                        hintText: 'Search material, supplier, or city…',
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                    SizedBox(
                      width: isMobile ? double.infinity : 230,
                      child: DropdownButtonFormField<String?>(
                        initialValue: _category,
                        isDense: true,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('All categories'),
                          ),
                          for (final cat in AppConstants.materialCategories)
                            DropdownMenuItem(value: cat, child: Text(cat)),
                        ],
                        onChanged: (v) => setState(() => _category = v),
                      ),
                    ),
                  ],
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
                materialsAsync.when(
                  loading: () => const LoadingSkeleton(height: 220),
                  error: (e, _) => Text('Error loading materials: $e'),
                  data: (materials) {
                    double? distOf(double? lat, double? lng) =>
                        activeLocation?.hasValidCoordinates == true
                        ? GeoUtils.haversineDistanceKm(
                            lat1: activeLocation!.latitude,
                            lng1: activeLocation.longitude,
                            lat2: lat,
                            lng2: lng,
                          )
                        : null;

                    final filtered = materials.where((m) {
                      if (_category != null && m.category != _category) {
                        return false;
                      }
                      if (_maxDistanceKm != null) {
                        final d = distOf(m.latitude, m.longitude);
                        if (d == null || d > _maxDistanceKm!) return false;
                      }
                      final q = _query.trim().toLowerCase();
                      if (q.isEmpty) return true;
                      return '${m.name} ${m.category} ${m.supplierName} ${m.location}'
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
                    } else if (isLive && filtered.length > 1) {
                      // Apply transparent rule-based ranking when no explicit sort is selected.
                      final ranked =
                          ExplainableRecommendationEngine.recommendMaterials(
                            materials: filtered,
                            siteLocation: activeLocation,
                          );
                      filtered
                        ..clear()
                        ..addAll(ranked.map((r) => r.item));
                    }

                    if (filtered.isEmpty) {
                      return const EmptyStateView(
                        icon: Icons.inventory_2_outlined,
                        title: 'No matching materials',
                        description:
                            'Try another search term or category filter.',
                      );
                    }

                    return ResponsiveCardGrid(
                      children: [
                        for (final item in filtered)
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
                                  imageUrl: item.imageUrl,
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                      const SizedBox(height: 6),
                                      Text(
                                        'Available: ${item.quantity} ${item.unit}s',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                      const SizedBox(height: 6),
                                      InfoRow(
                                        icon:
                                            Icons.store_mall_directory_outlined,
                                        label: item.supplierName,
                                      ),
                                      const SizedBox(height: 4),
                                      InfoRow(
                                        icon: Icons.location_on_outlined,
                                        label: [
                                          item.location,
                                          if (distOf(
                                                item.latitude,
                                                item.longitude,
                                              ) !=
                                              null)
                                            GeoUtils.formatDistance(
                                              distOf(
                                                item.latitude,
                                                item.longitude,
                                              ),
                                              isRoadDistance: false,
                                            )!,
                                        ].join(' · '),
                                      ),
                                    ],
                                  ),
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
