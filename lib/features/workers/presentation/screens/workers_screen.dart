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
import 'package:shilphub/core/widgets/error_state_view.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/core/widgets/status_badge.dart';
import 'package:shilphub/features/workers/presentation/widgets/worker_profile_editor_dialog.dart';
import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/models/worker_profile_model.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';

class WorkersScreen extends ConsumerStatefulWidget {
  const WorkersScreen({super.key});

  @override
  ConsumerState<WorkersScreen> createState() => _WorkersScreenState();
}

class _WorkersScreenState extends ConsumerState<WorkersScreen> {
  String _query = '';
  String? _selectedSkill;
  bool _availableOnly = false;
  double? _maxDistanceKm;
  bool _sortByNearest = false;
  Future<List<WorkerProfileModel>>? _nearbyFuture;
  String _lastNearbyKey = '';

  void _refreshNearbyIfNeeded({
    required double? lat,
    required double? lng,
    required double? radiusKm,
    required String? skill,
    required bool isLive,
  }) {
    if (!isLive || lat == null || lng == null || radiusKm == null) {
      _nearbyFuture = null;
      _lastNearbyKey = '';
      return;
    }
    final key = '$lat:$lng:$radiusKm:${skill ?? ''}';
    if (key != _lastNearbyKey) {
      _lastNearbyKey = key;
      _nearbyFuture = ref
          .read(workerRepositoryProvider)
          .getWorkers(
            nearLat: lat,
            nearLng: lng,
            maxRadiusKm: radiusKm,
            skill: skill,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = Breakpoints.isMobile(context);
    final isLive = ref.watch(isWorkersJobsLiveProvider);
    final authProfile = ref.watch(authenticatedProfileProvider);
    final isWorkerAccount =
        authProfile != null &&
        authProfile.hasRole(UserRole.worker) &&
        authProfile.isActive;
    final myWorkerAsync = isLive && isWorkerAccount
        ? ref.watch(myWorkerProfileProvider)
        : null;
    final activeLocation = ref.watch(activeLocationProvider);

    final useServerNearby =
        isLive &&
        activeLocation?.hasValidCoordinates == true &&
        _maxDistanceKm != null;
    _refreshNearbyIfNeeded(
      lat: activeLocation?.latitude,
      lng: activeLocation?.longitude,
      radiusKm: _maxDistanceKm,
      skill: _selectedSkill,
      isLive: isLive,
    );

    final workersAsync = ref.watch(workersProvider);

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
                        Text('Workers', style: theme.textTheme.headlineSmall),
                        const SizedBox(height: 4),
                        Text(
                          'Find skilled construction professionals by trade, experience, and availability.',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                    if (isLive && isWorkerAccount)
                      AppButton(
                        label: myWorkerAsync?.asData?.value != null
                            ? 'Edit Worker Profile'
                            : 'Create Worker Profile',
                        variant: AppButtonVariant.accent,
                        icon: Icons.engineering_outlined,
                        onPressed: () async {
                          final saved = await showWorkerProfileEditorDialog(
                            context,
                            userProfile: authProfile,
                            existing: myWorkerAsync?.asData?.value,
                          );
                          if (saved && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Worker profile saved.'),
                              ),
                            );
                          }
                        },
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (!isLive) ...[
                  const DemoDataBanner(),
                  const SizedBox(height: AppSpacing.sm),
                ],
                const AiFeatureNotice(
                  icon: Icons.handshake_outlined,
                  title: 'AI Worker–Job Matching (Rule-Based)',
                  description: 'Workers are matched against open jobs using explainable weights for skills, availability, experience, and approximate proximity. Not a trained ML model.',
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: isMobile ? double.infinity : 320,
                      child: SearchInput(
                        hintText: 'Search name, skill, or city…',
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                    SizedBox(
                      width: isMobile ? 190 : 200,
                      child: DropdownButtonFormField<String?>(
                        initialValue: _selectedSkill,
                        isDense: true,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Skill',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('All skills'),
                          ),
                          for (final skill in AppConstants.workerSkills)
                            DropdownMenuItem(value: skill, child: Text(skill)),
                        ],
                        onChanged: (v) => setState(() => _selectedSkill = v),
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
                if (useServerNearby)
                  FutureBuilder<List<WorkerProfileModel>>(
                    future: _nearbyFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const LoadingSkeleton(height: 220);
                      }
                      if (snapshot.hasError) {
                        return ErrorStateView(
                          title: 'Could not load nearby workers',
                          message: '${snapshot.error}',
                          actionLabel: 'Retry',
                          onAction: () => setState(() => _lastNearbyKey = ''),
                        );
                      }
                      return _buildWorkersGrid(
                        context,
                        snapshot.data ?? const [],
                        activeLocation: activeLocation,
                      );
                    },
                  )
                else
                  workersAsync.when(
                    loading: () => const LoadingSkeleton(height: 220),
                    error: (e, _) => ErrorStateView(
                      title: 'Could not load workers',
                      message: '$e',
                      actionLabel: 'Retry',
                      onAction: () => ref.invalidate(workersProvider),
                    ),
                    data: (workers) => _buildWorkersGrid(
                      context,
                      workers,
                      activeLocation: activeLocation,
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

  Widget _buildWorkersGrid(
    BuildContext context,
    List<WorkerProfileModel> workers, {
    required SavedAddressModel? activeLocation,
  }) {
    final theme = Theme.of(context);

    double? distOf(WorkerProfileModel w) {
      if (w.distanceKm != null) return w.distanceKm;
      if (activeLocation != null && activeLocation.hasValidCoordinates) {
        return GeoUtils.haversineDistanceKm(
          lat1: activeLocation.latitude,
          lng1: activeLocation.longitude,
          lat2: w.latitude,
          lng2: w.longitude,
        );
      }
      return null;
    }

    final filtered = workers.where((w) {
      if (_availableOnly && !w.isAvailable) return false;
      if (_selectedSkill != null && !w.skills.contains(_selectedSkill)) {
        return false;
      }
      if (_maxDistanceKm != null) {
        final d = distOf(w);
        if (d == null || d > _maxDistanceKm!) return false;
      }
      final q = _query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return '${w.fullName} ${w.location} ${w.skills.join(' ')}'
          .toLowerCase()
          .contains(q);
    }).toList();

    if (_sortByNearest &&
        activeLocation != null &&
        activeLocation.hasValidCoordinates) {
      filtered.sort((a, b) {
        final da = distOf(a) ?? double.infinity;
        final db = distOf(b) ?? double.infinity;
        return da.compareTo(db);
      });
    }

    if (filtered.isEmpty) {
      return const EmptyStateView(
        icon: Icons.engineering_outlined,
        title: 'No matching workers',
        description: 'No workers match your current filters yet. Try clearing filters or creating a worker profile.',
      );
    }

    return ResponsiveCardGrid(
      children: [
        for (final worker in filtered)
          AppCard(
            onTap: () => context.go(RoutePaths.workerDetail(worker.id)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: AppColors.primaryNavy,
                      child: Text(
                        worker.fullName.trim().isNotEmpty
                            ? worker.fullName
                                  .trim()
                                  .characters
                                  .first
                                  .toUpperCase()
                            : 'W',
                        style: const TextStyle(
                          color: AppColors.constructionYellow,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  worker.fullName,
                                  style: theme.textTheme.titleMedium,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (worker.isVerified) ...[
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.verified_rounded,
                                  size: 16,
                                  color: AppColors.success,
                                ),
                              ],
                            ],
                          ),
                          Text(
                            '${worker.experienceYears} yrs · ${worker.serviceRadiusKm} km radius',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(
                      label: worker.isAvailable ? 'Available' : 'Busy',
                      tone: worker.isAvailable
                          ? StatusBadgeTone.success
                          : StatusBadgeTone.neutral,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final skill in worker.skills)
                      StatusBadge(label: skill, tone: StatusBadgeTone.info),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${Formatters.currency(worker.expectedWage)} / ${worker.wageUnit}',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                InfoRow(
                  icon: Icons.location_on_outlined,
                  label: [
                    worker.location,
                    if (distOf(worker) != null)
                      GeoUtils.formatDistance(
                        distOf(worker),
                        isRoadDistance: false,
                      )!,
                  ].join(' · '),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
