import 'package:shilphub/core/constants/app_enums.dart';

/// Immutable latitude/longitude coordinate pair with validation helpers.
class GeoPoint {
  const GeoPoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;
}

/// Pickup vs. delivery fulfillment method for orders and equipment rentals.
enum FulfillmentMethod {
  delivery('delivery', 'Delivery'),
  pickup('pickup', 'Customer Pickup');

  const FulfillmentMethod(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static FulfillmentMethod fromDb(String value) {
    return FulfillmentMethod.values.firstWhere(
      (m) => m.dbValue == value,
      orElse: () => FulfillmentMethod.delivery,
    );
  }
}

/// Mirrors the planned `saved_addresses` table for delivery & construction sites.
///
/// Prepared for cross-platform Web & Android (no continuous GPS tracking).
class SavedAddressModel {
  const SavedAddressModel({
    required this.id,
    required this.userId,
    required this.label,
    required this.addressType,
    required this.formattedAddress,
    required this.city,
    required this.latitude,
    required this.longitude,
    this.isDefault = false,
  });

  final String id;
  final String userId;
  final String label;
  final AddressType addressType;
  final String formattedAddress;
  final String city;
  final double latitude;
  final double longitude;
  final bool isDefault;

  GeoPoint get point => GeoPoint(latitude: latitude, longitude: longitude);

  bool get hasValidCoordinates => point.isValid;
}

/// Computed route summary between an origin and destination.
///
/// [isRoadRoute] MUST be `true` only when returned by a real road-routing
/// provider (e.g. OpenRouteService via backend). Never mark Haversine
/// straight-line distances as road routes.
class RouteEstimate {
  const RouteEstimate({
    required this.originLabel,
    required this.destinationLabel,
    required this.distanceKm,
    this.durationMinutes,
    this.isRoadRoute = false,
    this.routeGeometry,
    this.calculatedAt,
    this.providerName,
  });

  final String originLabel;
  final String destinationLabel;
  final double distanceKm;
  final int? durationMinutes;
  final bool isRoadRoute;
  final List<GeoPoint>? routeGeometry;
  final DateTime? calculatedAt;
  final String? providerName;
}

/// Immutable origin/destination location snapshot attached to placed orders
/// and confirmed equipment rentals.
class LocationSnapshot {
  const LocationSnapshot({
    required this.originAddress,
    required this.destinationAddress,
    required this.fulfillmentMethod,
    this.originLatitude,
    this.originLongitude,
    this.destinationLatitude,
    this.destinationLongitude,
    this.roadDistanceKm,
    this.estimatedDurationMinutes,
    this.routeCalculatedAt,
    this.routeGeometry,
  });

  final String originAddress;
  final double? originLatitude;
  final double? originLongitude;
  final String destinationAddress;
  final double? destinationLatitude;
  final double? destinationLongitude;
  final double? roadDistanceKm;
  final int? estimatedDurationMinutes;
  final DateTime? routeCalculatedAt;
  final FulfillmentMethod fulfillmentMethod;
  final List<GeoPoint>? routeGeometry;

  GeoPoint? get originPoint {
    if (originLatitude == null || originLongitude == null) return null;
    final p = GeoPoint(latitude: originLatitude!, longitude: originLongitude!);
    return p.isValid ? p : null;
  }

  GeoPoint? get destinationPoint {
    if (destinationLatitude == null || destinationLongitude == null) {
      return null;
    }
    final p = GeoPoint(
      latitude: destinationLatitude!,
      longitude: destinationLongitude!,
    );
    return p.isValid ? p : null;
  }

  bool get hasRoadRoute =>
      roadDistanceKm != null && estimatedDurationMinutes != null;
}
