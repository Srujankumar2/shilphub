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
import 'package:shilphub/services/supabase_routing_service.dart';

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
        constraints: const BoxConstraints(maxWidth: 740, maxHeight: 760),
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
/// Automatically invokes the secure `calculate-route` Edge Function when both
/// coordinates are valid and no road route is cached yet. Never fabricates
/// coordinates, road distances, or travel durations.
class RouteMapView extends ConsumerStatefulWidget {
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
  ConsumerState<RouteMapView> createState() => _RouteMapViewState();
}

class _RouteMapViewState extends ConsumerState<RouteMapView> {
  final _mapController = MapController();
  RouteEstimate? _liveRoute;
  bool _loadingRoute = false;
  String? _routeError;
  bool _isUnroutable = false;
  bool _didFit = false;

  LocationSnapshot get _snap => widget.snapshot;

  GeoPoint? get _routeFrom =>
      _snap.fulfillmentMethod == FulfillmentMethod.pickup
      ? _snap.destinationPoint
      : _snap.originPoint;

  GeoPoint? get _routeTo => _snap.fulfillmentMethod == FulfillmentMethod.pickup
      ? _snap.originPoint
      : _snap.destinationPoint;

  String get _fromLabel => _snap.fulfillmentMethod == FulfillmentMethod.pickup
      ? _snap.destinationAddress
      : _snap.originAddress;

