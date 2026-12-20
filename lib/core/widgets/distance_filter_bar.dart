import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/geo_utils.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/location_picker.dart';
import 'package:shilphub/providers/app_providers.dart';

/// Reusable nearby search & distance filter bar shared across marketplace pages.
///
/// Uses straight-line Haversine distance when valid origin & item coordinates
/// exist; clearly distinguishes straight-line estimates from road distances.
class DistanceFilterBar extends ConsumerWidget {
  const DistanceFilterBar({
    super.key,
    required this.maxDistanceKm,
    required this.sortByNearest,
    required this.onMaxDistanceChanged,
    required this.onSortByNearestChanged,
  });

  final double? maxDistanceKm;
  final bool sortByNearest;
  final ValueChanged<double?> onMaxDistanceChanged;
  final ValueChanged<bool> onSortByNearestChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeLocation = ref.watch(activeLocationProvider);
    final hasCoords = activeLocation?.hasValidCoordinates == true;

    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AppButton(
          label: activeLocation != null ? activeLocation.label : 'Set Location',
          icon: Icons.location_on_outlined,
          variant: activeLocation != null
              ? AppButtonVariant.primary
              : AppButtonVariant.outline,
          compact: true,
          onPressed: () async {
            final selected = await showLocationPickerDialog(
              context,
              initialLocation: activeLocation,
            );
            if (selected != null) {
              ref.read(activeLocationProvider.notifier).setLocation(selected);
            }
          },
        ),
        if (activeLocation != null)
          IconButton(
            tooltip: 'Clear location',
            visualDensity: VisualDensity.compact,
            onPressed: () {
              ref.read(activeLocationProvider.notifier).setLocation(null);
              onMaxDistanceChanged(null);
              onSortByNearestChanged(false);
            },
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        SizedBox(
          width: 165,
          child: DropdownButtonFormField<double?>(
            initialValue: maxDistanceKm,
            isDense: true,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Distance',
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            items: [
              for (final km in kNearbyRadiusOptionsKm)
                DropdownMenuItem(
                  value: km,
                  child: Text(GeoUtils.radiusLabel(km)),
                ),
            ],
            onChanged: hasCoords ? onMaxDistanceChanged : null,
          ),
        ),
        FilterChip(
          label: const Text('Nearest first'),
          selected: sortByNearest && hasCoords,
          onSelected: hasCoords ? onSortByNearestChanged : null,
        ),
      ],
    );
  }
}
