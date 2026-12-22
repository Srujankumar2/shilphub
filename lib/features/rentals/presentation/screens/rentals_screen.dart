import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/core/responsive/breakpoints.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/formatters.dart';
import 'package:shilphub/core/utils/geo_utils.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_footer.dart';
import 'package:shilphub/core/widgets/empty_state_view.dart';
import 'package:shilphub/core/widgets/error_state_view.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/core/widgets/route_map_sheet.dart';
import 'package:shilphub/core/widgets/status_badge.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';
import 'package:shilphub/repositories/supabase/supabase_rental_repository.dart';

class RentalsScreen extends ConsumerStatefulWidget {
  const RentalsScreen({super.key});

  @override
  ConsumerState<RentalsScreen> createState() => _RentalsScreenState();
}

class _RentalsScreenState extends ConsumerState<RentalsScreen> {
  bool _busy = false;

  StatusBadgeTone _tone(RentalStatus s) => switch (s) {
    RentalStatus.requested => StatusBadgeTone.warning,
    RentalStatus.approved => StatusBadgeTone.info,
    RentalStatus.active => StatusBadgeTone.success,
    RentalStatus.completed => StatusBadgeTone.neutral,
    RentalStatus.cancelled => StatusBadgeTone.error,
  };

  Future<void> _updateStatus(String rentalId, RentalStatus next) async {
    final repo = ref.read(rentalRepositoryProvider);
    if (repo is! SupabaseRentalRepository) return;
    setState(() => _busy = true);
    try {
      await repo.updateRentalStatus(rentalId: rentalId, newStatus: next);
      ref.invalidate(rentalsProvider);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Rental marked ${next.label}.')));
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = Breakpoints.isMobile(context);
    final isLive = ref.watch(isLiveMarketplaceProvider);
    final authUser = ref.watch(authenticatedProfileProvider);
    final rentalsAsync = (isLive && authUser == null)
        ? null
        : ref.watch(rentalsProvider);

    return SingleChildScrollView(
      child: Column(
        children: [
          ContentContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: 'Rentals',
                  subtitle: 'Track equipment bookings, dates, approvals, and server-calculated totals.',
                  actionLabel: 'Browse Equipment',
                  onAction: () => context.go(RoutePaths.equipment),
                ),
                const SizedBox(height: AppSpacing.md),
                if (!isLive) ...[
                  const DemoDataBanner(),
                  const SizedBox(height: AppSpacing.sm),
                ],
                const SizedBox(height: AppSpacing.sm),
                if (isLive && authUser == null)
                  EmptyStateView(
                    icon: Icons.lock_outline_rounded,
                    title: 'Sign in to view your rentals',
                    description: 'Equipment rentals are protected by RLS and visible only to the renter, owner, or active Super Admin.',
                    actionLabel: 'Sign In',
                    onAction: () => context.push(RoutePaths.login),
                  )
                else
                  rentalsAsync!.when(
                    loading: () => const LoadingSkeleton(height: 180),
                    error: (e, _) => ErrorStateView(
                      title: 'Could not load rentals',
                      message: '$e',
                      actionLabel: 'Retry',
                      onAction: () => ref.invalidate(rentalsProvider),
                    ),
                    data: (rentals) {
                      if (rentals.isEmpty) {
                        return EmptyStateView(
                          icon: Icons.event_available_outlined,
                          title: 'No rentals yet',
                          description: 'Browse equipment to submit a booking request with server-side conflict protection.',
                          actionLabel: 'Browse Equipment',
                          onAction: () => context.go(RoutePaths.equipment),
                        );
                      }
                      return ResponsiveCardGrid(
                        minDesktopColumns: 2,
                        children: [
                          for (final r in rentals)
                            AppCard(
                              onTap: () => context.go(
                                RoutePaths.equipmentDetail(r.equipmentId),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          r.equipmentName,
                                          style: theme.textTheme.titleMedium,
                                        ),
                                      ),
                                      StatusBadge(
                                        label: r.status.label,
                                        tone: _tone(r.status),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    r.ownerName,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Wrap(
                                    spacing: AppSpacing.md,
                                    runSpacing: 6,
                                    children: [
                                      InfoRow(
                                        icon: Icons.calendar_today_outlined,
                                        label: Formatters.dateRange(
                                          r.startDate,
                                          r.endDate,
                                        ),
                                      ),
                                      InfoRow(
                                        icon: Icons.timelapse_rounded,
                                        label:
                                            '${r.durationUnits} ${r.priceUnit.shortLabel}(s)',
                                      ),
                                      InfoRow(
                                        icon: Icons.location_on_outlined,
                                        label: r.location,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    'Est.: ${Formatters.currency(r.estimatedAmount)}',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  if (r.locationSnapshot != null)
                                    Text(
                                      GeoUtils.formatDistance(
                                            r
                                                    .locationSnapshot!
                                                    .roadDistanceKm ??
                                                GeoUtils.haversineDistanceKm(
                                                  lat1: r
                                                      .locationSnapshot!
                                                      .originLatitude,
                                                  lng1: r
                                                      .locationSnapshot!
                                                      .originLongitude,
                                                  lat2: r
                                                      .locationSnapshot!
                                                      .destinationLatitude,
                                                  lng2: r
                                                      .locationSnapshot!
                                                      .destinationLongitude,
                                                ),
                                            isRoadDistance: r
                                                .locationSnapshot!
                                                .hasRoadRoute,
                                          ) ??
                                          r.fulfillmentMethod.label,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Wrap(
                                    spacing: AppSpacing.xs,
                                    runSpacing: AppSpacing.xs,
                                    children: [
                                      if (isLive &&
                                          authUser != null &&
                                          (authUser.id == r.ownerId ||
                                              authUser.isActiveSuperAdmin)) ...[
                                        if (r.status == RentalStatus.requested)
                                          AppButton(
                                            label: 'Approve',
                                            variant: AppButtonVariant.accent,
                                            compact: true,
                                            onPressed: _busy
                                                ? null
                                                : () => _updateStatus(
                                                    r.id,
                                                    RentalStatus.approved,
                                                  ),
                                          ),
                                        if (r.status == RentalStatus.approved)
                                          AppButton(
                                            label: 'Activate',
                                            compact: true,
                                            onPressed: _busy
                                                ? null
                                                : () => _updateStatus(
                                                    r.id,
                                                    RentalStatus.active,
                                                  ),
                                          ),
                                        if (r.status == RentalStatus.active)
                                          AppButton(
                                            label: 'Complete',
                                            variant: AppButtonVariant.accent,
                                            compact: true,
                                            onPressed: _busy
                                                ? null
                                                : () => _updateStatus(
                                                    r.id,
                                                    RentalStatus.completed,
                                                  ),
                                          ),
                                      ],
                                      if (isLive &&
                                          authUser != null &&
                                          (r.status == RentalStatus.requested ||
                                              r.status ==
                                                  RentalStatus.approved))
                                        AppButton(
                                          label: authUser.id == r.ownerId
                                              ? 'Reject'
                                              : 'Cancel',
                                          variant: AppButtonVariant.outline,
                                          compact: true,
                                          onPressed: _busy
                                              ? null
                                              : () => _updateStatus(
                                                  r.id,
                                                  RentalStatus.cancelled,
                                                ),
                                        ),
                                      if (r.locationSnapshot != null)
                                        AppButton(
                                          label: 'View Map',
                                          icon: Icons.map_outlined,
                                          variant: AppButtonVariant.outline,
                                          compact: true,
                                          onPressed: () => showRouteMapDialog(
                                            context,
                                            title: '${r.equipmentName} Route',
                                            statusLabel: r.status.label,
                                            snapshot: r.locationSnapshot!,
                                            extraCharge: r.transportationCharge,
                                            extraChargeLabel:
                                                'Transportation charge',
                                          ),
                                        ),
                                    ],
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