  String get _toLabel => _snap.fulfillmentMethod == FulfillmentMethod.pickup
      ? _snap.originAddress
      : _snap.destinationAddress;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_snap.hasRoadRoute && _routeFrom != null && _routeTo != null) {
        _fetchLiveRoadRoute();
      } else {
        _fitBoundsIfPossible();
      }
    });
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _fetchLiveRoadRoute() async {
    final from = _routeFrom;
    final to = _routeTo;
    if (from == null || to == null) return;

    final routing = ref.read(routingServiceProvider);
    if (!routing.isLive) return;

    setState(() {
      _loadingRoute = true;
      _routeError = null;
      _isUnroutable = false;
    });

    RouteLookupResult outcome;
    if (routing is SupabaseRoutingService) {
      outcome = await routing.calculateRoadRouteResult(
        origin: from,
        destination: to,
        originLabel: _fromLabel,
        destinationLabel: _toLabel,
      );
    } else {
      final est = await routing.calculateRoadRoute(
        origin: from,
        destination: to,
        originLabel: _fromLabel,
        destinationLabel: _toLabel,
      );
      outcome = est != null
          ? RouteLookupResult.success(est)
          : const RouteLookupResult.failure(
              errorMessage: 'Road route unavailable right now.',
            );
    }

    if (!mounted) return;
    setState(() {
      _loadingRoute = false;
      if (outcome.isSuccess) {
        _liveRoute = outcome.estimate;
        _didFit = false;
      } else {
        _routeError = outcome.errorMessage;
        _isUnroutable = outcome.isUnroutable;
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fitBoundsIfPossible();
    });
  }

  List<LatLng> _currentBoundsPoints() {
    final geom = _liveRoute?.routeGeometry ?? _snap.routeGeometry;
    if (geom != null && geom.length >= 2) {
      return geom.map((p) => LatLng(p.latitude, p.longitude)).toList();
    }
    return [
      if (_snap.originPoint != null)
        LatLng(_snap.originPoint!.latitude, _snap.originPoint!.longitude),
      if (_snap.destinationPoint != null)
        LatLng(
          _snap.destinationPoint!.latitude,
          _snap.destinationPoint!.longitude,
        ),
    ];
  }

  void _fitBoundsIfPossible() {
    final pts = _currentBoundsPoints();
    if (pts.length < 2 || _didFit) return;
    _didFit = true;
    try {
      final bounds = LatLngBounds.fromPoints(pts);
      _mapController.fitCamera(
        CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(42)),
      );
    } catch (_) {
      // Ignore if map widget isn't laid out yet.
    }
  }

  void _zoomBy(double delta) {
    try {
      final cam = _mapController.camera;
      _mapController.move(cam.center, (cam.zoom + delta).clamp(3.0, 18.0));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final origin = _snap.originPoint;
    final dest = _snap.destinationPoint;
    final hasBothCoords = origin != null && dest != null;

    final straightLineKm = GeoUtils.haversineDistanceKm(
      lat1: origin?.latitude,
      lng1: origin?.longitude,
      lat2: dest?.latitude,
      lng2: dest?.longitude,
    );

    final roadKm = _liveRoute?.distanceKm ?? _snap.roadDistanceKm;
    final roadMins =
        _liveRoute?.durationMinutes ?? _snap.estimatedDurationMinutes;
    final hasRoadRoute = roadKm != null && roadMins != null;

    final distanceLabel = !hasBothCoords
        ? 'Coordinates missing'
        : hasRoadRoute
        ? GeoUtils.formatDistance(roadKm, isRoadDistance: true)
        : GeoUtils.formatDistance(straightLineKm, isRoadDistance: false);

    final durationLabel = !hasBothCoords
        ? 'Destination coordinates missing'
        : _loadingRoute
        ? 'Calculating road route...'
        : hasRoadRoute
        ? '${GeoUtils.formatDuration(roadMins)} (est. driving time, not guaranteed delivery)'
        : _routeError != null
        ? 'Unavailable'
        : 'Road route unavailable';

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

    final roadPoints = (_liveRoute?.routeGeometry ?? _snap.routeGeometry)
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
              Expanded(
                child: Text(widget.title, style: theme.textTheme.titleLarge),
              ),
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
              StatusBadge(
                label: widget.statusLabel,
                tone: StatusBadgeTone.info,
              ),
              StatusBadge(
                label: _snap.fulfillmentMethod.label,
                tone: StatusBadgeTone.neutral,
              ),
              if (hasRoadRoute)
                const StatusBadge(
                  label: 'OpenRouteService Road Route · Not live tracking',
                  tone: StatusBadgeTone.success,
                )
              else if (_loadingRoute)
                const StatusBadge(
                  label: 'Fetching road route...',
                  tone: StatusBadgeTone.info,
                )
              else if (hasBothCoords)
                const StatusBadge(
                  label: 'Straight-line preview · Not live tracking',
                  tone: StatusBadgeTone.warning,
                )
              else
                const StatusBadge(
                  label: 'Coordinates missing · Cannot route',
                  tone: StatusBadgeTone.error,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Flexible(
            child: ClipRRect(
              borderRadius: AppSpacing.borderRadiusMd,
              child: SizedBox(
                height: 310,
                child: Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: center,
                        initialZoom:
                            (straightLineKm != null && straightLineKm > 40)
                            ? 7.5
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
                                strokeWidth: 4.5,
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
                                point: LatLng(
                                  origin.latitude,
                                  origin.longitude,
                                ),
                                width: 38,
                                height: 38,
                                child: Tooltip(
                                  message:
                                      _snap.fulfillmentMethod ==
                                          FulfillmentMethod.pickup
                                      ? 'Pickup location'
                                      : 'Origin (warehouse / yard)',
                                  child: const Icon(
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
                                child: Tooltip(
                                  message:
                                      _snap.fulfillmentMethod ==
                                          FulfillmentMethod.pickup
                                      ? 'Customer starting location'
                                      : 'Delivery destination',
                                  child: const Icon(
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
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Column(
                        children: [
                          _MapControlBtn(
                            icon: Icons.add,
                            tooltip: 'Zoom in',
                            onTap: () => _zoomBy(1),
                          ),
                          const SizedBox(height: 4),
                          _MapControlBtn(
                            icon: Icons.remove,
                            tooltip: 'Zoom out',
                            onTap: () => _zoomBy(-1),
                          ),
                          if (hasBothCoords) ...[
                            const SizedBox(height: 4),
                            _MapControlBtn(
                              icon: Icons.fit_screen_rounded,
                              tooltip: 'Fit route',
                              onTap: () {
                                _didFit = false;
                                _fitBoundsIfPossible();
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (_loadingRoute)
                      const Positioned(
                        left: 10,
                        top: 10,
                        child: Card(
                          child: Padding(
                            padding: EdgeInsets.all(8),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (_routeError != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _routeError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: _isUnroutable ? AppColors.warning : Colors.red.shade700,
              ),
            ),
          ],
          if (!hasBothCoords) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Both origin and destination coordinates are required to draw a road route. '
              'Select a pinned or saved address when placing new orders or rentals.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: Colors.red.shade700,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${_snap.fulfillmentMethod == FulfillmentMethod.pickup ? 'Start (Customer)' : 'Origin'}: $_fromLabel',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 2),
          Text(
            '${_snap.fulfillmentMethod == FulfillmentMethod.pickup ? 'Pickup Location' : 'Destination'}: $_toLabel',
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
                'Duration: $durationLabel',
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              if (hasBothCoords && !_loadingRoute)
                AppButton(
                  label: hasRoadRoute ? 'Recalculate Route' : 'Retry Route',
                  variant: AppButtonVariant.outline,
                  icon: Icons.refresh_rounded,
                  compact: true,
                  onPressed: _fetchLiveRoadRoute,
                ),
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
                          label: _snap.destinationAddress,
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

class _MapControlBtn extends StatelessWidget {
  const _MapControlBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      elevation: 1,
      borderRadius: BorderRadius.circular(6),
      child: IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, size: 18, color: AppColors.primaryNavy),
        onPressed: onTap,
      ),
    );
  }
}
