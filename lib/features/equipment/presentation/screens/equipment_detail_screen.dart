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
import 'package:shilphub/models/equipment_model.dart';
import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';
import 'package:shilphub/repositories/supabase/supabase_rental_repository.dart';

class EquipmentDetailScreen extends ConsumerWidget {
  const EquipmentDetailScreen({super.key, required this.equipmentId});

  final String equipmentId;

  Future<void> _showRentalDialog(
    BuildContext context,
    WidgetRef ref,
    EquipmentModel item,
  ) async {
    final user = ref.read(authenticatedProfileProvider);
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sign in to request an equipment rental.'),
        ),
      );
      await context.push(RoutePaths.login);
      return;
    }

    var startDate = DateTime.now().add(const Duration(days: 2));
    var endDate = DateTime.now().add(const Duration(days: 4));
    var fulfillment = FulfillmentMethod.delivery;
    double? destLat;
    double? destLng;
    final addrCtrl = TextEditingController(text: user.location);
    final formKey = GlobalKey<FormState>();

    // Same safe DialogRoute + route.completed lifecycle pattern as Material Details.
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<bool>(
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: Text('Rent ${item.name}'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today_outlined, size: 16),
                      label: Text('Start: ${Formatters.date(startDate)}'),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: dialogCtx,
                          initialDate: startDate,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(
                            const Duration(days: 365),
                          ),
                        );
                        if (picked != null && dialogCtx.mounted) {
                          setDialogState(() {
                            startDate = picked;
                            if (!endDate.isAfter(startDate)) {
                              endDate = startDate.add(const Duration(days: 1));
                            }
                          });
                        }
                      },
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.event_outlined, size: 16),
                      label: Text('End: ${Formatters.date(endDate)}'),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: dialogCtx,
                          initialDate: endDate,
                          firstDate: startDate.add(const Duration(days: 1)),
                          lastDate: DateTime.now().add(
                            const Duration(days: 366),
                          ),
                        );
                        if (picked != null && dialogCtx.mounted) {
                          setDialogState(() => endDate = picked);
                        }
                      },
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
                          child: Text('Delivery to Site'),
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
                          : 'Site / Delivery Location',
                      validator: (v) =>
                          Validators.requiredField(v, fieldName: 'Location'),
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
                                  : 'Select Site Location',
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
                          ? 'Coordinates set (${destLat!.toStringAsFixed(4)}, ${destLng!.toStringAsFixed(4)}) — road route available after booking.'
                          : 'No map coordinates selected. Select on Map so road distance & route map can be calculated.',
                      style: Theme.of(dialogCtx).textTheme.bodySmall?.copyWith(
                        color: destLat != null
                            ? AppColors.success
                            : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Billable duration and total are calculated server-side (CEIL rounding) with overlapping-booking protection.',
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
              child: const Text('Submit Request'),
            ),
          ],
        ),
      ),
    );

    final confirmed = await navigator.push<bool>(route);
    await route.completed;

    final addrText = addrCtrl.text.trim();
    addrCtrl.dispose();
    if (confirmed != true || !context.mounted) return;

    final repo = ref.read(rentalRepositoryProvider);
    if (repo is! SupabaseRentalRepository) return;

    try {
      await repo.requestRental(
        equipmentId: item.id,
        startDate: startDate,
        endDate: endDate,
        fulfillmentMethod: fulfillment,
        destinationAddress: addrText,
        destinationLat: destLat,
        destinationLng: destLng,
      );
      if (!context.mounted) return;
      ref.invalidate(rentalsProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Rental requested! Open View Map in Rentals for route.',
          ),
        ),
      );
      context.go(RoutePaths.rentals);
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
    final equipmentAsync = ref.watch(equipmentListProvider);

    return equipmentAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorStateView(title: 'Error', message: '$e'),
      data: (list) {
        final item = list.where((e) => e.id == equipmentId).firstOrNull;
        if (item == null) {
          return ErrorStateView(
            title: 'Equipment not found',
            message: 'Could not locate equipment "$equipmentId".',
            actionLabel: 'Back to Equipment',
            onAction: () => context.go(RoutePaths.equipment),
          );
        }

        return SingleChildScrollView(
          child: ContentContainer(
            maxWidth: 880,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: () => context.go(RoutePaths.equipment),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('All Equipment'),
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
                        icon: Icons.precision_manufacturing_outlined,
                        label: item.category,
                        height: 180,
                        imageUrl: item.imageUrl,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                StatusBadge(
                                  label: item.category,
                                  tone: StatusBadgeTone.info,
                                ),
                                StatusBadge(
                                  label: item.isAvailable
                                      ? 'Available'
                                      : 'Currently Booked',
                                  tone: item.isAvailable
                                      ? StatusBadgeTone.success
                                      : StatusBadgeTone.neutral,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              item.name,
                              style: theme.textTheme.headlineMedium,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              '${Formatters.currency(item.rentalPrice)} ${item.priceUnit.label}',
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
                                  icon: Icons.business_outlined,
                                  label: item.ownerName,
                                ),
                                InfoRow(
                                  icon: Icons.location_on_outlined,
                                  label: item.location,
                                ),
                                InfoRow(
                                  icon: Icons.shield_outlined,
                                  label: item.ownerPhone.isNotEmpty
                                      ? item.ownerPhone
                                      : 'Exact yard shared after booking',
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
                            const SizedBox(height: AppSpacing.xl),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              children: [
                                AppButton(
                                  label: isLive
                                      ? 'Request Rental'
                                      : 'Request Rental (Offline Preview)',
                                  variant: AppButtonVariant.accent,
                                  onPressed: () {
                                    if (isLive) {
                                      _showRentalDialog(context, ref, item);
                                    } else {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Connect Supabase via config/env.staging.json to request live rentals.',
                                              ),
                                            ),
                                          );
                                    }
                                  },
                                ),
                                AppButton(
                                  label: 'Contact Owner',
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
              ],
            ),
          ),
        );
      },
    );
  }
}
