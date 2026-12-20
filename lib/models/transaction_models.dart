import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/models/saved_address_model.dart';

/// Mirrors the `orders` and `order_items` tables.
class OrderItemModel {
  const OrderItemModel({
    required this.id,
    required this.orderId,
    required this.materialId,
    required this.materialName,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
  });

  final String id;
  final String orderId;
  final String materialId;
  final String materialName;
  final int quantity;
  final String unit;
  final double unitPrice;

  double get lineTotal => quantity * unitPrice;

  Map<String, dynamic> toJson() => {
    'id': id,
    'order_id': orderId,
    'material_id': materialId,
    'quantity': quantity,
    'unit_price': unitPrice,
  };
}

class OrderModel {
  const OrderModel({
    required this.id,
    required this.buyerId,
    required this.supplierId,
    required this.supplierName,
    required this.items,
    required this.totalAmount,
    required this.status,
    required this.deliveryLocation,
    required this.createdAt,
    this.fulfillmentMethod = FulfillmentMethod.delivery,
    this.deliveryCharge,
    this.locationSnapshot,
  });

  final String id;
  final String buyerId;
  final String supplierId;
  final String supplierName;
  final List<OrderItemModel> items;
  final double totalAmount;
  final OrderStatus status;
  final String deliveryLocation;
  final DateTime createdAt;
  final FulfillmentMethod fulfillmentMethod;

  /// Populated only when an approved supplier pricing rule exists.
  final double? deliveryCharge;

  /// Immutable origin/destination snapshot stored on order placement.
  final LocationSnapshot? locationSnapshot;
}

/// Mirrors the `rentals` table.
class RentalModel {
  const RentalModel({
    required this.id,
    required this.equipmentId,
    required this.equipmentName,
    required this.renterId,
    required this.ownerId,
    required this.ownerName,
    required this.startDate,
    required this.endDate,
    required this.priceUnit,
    required this.durationUnits,
    required this.estimatedAmount,
    required this.status,
    required this.location,
    this.fulfillmentMethod = FulfillmentMethod.pickup,
    this.transportationCharge,
    this.locationSnapshot,
  });

  final String id;
  final String equipmentId;
  final String equipmentName;
  final String renterId;
  final String ownerId;
  final String ownerName;
  final DateTime startDate;
  final DateTime endDate;
  final PriceUnit priceUnit;
  final int durationUnits;
  final double estimatedAmount;
  final RentalStatus status;
  final String location;
  final FulfillmentMethod fulfillmentMethod;

  /// Populated only when an approved transportation pricing rule exists.
  final double? transportationCharge;

  /// Immutable origin/destination snapshot stored on rental booking.
  final LocationSnapshot? locationSnapshot;
}
