import 'package:flutter_test/flutter_test.dart';

import 'package:shilphub/core/utils/geo_utils.dart';
import 'package:shilphub/models/saved_address_model.dart';

void main() {
  group('GeoUtils', () {
    test(
      'Haversine computes Pune to Mumbai straight-line distance accurately',
      () {
        final km = GeoUtils.haversineDistanceKm(
          lat1: 18.5204,
          lng1: 73.8567,
          lat2: 19.0760,
          lng2: 72.8777,
        );
        expect(km, isNotNull);
        expect(km!, greaterThan(110));
        expect(km, lessThan(130));
      },
    );

    test('Returns null when coordinates are missing or invalid', () {
      expect(
        GeoUtils.haversineDistanceKm(
          lat1: null,
          lng1: 73.85,
          lat2: 19.07,
          lng2: 72.87,
        ),
        isNull,
      );
      expect(
        GeoUtils.haversineDistanceKm(
          lat1: 99,
          lng1: 73.85,
          lat2: 19.07,
          lng2: 72.87,
        ),
        isNull,
      );
    });

    test('Clearly distinguishes straight-line vs road distance labels', () {
      expect(
        GeoUtils.formatDistance(12.4, isRoadDistance: false),
        '12 km (straight-line)',
      );
      expect(
        GeoUtils.formatDistance(4.2, isRoadDistance: true),
        '4.2 km (road)',
      );
      expect(GeoUtils.formatDistance(null, isRoadDistance: false), isNull);
    });

    test('Formats durations cleanly', () {
      expect(GeoUtils.formatDuration(45), '45 min');
      expect(GeoUtils.formatDuration(60), '1 hr');
      expect(GeoUtils.formatDuration(85), '1 hr 25 min');
      expect(GeoUtils.formatDuration(null), isNull);
    });
  });

  group('LocationSnapshot & GeoPoint', () {
    test('Validates coordinate bounds properly', () {
      expect(const GeoPoint(latitude: 18.5, longitude: 73.8).isValid, isTrue);
      expect(const GeoPoint(latitude: -95, longitude: 73.8).isValid, isFalse);
      expect(const GeoPoint(latitude: 18.5, longitude: 190).isValid, isFalse);
    });

    test('Snapshot does not report a road route unless road data exists', () {
      const snap = LocationSnapshot(
        originAddress: 'Origin',
        originLatitude: 18.53,
        originLongitude: 73.84,
        destinationAddress: 'Destination',
        destinationLatitude: 18.56,
        destinationLongitude: 73.79,
        fulfillmentMethod: FulfillmentMethod.delivery,
      );
      expect(snap.hasRoadRoute, isFalse);
      expect(snap.originPoint, isNotNull);
      expect(snap.destinationPoint, isNotNull);
    });
  });
}
