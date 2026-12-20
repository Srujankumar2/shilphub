import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/geo_utils.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/status_badge.dart';
import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/providers/app_providers.dart';

/// Opens the reusable View Map modal for Material Orders and Equipment Rentals.
Future<void> showRouteMapDialog(
  BuildContext context, {
  required String title,
  required String statusLabel,
  required LocationSnapshot snapshot,
  double? extraCharge,
  String extraChargeLabel = 'Charge',
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 720),
        child: RouteMapView(
          title: title,
          statusLabel: statusLabel,
          snapshot: snapshot,
          extraCharge: extraCharge,
          extraChargeLabel: extraChargeLabel,
        ),
      ),
    ),
  );
}

/// Shared origin-to-destination map viewer with OpenStreetMap attribution.
///
/// Explicitly distinguishes Haversine straight-line preview from actual road
/// routes returned by a backend routing service (no simulated road routes!).
class RouteMapView extends ConsumerWidget {
  const RouteMapView({
    super.key,
    required this.title,
    required this.statusLabel,
    required this.snapshot,
    this.extraCharge,
    this.extraChargeLabel = 'Charge',
  });

  final String title;
  final String statusLabel;
  final LocationSnapshot snapshot;
  final double? extraCharge;
  final String extraChargeLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final origin = snapshot.originPoint;
    final dest = snapshot.destinationPoint;

    final straightLineKm = GeoUtils.haversineDistanceKm(
      lat1: origin?.latitude,
      lng1: origin?.longitude,
      lat2: dest?.latitude,
      lng2: dest?.longitude,
    );

    final distanceLabel = snapshot.hasRoadRoute
        ? GeoUtils.formatDistance(snapshot.roadDistanceKm, isRoadDistance: true)
        : GeoUtils.formatDistance(straightLineKm, isRoadDistance: false);

    final durationLabel =
        GeoUtils.formatDuration(snapshot.estimatedDurationMinutes) ??
        'Pending routing API';

    final center = (origin != null && dest != null)
        ? LatLng(
            (origin.latitude + dest.latitude) / 2,
            (origin.longitude + dest.longitude) / 2,
          )
        : origin != null
        ? LatLng(origin.latitude, origin.longitude)
        : dest != null
        ? LatLng(dest.latitude, dest.longitude)
        : const LatLng(18.5204, 73.8567);

    final roadPoints = snapshot.routeGeometry
        ?.map((p) => LatLng(p.latitude, p.longitude))
        .toList();

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.map_outlined, color: AppColors.yellowHover),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              StatusBadge(label: statusLabel, tone: StatusBadgeTone.info),
              StatusBadge(
                label: snapshot.fulfillmentMethod.label,
                tone: StatusBadgeTone.neutral,
              ),
              if (!snapshot.hasRoadRoute)
                const StatusBadge(
                  label: 'Straight-line preview · Not live tracking',
                  tone: StatusBadgeTone.warning,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Flexible(
            child: ClipRRect(
              borderRadius: AppSpacing.borderRadiusMd,
              child: SizedBox(
                height: 300,
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: (straightLineKm != null && straightLineKm > 40)
                        ? 8
                        : 11,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.shilphub.app',
                    ),
                    if (roadPoints != null && roadPoints.length >= 2)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: roadPoints,
                            strokeWidth: 4,
                            color: AppColors.primaryNavy,
                          ),
                        ],
                      )
                    else if (origin != null && dest != null)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: [
                              LatLng(origin.latitude, origin.longitude),
                              LatLng(dest.latitude, dest.longitude),
                            ],
                            strokeWidth: 2.5,
                            pattern: const StrokePattern.dotted(),
                            color: AppColors.navyMuted,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        if (origin != null)
                          Marker(
                            point: LatLng(origin.latitude, origin.longitude),
                            width: 38,
                            height: 38,
                            child: const Tooltip(
                              message: 'Origin',
                              child: Icon(
                                Icons.store_rounded,
                                size: 32,
                                color: AppColors.primaryNavy,
                              ),
                            ),
                          ),
                        if (dest != null)
                          Marker(
                            point: LatLng(dest.latitude, dest.longitude),
                            width: 38,
                            height: 38,
                            child: const Tooltip(
                              message: 'Destination',
                              child: Icon(
                                Icons.location_pin,
                                size: 36,
                                color: AppColors.yellowHover,
                              ),
                            ),
                          ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Container(
                        margin: const EdgeInsets.all(6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          '© OpenStreetMap contributors',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Origin: ${snapshot.originAddress}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 2),
          Text(
            'Destination: ${snapshot.destinationAddress}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: 6,
            children: [
              Text(
                'Distance: ${distanceLabel ?? 'Coordinates missing'}',
                style: theme.textTheme.labelLarge,
              ),
              Text(
                'Est. travel duration: $durationLabel',
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (dest != null)
                AppButton(
                  label: 'Open in Maps',
                  variant: AppButtonVariant.accent,
                  icon: Icons.open_in_new_rounded,
                  compact: true,
                  onPressed: () async {
                    final opened = await ref
                        .read(locationServiceProvider)
                        .openExternalMap(
                          destinationLat: dest.latitude,
                          destinationLng: dest.longitude,
                          label: snapshot.destinationAddress,
                        );
                    if (!opened && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Could not launch external map app.'),
                        ),
                      );
                    }
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
