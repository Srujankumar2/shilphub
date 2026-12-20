import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/formatters.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/error_state_view.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/providers/app_providers.dart';

class SupplierDetailScreen extends ConsumerWidget {
  const SupplierDetailScreen({super.key, required this.supplierId});

  final String supplierId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final suppliersAsync = ref.watch(suppliersProvider);
    final materialsAsync = ref.watch(materialsProvider);

    return suppliersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorStateView(title: 'Error', message: '$e'),
      data: (suppliers) {
        final supplier = suppliers.where((s) => s.id == supplierId).firstOrNull;
        if (supplier == null) {
          return ErrorStateView(
            title: 'Supplier not found',
            message: 'Could not locate supplier "$supplierId".',
            actionLabel: 'Back to Suppliers',
            onAction: () => context.go(RoutePaths.suppliers),
          );
        }

        final catalog =
            materialsAsync.value
                ?.where((m) => m.supplierId == supplier.id)
                .toList() ??
            const [];

        return SingleChildScrollView(
          child: ContentContainer(
            maxWidth: 960,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: () => context.go(RoutePaths.suppliers),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('All Suppliers'),
                ),
                const SizedBox(height: AppSpacing.sm),
                const DemoDataBanner(),
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        supplier.fullName,
                        style: theme.textTheme.headlineMedium,
                      ),
                      if (supplier.companyName != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          supplier.companyName!,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.lg,
                        runSpacing: AppSpacing.xs,
                        children: [
                          InfoRow(
                            icon: Icons.location_on_outlined,
                            label: supplier.location,
                          ),
                          InfoRow(
                            icon: Icons.phone_outlined,
                            label: supplier.phoneNumber,
                          ),
                        ],
                      ),
                      if (supplier.bio != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        Text(supplier.bio!, style: theme.textTheme.bodyMedium),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      AppButton(
                        label: 'Contact Supplier',
                        icon: Icons.chat_bubble_outline_rounded,
                        onPressed: () => context.go(RoutePaths.chat),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(
                  title: 'Available Materials (${catalog.length})',
                  subtitle: 'Catalog listings from this supplier (demo data)',
                ),
                const SizedBox(height: AppSpacing.md),
                ResponsiveCardGrid(
                  minDesktopColumns: 2,
                  children: [
                    for (final item in catalog)
                      AppCard(
                        onTap: () =>
                            context.go(RoutePaths.materialDetail(item.id)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.name, style: theme.textTheme.titleMedium),
                            const SizedBox(height: 4),
                            Text(
                              '${Formatters.currency(item.price)} / ${item.unit}',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Available: ${item.quantity} ${item.unit}s',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
