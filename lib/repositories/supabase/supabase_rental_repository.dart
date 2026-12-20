import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/models/transaction_models.dart';
import 'package:shilphub/repositories/interfaces/marketplace_repositories.dart';
import 'package:shilphub/repositories/supabase/supabase_marketplace_helpers.dart';

/// Rentals repository backed by atomic RPCs (`request_equipment_rental`,
/// `update_rental_status`) enforcing server-side CEIL pricing, idempotency,
/// and GiST overlap conflict rejection.
class SupabaseRentalRepository implements RentalRepository {
  SupabaseRentalRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<RentalModel>> getRentals() async {
    try {
      final rows = await _client
          .from('rentals')
          .select(
            'id, equipment_id, renter_id, owner_id, start_date, end_date, '
            'price_unit, duration_units, estimated_amount, status, '
            'fulfillment_method, location, origin_address, origin_latitude, '
            'origin_longitude, destination_address, destination_latitude, '
            'destination_longitude, road_distance_km, estimated_duration_minutes, '
            'route_calculated_at, transportation_charge, created_at',
          )
          .order('created_at', ascending: false);

      final rentalRows = (rows as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
      if (rentalRows.isEmpty) return const [];

      final eqpIds = rentalRows
          .map((r) => r['equipment_id'] as String)
          .toSet()
          .toList();
      final eqpNames = <String, String>{};
      if (eqpIds.isNotEmpty) {
        final eqps = await _client
            .from('equipment')
            .select('id, name')
            .inFilter('id', eqpIds);
        for (final e
            in (eqps as List<dynamic>).whereType<Map<String, dynamic>>()) {
          eqpNames[e['id'] as String] = (e['name'] as String?) ?? 'Equipment';
        }
      }

      final profiles = await fetchPublicProfileMap(_client);

      return rentalRows.map((r) {
        final ownerProf = profiles[r['owner_id']];
        final company = ownerProf?['company_name'] as String?;
        final ownerName = (company != null && company.trim().isNotEmpty)
            ? company.trim()
            : ((ownerProf?['full_name'] as String?) ?? 'Equipment Owner');

        final fulfillment = FulfillmentMethod.fromDb(
          (r['fulfillment_method'] as String?) ?? 'pickup',
        );

        return RentalModel(
          id: r['id'] as String,
          equipmentId: r['equipment_id'] as String,
          equipmentName: eqpNames[r['equipment_id']] ?? 'Equipment',
          renterId: r['renter_id'] as String,
          ownerId: r['owner_id'] as String,
          ownerName: ownerName,
          startDate: DateTime.parse(r['start_date'] as String),
          endDate: DateTime.parse(r['end_date'] as String),
          priceUnit: PriceUnit.fromDb((r['price_unit'] as String?) ?? 'daily'),
          durationUnits: (r['duration_units'] as num).toInt(),
          estimatedAmount: (r['estimated_amount'] as num).toDouble(),
          status: RentalStatus.fromDb((r['status'] as String?) ?? 'requested'),
          location: (r['location'] as String?) ?? '',
          fulfillmentMethod: fulfillment,
          transportationCharge: (r['transportation_charge'] as num?)
              ?.toDouble(),
          locationSnapshot: LocationSnapshot(
            originAddress: (r['origin_address'] as String?) ?? '',
            originLatitude: (r['origin_latitude'] as num?)?.toDouble(),
            originLongitude: (r['origin_longitude'] as num?)?.toDouble(),
            destinationAddress: (r['destination_address'] as String?) ?? '',
            destinationLatitude: (r['destination_latitude'] as num?)
                ?.toDouble(),
            destinationLongitude: (r['destination_longitude'] as num?)
                ?.toDouble(),
            roadDistanceKm: (r['road_distance_km'] as num?)?.toDouble(),
            estimatedDurationMinutes: (r['estimated_duration_minutes'] as num?)
                ?.toInt(),
            routeCalculatedAt: r['route_calculated_at'] != null
                ? DateTime.tryParse(r['route_calculated_at'] as String)
                : null,
            fulfillmentMethod: fulfillment,
          ),
        );
      }).toList();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load rentals: $error');
    }
  }

  Future<String> requestRental({
    required String equipmentId,
    required DateTime startDate,
    required DateTime endDate,
    required FulfillmentMethod fulfillmentMethod,
    required String destinationAddress,
    double? destinationLat,
    double? destinationLng,
    String? idempotencyKey,
  }) async {
    try {
      final res = await _client.rpc<dynamic>(
        'request_equipment_rental',
        params: {
          'p_equipment_id': equipmentId,
          'p_start_date': startDate.toUtc().toIso8601String(),
          'p_end_date': endDate.toUtc().toIso8601String(),
          'p_fulfillment_method': fulfillmentMethod.dbValue,
          'p_destination_address': destinationAddress.trim(),
          'p_destination_lat': destinationLat,
          'p_destination_lng': destinationLng,
          'p_idempotency_key':
              idempotencyKey ??
              'app-rent-${DateTime.now().microsecondsSinceEpoch}',
        },
      );
      return res.toString();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to request rental: $error');
    }
  }

  Future<void> updateRentalStatus({
    required String rentalId,
    required RentalStatus newStatus,
  }) async {
    try {
      await _client.rpc<dynamic>(
        'update_rental_status',
        params: {'p_rental_id': rentalId, 'p_new_status': newStatus.dbValue},
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }
}
