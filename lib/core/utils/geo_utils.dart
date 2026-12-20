import 'dart:math' as math;

import 'package:shilphub/models/saved_address_model.dart';

/// Standard nearby search radius filters (km). `null` represents any distance.
const List<double?> kNearbyRadiusOptionsKm = [5, 10, 25, 50, 100, null];

/// Shared geospatial utilities (Haversine formula & honest distance labels).
///
/// Straight-line Haversine distances are ALWAYS labeled distinctly from actual
/// road distances computed by a backend routing engine.
abstract final class GeoUtils {
  static const double _earthRadiusKm = 6371.0;

  static bool hasValidCoordinates(double? lat, double? lng) {
    if (lat == null || lng == null) return false;
    return GeoPoint(latitude: lat, longitude: lng).isValid;
  }

  /// Calculates straight-line great-circle distance in kilometres using
  /// the Haversine formula. Returns `null` if either coordinate is invalid.
  static double? haversineDistanceKm({
    required double? lat1,
    required double? lng1,
    required double? lat2,
    required double? lng2,
  }) {
    if (!hasValidCoordinates(lat1, lng1) || !hasValidCoordinates(lat2, lng2)) {
      return null;
    }

    final dLat = _toRadians(lat2! - lat1!);
    final dLng = _toRadians(lng2! - lng1!);
    final rLat1 = _toRadians(lat1);
    final rLat2 = _toRadians(lat2);

    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rLat1) *
            math.cos(rLat2) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return _earthRadiusKm * c;
  }

  static double _toRadians(double degrees) => degrees * math.pi / 180.0;

  /// Formats distance clearly distinguishing straight-line vs. road distance.
  /// Returns `null` when [km] is unavailable so no distance is ever invented.
  static String? formatDistance(double? km, {required bool isRoadDistance}) {
    if (km == null || !km.isFinite || km < 0) return null;
    final formatted = km < 1
        ? '${(km * 1000).round()} m'
        : '${km.toStringAsFixed(km < 10 ? 1 : 0)} km';
    return isRoadDistance ? '$formatted (road)' : '$formatted (straight-line)';
  }

  static String? formatDuration(int? minutes) {
    if (minutes == null || minutes < 0) return null;
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final rem = minutes % 60;
    return rem == 0 ? '$hours hr' : '$hours hr $rem min';
  }

  static String radiusLabel(double? km) {
    if (km == null) return 'Any distance';
    return 'Within ${km.toInt()} km';
  }
}
