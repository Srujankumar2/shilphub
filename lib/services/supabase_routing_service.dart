import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/services/location_service.dart';

/// Typed result for road routing attempts so the UI clearly distinguishes
/// real road routes from unroutable locations (ORS code 2010), rate limits,
/// suspended accounts, or temporary errors.
class RouteLookupResult {
  const RouteLookupResult.success(this.estimate)
    : errorMessage = null,
      errorCode = null;

  const RouteLookupResult.failure({
    required String this.errorMessage,
    this.errorCode,
  }) : estimate = null;

  final RouteEstimate? estimate;
  final String? errorMessage;
  final String? errorCode;

  bool get isSuccess => estimate != null;
  bool get isUnroutable => errorCode == 'unroutable_location';
}

/// Invokes the server-side `calculate-route` Supabase Edge Function backed by
/// HeiGIT OpenRouteService. Keeps API keys strictly off Flutter clients.
///
/// Never fabricates a road distance or travel duration on failure.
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
    final res = await calculateRoadRouteResult(
      origin: origin,
      destination: destination,
      originLabel: originLabel,
      destinationLabel: destinationLabel,
    );
    return res.estimate;
  }

  Future<RouteLookupResult> calculateRoadRouteResult({
    required GeoPoint origin,
    required GeoPoint destination,
    required String originLabel,
    required String destinationLabel,
  }) async {
    if (!origin.isValid || !destination.isValid) {
      return const RouteLookupResult.failure(
        errorMessage: 'Valid origin and destination coordinates are required.',
        errorCode: 'invalid_coordinates',
      );
    }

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
      if (data is Map<String, dynamic> && data['error'] is String) {
        return RouteLookupResult.failure(
          errorMessage: data['error'] as String,
          errorCode: data['code'] as String?,
        );
      }
      if (data is! Map<String, dynamic>) {
        return const RouteLookupResult.failure(
          errorMessage: 'Road route unavailable. Please retry.',
        );
      }

      final dist = (data['road_distance_km'] as num?)?.toDouble();
      final mins = (data['estimated_duration_minutes'] as num?)?.toInt();
      if (dist == null) {
        return const RouteLookupResult.failure(
          errorMessage: 'Road route unavailable. Please select a nearby accessible location.',
          errorCode: 'unroutable_location',
        );
      }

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

      return RouteLookupResult.success(
        RouteEstimate(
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
        ),
      );
    } on FunctionException catch (e) {
      final details = e.details;
      if (details is Map<String, dynamic>) {
        final code = details['code'] as String?;
        final msg = details['error'] as String?;
        if (code == 'unroutable_location') {
          return RouteLookupResult.failure(
            errorMessage: msg ?? 'Road route unavailable. Please select a nearby accessible location.',
            errorCode: code,
          );
        }
        if (msg != null && msg.isNotEmpty) {
          return RouteLookupResult.failure(errorMessage: msg, errorCode: code);
        }
      }
      if (e.status == 422) {
        return const RouteLookupResult.failure(
          errorMessage: 'Road route unavailable. Please select a nearby accessible location.',
          errorCode: 'unroutable_location',
        );
      }
      if (e.status == 429) {
        return const RouteLookupResult.failure(
          errorMessage:
              'Too many routing requests. Please wait a minute and retry.',
          errorCode: 'rate_limited',
        );
      }
      if (e.status == 401) {
        return const RouteLookupResult.failure(
          errorMessage: 'Sign in with an active account to calculate routes.',
          errorCode: 'unauthorized',
        );
      }
      if (e.status == 403) {
        return const RouteLookupResult.failure(
          errorMessage: 'Active account required to calculate routes.',
          errorCode: 'account_inactive',
        );
      }
      return const RouteLookupResult.failure(
        errorMessage: 'Unable to calculate road route right now. Please retry.',
      );
    } catch (_) {
      return const RouteLookupResult.failure(
        errorMessage: 'Unable to calculate road route right now. Please retry.',
      );
    }
  }
}
