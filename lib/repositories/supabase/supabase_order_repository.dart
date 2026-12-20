import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/models/transaction_models.dart';
import 'package:shilphub/repositories/interfaces/marketplace_repositories.dart';
import 'package:shilphub/repositories/supabase/supabase_marketplace_helpers.dart';

/// Orders repository backed by atomic RPCs (`place_material_order`,
/// `update_order_status`) enforcing server pricing, row-locked stock deduction,
/// idempotency keys, and one-time stock restoration on cancellation.
class SupabaseOrderRepository implements OrderRepository {
  SupabaseOrderRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<OrderModel>> getOrders() async {
    try {
      final rows = await _client
          .from('orders')
          .select(
            'id, buyer_id, supplier_id, total_amount, status, fulfillment_method, '
            'delivery_location, origin_address, origin_latitude, origin_longitude, '
            'destination_address, destination_latitude, destination_longitude, '
            'road_distance_km, estimated_duration_minutes, route_calculated_at, '
            'delivery_charge, created_at',
          )
          .order('created_at', ascending: false);

      final orderRows = (rows as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
      if (orderRows.isEmpty) return const [];

      final orderIds = orderRows.map((o) => o['id'] as String).toList();
      final itemsRaw = await _client
          .from('order_items')
          .select('id, order_id, material_id, quantity, unit, unit_price')
          .inFilter('order_id', orderIds);
      final itemRows = (itemsRaw as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);

      final matIds = itemRows
          .map((i) => i['material_id'] as String)
          .toSet()
          .toList();
      final matNames = <String, String>{};
      if (matIds.isNotEmpty) {
        final mats = await _client
            .from('materials')
            .select('id, name')
            .inFilter('id', matIds);
        for (final m
            in (mats as List<dynamic>).whereType<Map<String, dynamic>>()) {
          matNames[m['id'] as String] = (m['name'] as String?) ?? 'Material';
        }
      }

      final profiles = await fetchPublicProfileMap(_client);

      return orderRows.map((o) {
        final oid = o['id'] as String;
        final items = itemRows
            .where((i) => i['order_id'] == oid)
            .map(
              (i) => OrderItemModel(
                id: i['id'] as String,
                orderId: oid,
                materialId: i['material_id'] as String,
                materialName: matNames[i['material_id']] ?? 'Material',
                quantity: (i['quantity'] as num).toInt(),
                unit: (i['unit'] as String?) ?? 'unit',
                unitPrice: (i['unit_price'] as num).toDouble(),
              ),
            )
            .toList(growable: false);

        final supProf = profiles[o['supplier_id']];
        final company = supProf?['company_name'] as String?;
        final supName = (company != null && company.trim().isNotEmpty)
            ? company.trim()
            : ((supProf?['full_name'] as String?) ?? 'Supplier');

        final fulfillment = FulfillmentMethod.fromDb(
          (o['fulfillment_method'] as String?) ?? 'delivery',
        );

        return OrderModel(
          id: oid,
          buyerId: o['buyer_id'] as String,
          supplierId: o['supplier_id'] as String,
          supplierName: supName,
          items: items,
          totalAmount: (o['total_amount'] as num).toDouble(),
          status: OrderStatus.fromDb((o['status'] as String?) ?? 'pending'),
          deliveryLocation: (o['delivery_location'] as String?) ?? '',
          createdAt: DateTime.parse(o['created_at'] as String),
          fulfillmentMethod: fulfillment,
          deliveryCharge: (o['delivery_charge'] as num?)?.toDouble(),
          locationSnapshot: LocationSnapshot(
            originAddress: (o['origin_address'] as String?) ?? '',
            originLatitude: (o['origin_latitude'] as num?)?.toDouble(),
            originLongitude: (o['origin_longitude'] as num?)?.toDouble(),
            destinationAddress: (o['destination_address'] as String?) ?? '',
            destinationLatitude: (o['destination_latitude'] as num?)
                ?.toDouble(),
            destinationLongitude: (o['destination_longitude'] as num?)
                ?.toDouble(),
            roadDistanceKm: (o['road_distance_km'] as num?)?.toDouble(),
            estimatedDurationMinutes: (o['estimated_duration_minutes'] as num?)
                ?.toInt(),
            routeCalculatedAt: o['route_calculated_at'] != null
                ? DateTime.tryParse(o['route_calculated_at'] as String)
                : null,
            fulfillmentMethod: fulfillment,
          ),
        );
      }).toList();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load orders: $error');
    }
  }

  /// Calls atomic `public.place_material_order(...)` RPC with idempotency key.
  Future<String> placeOrder({
    required String materialId,
    required double quantity,
    required FulfillmentMethod fulfillmentMethod,
    required String destinationAddress,
    double? destinationLat,
    double? destinationLng,
    String? idempotencyKey,
  }) async {
    try {
      final res = await _client.rpc<dynamic>(
        'place_material_order',
        params: {
          'p_material_id': materialId,
          'p_quantity': quantity,
          'p_fulfillment_method': fulfillmentMethod.dbValue,
          'p_destination_address': destinationAddress.trim(),
          'p_destination_lat': destinationLat,
          'p_destination_lng': destinationLng,
          'p_idempotency_key':
              idempotencyKey ??
              'app-ord-${DateTime.now().microsecondsSinceEpoch}',
        },
      );
      return res.toString();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to place order: $error');
    }
  }

  /// Calls `public.update_order_status(...)` enforcing forward state transitions
  /// and automatic one-time stock restoration on cancellation.
  Future<void> updateOrderStatus({
    required String orderId,
    required OrderStatus newStatus,
  }) async {
    try {
      await _client.rpc<dynamic>(
        'update_order_status',
        params: {'p_order_id': orderId, 'p_new_status': newStatus.dbValue},
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }
}
