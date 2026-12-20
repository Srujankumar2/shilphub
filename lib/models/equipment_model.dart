import 'package:shilphub/core/constants/app_enums.dart';

/// Mirrors the `equipment` table using safe public column projections.
///
/// NOTE: Uses `rental_price` and `price_unit` consistently across Flutter and DB.
/// Exact `yard_address`, `latitude`, `longitude`, and `geo_point` are never
/// requested on public discovery queries.
class EquipmentModel {
  const EquipmentModel({
    required this.id,
    required this.ownerId,
    required this.ownerName,
    required this.ownerPhone,
    required this.name,
    required this.category,
    required this.description,
    required this.rentalPrice,
    required this.priceUnit,
    required this.isAvailable,
    required this.location,
    this.ownerVerified = false,
    this.yardAddress,
    this.imageUrl,
    this.latitude,
    this.longitude,
    this.distanceKm,
    this.archivedAt,
    this.createdAt,
  });

  final String id;
  final String ownerId;
  final String ownerName;
  final bool ownerVerified;
  final String ownerPhone;
  final String name;
  final String category;
  final String description;
  final double rentalPrice;
  final PriceUnit priceUnit;
  final bool isAvailable;
  final String location;

  /// Write-only on public catalog; exact yard address is never selected publicly.
  final String? yardAddress;
  final String? imageUrl;
  final double? latitude;
  final double? longitude;
  final double? distanceKm;
  final DateTime? archivedAt;
  final DateTime? createdAt;

  factory EquipmentModel.fromSupabase(
    Map<String, dynamic> json, {
    Map<String, dynamic>? publicProfile,
    double? distanceKm,
  }) {
    final company = publicProfile?['company_name'] as String?;
    final fullName = publicProfile?['full_name'] as String?;
    final displayOwner = (company != null && company.trim().isNotEmpty)
        ? company.trim()
        : (fullName ?? 'Equipment Owner');

    return EquipmentModel(
      id: json['id'] as String,
      ownerId: json['owner_id'] as String,
      ownerName: displayOwner,
      ownerVerified: (publicProfile?['is_verified'] as bool?) ?? false,
      ownerPhone: '',
      name: json['name'] as String,
      category: json['category'] as String,
      description: (json['description'] as String?) ?? '',
      rentalPrice: (json['rental_price'] as num).toDouble(),
      priceUnit: PriceUnit.fromDb(json['price_unit'] as String),
      isAvailable: (json['is_available'] as bool?) ?? true,
      location: (json['location'] as String?) ?? '',
      imageUrl: json['image_url'] as String?,
      latitude: (json['approx_latitude'] as num?)?.toDouble(),
      longitude: (json['approx_longitude'] as num?)?.toDouble(),
      distanceKm: distanceKm ?? (json['distance_km'] as num?)?.toDouble(),
      archivedAt: json['archived_at'] != null
          ? DateTime.tryParse(json['archived_at'] as String)
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  /// Explicitly whitelisted INSERT columns matching migration 008 grants.
  Map<String, dynamic> toInsertPayload() => {
    'owner_id': ownerId,
    'name': name.trim(),
    'category': category,
    'description': description.trim(),
    'rental_price': rentalPrice,
    'price_unit': priceUnit.dbValue,
    'is_available': isAvailable,
    'location': location.trim(),
    if (yardAddress != null && yardAddress!.trim().isNotEmpty)
      'yard_address': yardAddress!.trim(),
    if (imageUrl != null && imageUrl!.trim().isNotEmpty)
      'image_url': imageUrl!.trim(),
    if (latitude != null && longitude != null) 'latitude': latitude,
    if (latitude != null && longitude != null) 'longitude': longitude,
  };

  /// Explicitly whitelisted UPDATE columns matching migration 008 grants.
  Map<String, dynamic> toUpdatePayload() => {
    'name': name.trim(),
    'category': category,
    'description': description.trim(),
    'rental_price': rentalPrice,
    'price_unit': priceUnit.dbValue,
    'is_available': isAvailable,
    'location': location.trim(),
    if (yardAddress != null && yardAddress!.trim().isNotEmpty)
      'yard_address': yardAddress!.trim(),
    'image_url': (imageUrl?.trim().isEmpty ?? true) ? null : imageUrl!.trim(),
    if (latitude != null && longitude != null) 'latitude': latitude,
    if (latitude != null && longitude != null) 'longitude': longitude,
  };

  factory EquipmentModel.fromJson(Map<String, dynamic> json) {
    return EquipmentModel(
      id: json['id'] as String,
      ownerId: json['owner_id'] as String,
      ownerName: (json['owner_name'] as String?) ?? 'Equipment Owner',
      ownerPhone: (json['owner_phone'] as String?) ?? '',
      name: json['name'] as String,
      category: json['category'] as String,
      description: (json['description'] as String?) ?? '',
      rentalPrice: (json['rental_price'] as num).toDouble(),
      priceUnit: PriceUnit.fromDb(json['price_unit'] as String),
      isAvailable: (json['is_available'] as bool?) ?? true,
      location: (json['location'] as String?) ?? '',
      imageUrl: json['image_url'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'owner_id': ownerId,
    'name': name,
    'category': category,
    'description': description,
    'rental_price': rentalPrice,
    'price_unit': priceUnit.dbValue,
    'is_available': isAvailable,
    'location': location,
    'image_url': imageUrl,
  };
}
