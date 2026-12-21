import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/formatters.dart';
import 'package:shilphub/core/utils/validators.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_text_field.dart';
import 'package:shilphub/core/widgets/error_state_view.dart';
import 'package:shilphub/core/widgets/location_picker.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/core/widgets/status_badge.dart';
import 'package:shilphub/models/material_model.dart';
import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';
import 'package:shilphub/repositories/supabase/supabase_order_repository.dart';
import 'package:shilphub/services/explainable_ai_services.dart';

class MaterialDetailScreen extends ConsumerWidget {
  const MaterialDetailScreen({super.key, required this.materialId});

  final String materialId;

  Future<void> _showOrderDialog(
    BuildContext context,
    WidgetRef ref,
    MaterialModel item,
  ) async {
    final user = ref.read(authenticatedProfileProvider);
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to place a material order.')),
      );
      await context.push(RoutePaths.login);
      return;
    }

    final qtyCtrl = TextEditingController(text: '1');
    final addrCtrl = TextEditingController(text: user.location);
    var fulfillment = FulfillmentMethod.delivery;
    double? destLat;
    double? destLng;
    final formKey = GlobalKey<FormState>();

    // Preserve safe DialogRoute + route.completed lifecycle to avoid premature
    // TextEditingController disposal during dialog exit animation.
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<bool>(
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: Text('Order ${item.name}'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                      controller: qtyCtrl,
                      label: 'Quantity (${item.unit}s, max ${item.quantity})',
                      keyboardType: TextInputType.number,
                      validator: (v) =>
                          Validators.positiveNumber(v, fieldName: 'Quantity'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    DropdownButtonFormField<FulfillmentMethod>(
                      initialValue: fulfillment,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Fulfillment Method',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: FulfillmentMethod.delivery,
                          child: Text('Delivery'),
                        ),
                        DropdownMenuItem(
                          value: FulfillmentMethod.pickup,
                          child: Text('Customer Pickup'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setDialogState(() => fulfillment = v);
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppTextField(
                      controller: addrCtrl,
                      label: fulfillment == FulfillmentMethod.pickup
                          ? 'Your Starting Address'
                          : 'Delivery / Site Address',
                      validator: (v) =>
                          Validators.requiredField(v, fieldName: 'Address'),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        AppButton(
                          label: 'Select on Map / Saved Address',
                          variant: AppButtonVariant.outline,
                          icon: Icons.map_outlined,
                          compact: true,
                          onPressed: () async {
                            final picked = await showLocationPickerDialog(
                              dialogCtx,
                              title: fulfillment == FulfillmentMethod.pickup
                                  ? 'Select Starting Location'
                                  : 'Select Delivery Location',
                              startWithMap: true,
                            );
                            if (picked == null || !dialogCtx.mounted) return;
                            setDialogState(() {
                              addrCtrl.text = picked.formattedAddress;
                              if (picked.hasValidCoordinates) {
                                destLat = picked.latitude;
                                destLng = picked.longitude;
                              } else {
                                destLat = null;
                                destLng = null;
                              }
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      destLat != null && destLng != null
                          ? 'Coordinates set (${destLat!.toStringAsFixed(4)}, ${destLng!.toStringAsFixed(4)}) — road route available after order.'
                          : 'No map coordinates selected. Select on Map so road distance & route map can be calculated.',
                      style: Theme.of(dialogCtx).textTheme.bodySmall?.copyWith(
                        color: destLat != null
                            ? AppColors.success
                            : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Total price is calculated securely on the server with atomic stock reservation.',
                      style: Theme.of(dialogCtx).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(dialogCtx).pop(true);
                }
              },
              child: const Text('Place Order'),
            ),
          ],
        ),
      ),
    );

    final confirmed = await navigator.push<bool>(route);

    // Wait until the dialog is fully removed before disposing controllers.
    await route.completed;

    final qtyText = qtyCtrl.text.trim();
    final addrText = addrCtrl.text.trim();
    qtyCtrl.dispose();
    addrCtrl.dispose();
    if (confirmed != true || !context.mounted) return;

    final repo = ref.read(orderRepositoryProvider);
    if (repo is! SupabaseOrderRepository) return;

    try {
      await repo.placeOrder(
        materialId: item.id,
        quantity: double.parse(qtyText),
        fulfillmentMethod: fulfillment,
        destinationAddress: addrText,
        destinationLat: destLat,
        destinationLng: destLng,
      );
      if (!context.mounted) return;
      ref.invalidate(ordersProvider);
      ref.invalidate(materialsProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order placed! Open View Map in Orders for route.'),
        ),
      );
      context.go(RoutePaths.orders);
    } on AppException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isLive = ref.watch(isLiveMarketplaceProvider);
    final materialsAsync = ref.watch(materialsProvider);

    return materialsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorStateView(title: 'Error', message: '$e'),
      data: (materials) {
        final item = materials.where((m) => m.id == materialId).firstOrNull;
        if (item == null) {
          return ErrorStateView(
            title: 'Material not found',
            message: 'Could not locate material "$materialId".',
            actionLabel: 'Back to Materials',
            onAction: () => context.go(RoutePaths.materials),
          );
        }

        return SingleChildScrollView(
          child: ContentContainer(
            maxWidth: 880,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: () => context.go(RoutePaths.materials),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('All Materials'),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (!isLive) ...[
                  const DemoDataBanner(),
                  const SizedBox(height: AppSpacing.md),
                ],
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ConstructionVisual(
                        icon: Icons.inventory_2_outlined,
                        label: item.category,
                        height: 180,
                        imageUrl: item.imageUrl,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            StatusBadge(
                              label: item.category,
                              tone: StatusBadgeTone.info,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              item.name,
                              style: theme.textTheme.headlineMedium,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              '${Formatters.currency(item.price)} / ${item.unit}',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: theme.brightness == Brightness.dark
                                    ? AppColors.constructionYellow
                                    : AppColors.primaryNavy,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Wrap(
                              spacing: AppSpacing.lg,
                              runSpacing: AppSpacing.sm,
                              children: [
                                InfoRow(
                                  icon: Icons.layers_outlined,
                                  label:
                                      'Available quantity: ${item.quantity} ${item.unit}s',
                                ),
                                InfoRow(
                                  icon: Icons.location_on_outlined,
                                  label: item.location,
                                ),
                                InfoRow(
                                  icon: Icons.shield_outlined,
                                  label: item.supplierPhone.isNotEmpty
                                      ? item.supplierPhone
                                      : 'Exact address shared after order',
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            Text(
                              'Description',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              item.description,
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            Text(
                              'Supplier',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            InkWell(
                              onTap: () => context.go(
                                RoutePaths.supplierDetail(item.supplierId),
                              ),
                              child: Text(
                                item.supplierName,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  decoration: TextDecoration.underline,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              children: [
                                AppButton(
                                  label: isLive
                                      ? 'Place Order'
                                      : 'Order (Offline Preview)',
                                  variant: AppButtonVariant.accent,
                                  onPressed: () {
                                    if (isLive) {
                                      _showOrderDialog(context, ref, item);
                                    } else {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Connect Supabase via config/env.staging.json to place live orders.',
                                              ),
                                            ),
                                          );
                                    }
                                  },
                                ),
                                AppButton(
                                  label: 'Contact Supplier',
                                  variant: AppButtonVariant.outline,
                                  icon: Icons.chat_bubble_outline_rounded,
                                  onPressed: () => context.go(RoutePaths.chat),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                _MaterialAlternativesPanel(
                  target: item,
                  catalog: materials,
                  siteLocation: ref.watch(activeLocationProvider),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MaterialAlternativesPanel extends StatelessWidget {
  const _MaterialAlternativesPanel({
    required this.target,
    required this.catalog,
    required this.siteLocation,
  });

  final MaterialModel target;
  final List<MaterialModel> catalog;
  final SavedAddressModel? siteLocation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rawAlts = ExplainableRecommendationEngine.suggestMaterialAlternatives(
      target: target,
      catalog: catalog,
      minQuantity: 1,
      siteLocation: siteLocation,
      limit: 5,
    );

    final seenIds = <String>{target.id};
    final alternatives = <RankedMatch<MaterialModel>>[];
    for (final alt in rawAlts) {
      if (seenIds.add(alt.item.id)) {
        alternatives.add(alt);
      }
    }

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_graph_outlined,
                size: 20,
                color: AppColors.info,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Alternative Materials & Suppliers (Rule-Based)',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            target.quantity <= 0
                ? 'This material is currently out of stock. Consider these in-stock alternatives in ${target.category} (distinct suppliers prioritized).'
                : 'In-stock alternatives in ${target.category} ranked by stock, price, approximate proximity, and supplier verification. Not a trained ML model.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (alternatives.isEmpty)
            Text(
              'No other in-stock alternatives are currently listed in this category.',
              style: theme.textTheme.bodyMedium,
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final match in alternatives) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Row(
                      children: [
                        Flexible(
                          child: Text(
                            '${match.item.name} · ${Formatters.currency(match.item.price)}/${match.item.unit}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (match.item.supplierVerified) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified_rounded,
                            size: 14,
                            color: AppColors.success,
                          ),
                        ],
                      ],
                    ),
                    subtitle: Text(
                      '${match.item.supplierName}${match.item.supplierId == target.supplierId ? ' (same supplier)' : ''} · ${match.item.location} · ${match.item.quantity} ${match.item.unit} available\n${match.reasons.join(' · ')}',
                    ),
                    isThreeLine: true,
                    trailing: StatusBadge(
                      label: '${match.score}/100',
                      tone: match.score >= 70
                          ? StatusBadgeTone.success
                          : match.score >= 45
                          ? StatusBadgeTone.info
                          : StatusBadgeTone.neutral,
                    ),
                    onTap: () =>
                        context.go(RoutePaths.materialDetail(match.item.id)),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}
