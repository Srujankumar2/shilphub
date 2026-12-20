import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/models/saved_address_model.dart';

/// Categorized failure reasons for one-shot location lookups.
enum LocationFailureType {
  permissionDenied,
  permissionDeniedForever,
  serviceDisabled,
  unavailable,
  networkError,
  invalidCoordinates,
}

class LocationResult {
  const LocationResult.success(this.address)
    : failureType = null,
      errorMessage = null;

  const LocationResult.failure({
    required LocationFailureType this.failureType,
    required String this.errorMessage,
  }) : address = null;

  final SavedAddressModel? address;
  final LocationFailureType? failureType;
  final String? errorMessage;

  bool get isSuccess => address != null;
}

/// Forward & reverse geocoding contract (future backend integration).
abstract interface class GeocodingService {
  bool get isLive;

  Future<List<SavedAddressModel>> searchAddresses(String query);

  Future<SavedAddressModel?> reverseGeocode(GeoPoint point);
}

/// Road distance & geometry routing contract (e.g. OpenRouteService via
/// Supabase Edge Function so private API keys never ship in client builds).
abstract interface class RoutingService {
  bool get isLive;

  Future<RouteEstimate?> calculateRoadRoute({
    required GeoPoint origin,
    required GeoPoint destination,
    required String originLabel,
    required String destinationLabel,
  });
}

/// Shared cross-platform location & navigation contract for Web & Android.
///
/// Enforces privacy: one-shot GPS lookup only (NO continuous GPS tracking).
abstract interface class LocationService {
  bool get isLive;

  Future<SavedAddressModel?> getCurrentLocation();

  Future<LocationResult> getCurrentLocationResult();

  Future<RouteEstimate?> estimateRoadRoute({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    required String originLabel,
    required String destinationLabel,
  });

  Future<bool> openExternalMap({
    required double destinationLat,
    required double destinationLng,
    String? label,
  });
}

/// Cross-platform `geolocator` + `url_launcher` implementation.
///
/// Performs ONLY one-shot current location lookups on explicit user action.
/// Road routing remains unconnected until a backend routing API is enabled.
class DeviceLocationService implements LocationService {
  const DeviceLocationService({this.routingService});

  final RoutingService? routingService;

  @override
  bool get isLive => true;

  @override
  Future<SavedAddressModel?> getCurrentLocation() async {
    final result = await getCurrentLocationResult();
    return result.address;
  }

  @override
  Future<LocationResult> getCurrentLocationResult() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationResult.failure(
          failureType: LocationFailureType.serviceDisabled,
          errorMessage: 'Location services are disabled. You can enter an address manually.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const LocationResult.failure(
            failureType: LocationFailureType.permissionDenied,
            errorMessage: 'Location permission was denied. Manual address entry is available.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationResult.failure(
          failureType: LocationFailureType.permissionDeniedForever,
          errorMessage: 'Location permission is permanently blocked in browser or device settings. Enter your address manually.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );

      final point = GeoPoint(
        latitude: position.latitude,
        longitude: position.longitude,
      );
      if (!point.isValid) {
        return const LocationResult.failure(
          failureType: LocationFailureType.invalidCoordinates,
          errorMessage: 'Received invalid GPS coordinates.',
        );
      }

      return LocationResult.success(
        SavedAddressModel(
          id: 'current-gps',
          userId: 'current-user',
          label: 'Current Location',
          addressType: AddressType.constructionSite,
          formattedAddress:
              'GPS ${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}',
          city: 'Detected coordinates',
          latitude: point.latitude,
          longitude: point.longitude,
        ),
      );
    } on TimeoutException {
      return const LocationResult.failure(
        failureType: LocationFailureType.unavailable,
        errorMessage: 'Timed out waiting for GPS location. Please enter your address manually.',
      );
    } on LocationServiceDisabledException {
      return const LocationResult.failure(
        failureType: LocationFailureType.serviceDisabled,
        errorMessage: 'Location services are disabled.',
      );
    } catch (error) {
      return LocationResult.failure(
        failureType: LocationFailureType.unavailable,
        errorMessage:
            'Location unavailable in this browser or device ($error). Enter your address manually.',
      );
    }
  }

  @override
  Future<RouteEstimate?> estimateRoadRoute({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    required String originLabel,
    required String destinationLabel,
  }) async {
    final service = routingService;
    if (service == null || !service.isLive) return null;
    return service.calculateRoadRoute(
      origin: GeoPoint(latitude: originLat, longitude: originLng),
      destination: GeoPoint(latitude: destLat, longitude: destLng),
      originLabel: originLabel,
      destinationLabel: destinationLabel,
    );
  }

  @override
  Future<bool> openExternalMap({
    required double destinationLat,
    required double destinationLng,
    String? label,
  }) async {
    final point = GeoPoint(latitude: destinationLat, longitude: destinationLng);
    if (!point.isValid) return false;

    final uri = Uri.https('www.openstreetmap.org', '/directions', {
      'route': ';${point.latitude},${point.longitude}',
    });

    if (await canLaunchUrl(uri)) {
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return false;
  }
}

/// Safe unconnected implementation kept for testing / offline environments.
class UnconfiguredLocationService implements LocationService {
  const UnconfiguredLocationService();

  @override
  bool get isLive => false;

  @override
  Future<SavedAddressModel?> getCurrentLocation() async => null;

  @override
  Future<LocationResult> getCurrentLocationResult() async {
    return const LocationResult.failure(
      failureType: LocationFailureType.unavailable,
      errorMessage: 'Location service is not configured.',
    );
  }

  @override
  Future<RouteEstimate?> estimateRoadRoute({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    required String originLabel,
    required String destinationLabel,
  }) async => null;

  @override
  Future<bool> openExternalMap({
    required double destinationLat,
    required double destinationLng,
    String? label,
  }) async => false;
}

class UnconfiguredGeocodingService implements GeocodingService {
  const UnconfiguredGeocodingService();

  @override
  bool get isLive => false;

  @override
  Future<List<SavedAddressModel>> searchAddresses(String query) async =>
      const [];

  @override
  Future<SavedAddressModel?> reverseGeocode(GeoPoint point) async => null;
}

class UnconfiguredRoutingService implements RoutingService {
  const UnconfiguredRoutingService();

  @override
  bool get isLive => false;

  @override
  Future<RouteEstimate?> calculateRoadRoute({
    required GeoPoint origin,
    required GeoPoint destination,
    required String originLabel,
    required String destinationLabel,
  }) async => null;
}
