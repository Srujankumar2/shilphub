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
import 'package:shilphub/repositories/supabase/supabase_order_repository.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  bool _busy = false;

  StatusBadgeTone _tone(OrderStatus s) => switch (s) {
    OrderStatus.pending => StatusBadgeTone.warning,
    OrderStatus.confirmed => StatusBadgeTone.info,
    OrderStatus.dispatched => StatusBadgeTone.info,
    OrderStatus.delivered => StatusBadgeTone.success,
    OrderStatus.cancelled => StatusBadgeTone.error,
  };

  Future<void> _updateStatus(String orderId, OrderStatus next) async {
    final repo = ref.read(orderRepositoryProvider);
    if (repo is! SupabaseOrderRepository) return;
    setState(() => _busy = true);
    try {
      await repo.updateOrderStatus(orderId: orderId, newStatus: next);
      ref.invalidate(ordersProvider);
      ref.invalidate(materialsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              next == OrderStatus.cancelled
                  ? 'Order cancelled and stock restored atomically.'
                  : 'Order marked ${next.label}.',
            ),
          ),
        );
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
    final ordersAsync = (isLive && authUser == null)
        ? null
        : ref.watch(ordersProvider);

    return SingleChildScrollView(
      child: Column(
        children: [
          ContentContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: 'Orders',
                  subtitle: 'View material orders, line items, suppliers, and delivery status.',
                  actionLabel: 'Browse Materials',
                  onAction: () => context.go(RoutePaths.materials),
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
                    title: 'Sign in to view your orders',
                    description: 'Material orders are protected by RLS and visible only to the buyer, supplier, or active Super Admin.',
                    actionLabel: 'Sign In',
                    onAction: () => context.push(RoutePaths.login),
                  )
                else
                  ordersAsync!.when(
                    loading: () => const LoadingSkeleton(height: 180),
                    error: (e, _) => ErrorStateView(
                      title: 'Could not load orders',
                      message: '$e',
                      actionLabel: 'Retry',
                      onAction: () => ref.invalidate(ordersProvider),
                    ),
                    data: (orders) {
                      if (orders.isEmpty) {
                        return EmptyStateView(
                          icon: Icons.receipt_long_outlined,
                          title: 'No orders yet',
                          description: 'Browse materials to place an order with atomic stock reservation.',
                          actionLabel: 'Browse Materials',
                          onAction: () => context.go(RoutePaths.materials),
                        );
                      }
                      return Column(
                        children: [
                          for (final order in orders)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.md,
                              ),
                              child: AppCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'Order ${order.id.length > 8 ? order.id.substring(0, 8) : order.id} · ${order.supplierName}',
                                            style: theme.textTheme.titleMedium,
                                          ),
                                        ),
                                        StatusBadge(
                                          label: order.status.label,
                                          tone: _tone(order.status),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    for (final item in order.items)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 4,
                                        ),
                                        child: Text(
                                          '${item.materialName} — ${item.quantity} ${item.unit} × ${Formatters.currency(item.unitPrice)}',
                                          style: theme.textTheme.bodyMedium,
                                        ),
                                      ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Wrap(
                                      spacing: AppSpacing.lg,
                                      runSpacing: 6,
                                      children: [
                                        InfoRow(
                                          icon: Icons.location_on_outlined,
                                          label: order.deliveryLocation,
                                        ),
                                        InfoRow(
                                          icon: Icons.calendar_today_outlined,
                                          label: Formatters.date(
                                            order.createdAt,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Wrap(
                                      spacing: AppSpacing.xs,
                                      runSpacing: AppSpacing.xs,
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Total: ${Formatters.currency(order.totalAmount)}',
                                              style: theme.textTheme.titleLarge,
                                            ),
                                            if (order.locationSnapshot != null)
                                              Text(
                                                GeoUtils.formatDistance(
                                                      order
                                                              .locationSnapshot!
                                                              .roadDistanceKm ??
                                                          GeoUtils.haversineDistanceKm(
                                                            lat1: order
                                                                .locationSnapshot!
                                                                .originLatitude,
                                                            lng1: order
                                                                .locationSnapshot!
                                                                .originLongitude,
                                                            lat2: order
                                                                .locationSnapshot!
                                                                .destinationLatitude,
                                                            lng2: order
                                                                .locationSnapshot!
                                                                .destinationLongitude,
                                                          ),
                                                      isRoadDistance: order
                                                          .locationSnapshot!
                                                          .hasRoadRoute,
                                                    ) ??
                                                    order
                                                        .fulfillmentMethod
                                                        .label,
                                                style:
                                                    theme.textTheme.bodySmall,
                                              ),
                                          ],
                                        ),
                                        Wrap(
                                          spacing: AppSpacing.xs,
                                          runSpacing: AppSpacing.xs,
                                          children: [
                                            if (isLive &&
                                                authUser != null &&
                                                (authUser.id ==
                                                        order.supplierId ||
                                                    authUser
                                                        .isActiveSuperAdmin)) ...[
                                              if (order.status ==
                                                  OrderStatus.pending)
                                                AppButton(
                                                  label: 'Confirm',
                                                  compact: true,
                                                  onPressed: _busy
                                                      ? null
                                                      : () => _updateStatus(
                                                          order.id,
                                                          OrderStatus.confirmed,
                                                        ),
                                                ),
                                              if (order.status ==
                                                  OrderStatus.confirmed)
                                                AppButton(
                                                  label: 'Dispatch',
                                                  compact: true,
                                                  onPressed: _busy
                                                      ? null
                                                      : () => _updateStatus(
                                                          order.id,
                                                          OrderStatus
                                                              .dispatched,
                                                        ),
                                                ),
                                              if (order.status ==
                                                  OrderStatus.dispatched)
                                                AppButton(
                                                  label: 'Deliver',
                                                  variant:
                                                      AppButtonVariant.accent,
                                                  compact: true,
                                                  onPressed: _busy
                                                      ? null
                                                      : () => _updateStatus(
                                                          order.id,
                                                          OrderStatus.delivered,
                                                        ),
                                                ),
                                            ],
                                            if (isLive &&
                                                authUser != null &&
                                                (order.status ==
                                                        OrderStatus.pending ||
                                                    order.status ==
                                                        OrderStatus.confirmed))
                                              AppButton(
                                                label: 'Cancel',
                                                variant:
                                                    AppButtonVariant.outline,
                                                compact: true,
                                                onPressed: _busy
                                                    ? null
                                                    : () => _updateStatus(
                                                        order.id,
                                                        OrderStatus.cancelled,
                                                      ),
                                              ),
                                            if (order.locationSnapshot != null)
                                              AppButton(
                                                label: 'View Map',
                                                icon: Icons.map_outlined,
                                                variant:
                                                    AppButtonVariant.outline,
                                                compact: true,
                                                onPressed: () =>
                                                    showRouteMapDialog(
                                                      context,
                                                      title:
                                                          'Order Route Details',
                                                      statusLabel:
                                                          order.status.label,
                                                      snapshot: order
                                                          .locationSnapshot!,
                                                      extraCharge:
                                                          order.deliveryCharge,
                                                      extraChargeLabel:
                                                          'Delivery charge',
                                                    ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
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
