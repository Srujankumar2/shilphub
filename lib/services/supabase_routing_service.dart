import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/services/location_service.dart';

/// Invokes the server-side `calculate-route` Supabase Edge Function backed by
/// OpenRouteService. Keeps API keys strictly off Flutter Web & Android clients.
///
/// Returns `null` cleanly when the Edge Function or secret is not yet deployed
/// — never fabricates a road distance or travel duration.
class SupabaseRoutingService implements RoutingService {
  const SupabaseRoutingService(this._client);

  final SupabaseClient _client;

  @override
  bool get isLive => true;

  @override
  Future<RouteEstimate?> calculateRoadRoute({
    required GeoPoint origin,
    required GeoPoint destination,
    required String originLabel,
    required String destinationLabel,
  }) async {
    if (!origin.isValid || !destination.isValid) return null;

    try {
      final response = await _client.functions.invoke(
        'calculate-route',
        body: {
          'origin_lat': origin.latitude,
          'origin_lng': origin.longitude,
          'dest_lat': destination.latitude,
          'dest_lng': destination.longitude,
        },
      );

      final data = response.data;
      if (data is! Map<String, dynamic>) return null;
      final dist = (data['road_distance_km'] as num?)?.toDouble();
      final mins = (data['estimated_duration_minutes'] as num?)?.toInt();
      if (dist == null) return null;

      final rawGeom = data['route_geometry'] as List<dynamic>? ?? const [];
      final geometry = rawGeom
          .whereType<Map<String, dynamic>>()
          .map(
            (p) => GeoPoint(
              latitude: (p['lat'] as num).toDouble(),
              longitude: (p['lng'] as num).toDouble(),
            ),
          )
          .where((p) => p.isValid)
          .toList(growable: false);

      return RouteEstimate(
        originLabel: originLabel,
        destinationLabel: destinationLabel,
        distanceKm: dist,
        durationMinutes: mins,
        isRoadRoute: true,
        routeGeometry: geometry.isNotEmpty ? geometry : null,
        calculatedAt: data['calculated_at'] != null
            ? DateTime.tryParse(data['calculated_at'] as String)
            : DateTime.now(),
        providerName: (data['provider'] as String?) ?? 'OpenRouteService',
      );
    } catch (_) {
      // Never fabricate road distance if Edge Function or API key is absent.
      return null;
    }
  }
}
