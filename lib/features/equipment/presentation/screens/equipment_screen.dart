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
import 'package:shilphub/core/widgets/status_badge.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';

class EquipmentScreen extends ConsumerStatefulWidget {
  const EquipmentScreen({super.key});

  @override
  ConsumerState<EquipmentScreen> createState() => _EquipmentScreenState();
}

class _EquipmentScreenState extends ConsumerState<EquipmentScreen> {
  String _query = '';
  String? _category;
  bool _availableOnly = false;
  double? _maxDistanceKm;
  bool _sortByNearest = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = Breakpoints.isMobile(context);
    final isLive = ref.watch(isLiveMarketplaceProvider);
    final authUser = ref.watch(authenticatedProfileProvider);
    final canPostEquipment =
        !isLive ||
        (authUser != null &&
            authUser.isActive &&
            (authUser.hasRole(UserRole.equipmentOwner) ||
                authUser.isActiveSuperAdmin));
    final equipmentAsync = ref.watch(equipmentListProvider);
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
                        Text('Equipment', style: theme.textTheme.headlineSmall),
                        const SizedBox(height: 4),
                        Text(
                          'Rent heavy construction machinery with hourly, daily, or weekly rates.',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                    if (canPostEquipment)
                      AppButton(
                        label: 'Post Equipment',
                        variant: AppButtonVariant.accent,
                        icon: Icons.add_rounded,
                        onPressed: () => context.go(RoutePaths.postEquipment),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (!isLive) ...[
                  const DemoDataBanner(),
                  const SizedBox(height: AppSpacing.md),
                ],
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: isMobile ? double.infinity : 300,
                      child: SearchInput(
                        hintText: 'Search equipment, owner, or city…',
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                    SizedBox(
                      width: isMobile ? double.infinity : 220,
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
                          for (final cat in AppConstants.equipmentCategories)
                            DropdownMenuItem(value: cat, child: Text(cat)),
                        ],
                        onChanged: (v) => setState(() => _category = v),
                      ),
                    ),
                    FilterChip(
                      label: const Text('Available only'),
                      selected: _availableOnly,
                      onSelected: (v) => setState(() => _availableOnly = v),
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
                equipmentAsync.when(
                  loading: () => const LoadingSkeleton(height: 220),
                  error: (e, _) => Text('Error loading equipment: $e'),
                  data: (list) {
                    double? distOf(double? lat, double? lng) =>
                        activeLocation?.hasValidCoordinates == true
                        ? GeoUtils.haversineDistanceKm(
                            lat1: activeLocation!.latitude,
                            lng1: activeLocation.longitude,
                            lat2: lat,
                            lng2: lng,
                          )
                        : null;

                    final filtered = list.where((e) {
                      if (_availableOnly && !e.isAvailable) return false;
                      if (_category != null && e.category != _category) {
                        return false;
                      }
                      if (_maxDistanceKm != null) {
                        final d = distOf(e.latitude, e.longitude);
                        if (d == null || d > _maxDistanceKm!) return false;
                      }
                      final q = _query.trim().toLowerCase();
                      if (q.isEmpty) return true;
                      return '${e.name} ${e.category} ${e.ownerName} ${e.location}'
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
                        icon: Icons.precision_manufacturing_outlined,
                        title: 'No matching equipment',
                        description: 'Try adjusting your search or filters.',
                      );
                    }

                    return ResponsiveCardGrid(
                      children: [
                        for (final item in filtered)
                          AppCard(
                            padding: EdgeInsets.zero,
                            onTap: () =>
                                context.go(RoutePaths.equipmentDetail(item.id)),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ConstructionVisual(
                                  icon: Icons.precision_manufacturing_outlined,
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
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.name,
                                              style:
                                                  theme.textTheme.titleMedium,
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
                                      const SizedBox(height: 6),
                                      Text(
                                        '${Formatters.currency(item.rentalPrice)} ${item.priceUnit.label}',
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
                                        icon: Icons.business_outlined,
                                        label: item.ownerName,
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
