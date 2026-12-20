/// Mirrors the `materials` table using safe public column projections.
///
/// NOTE: Uses `quantity` consistently as the database column for available stock.
/// Exact `warehouse_address`, `latitude`, `longitude`, and `geo_point` are never
/// requested on public discovery queries.
class MaterialModel {
  const MaterialModel({
    required this.id,
    required this.supplierId,
    required this.supplierName,
    required this.supplierPhone,
    required this.name,
    required this.category,
    required this.description,
    required this.price,
    required this.unit,
    required this.quantity,
    required this.location,
    this.supplierVerified = false,
    this.warehouseAddress,
    this.imageUrl,
    this.latitude,
    this.longitude,
    this.distanceKm,
    this.archivedAt,
    this.createdAt,
  });

  final String id;
  final String supplierId;
  final String supplierName;
  final bool supplierVerified;
  final String supplierPhone;
  final String name;
  final String category;
  final String description;
  final double price;
  final String unit;
  final int quantity;
  final String location;

  /// Write-only on public catalog; exact warehouse address is never selected publicly.
  final String? warehouseAddress;
  final String? imageUrl;

  /// Approximate public discovery coordinates (`approx_latitude`/`approx_longitude`)
  /// when loaded from Supabase; exact coordinates on write.
  final double? latitude;
  final double? longitude;
  final double? distanceKm;
  final DateTime? archivedAt;
  final DateTime? createdAt;

  factory MaterialModel.fromSupabase(
    Map<String, dynamic> json, {
    Map<String, dynamic>? publicProfile,
    double? distanceKm,
  }) {
    final company = publicProfile?['company_name'] as String?;
    final fullName = publicProfile?['full_name'] as String?;
    final displaySupplier = (company != null && company.trim().isNotEmpty)
        ? company.trim()
        : (fullName ?? 'Supplier');

    return MaterialModel(
      id: json['id'] as String,
      supplierId: json['supplier_id'] as String,
      supplierName: displaySupplier,
      supplierVerified: (publicProfile?['is_verified'] as bool?) ?? false,
      supplierPhone: '',
      name: json['name'] as String,
      category: json['category'] as String,
      description: (json['description'] as String?) ?? '',
      price: (json['price'] as num).toDouble(),
      unit: json['unit'] as String,
      quantity: (json['quantity'] as num).toInt(),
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
    'supplier_id': supplierId,
    'name': name.trim(),
    'category': category,
    'description': description.trim(),
    'price': price,
    'unit': unit.trim(),
    'quantity': quantity,
    'location': location.trim(),
    if (warehouseAddress != null && warehouseAddress!.trim().isNotEmpty)
      'warehouse_address': warehouseAddress!.trim(),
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
    'price': price,
    'unit': unit.trim(),
    'quantity': quantity,
    'location': location.trim(),
    if (warehouseAddress != null && warehouseAddress!.trim().isNotEmpty)
      'warehouse_address': warehouseAddress!.trim(),
    'image_url': (imageUrl?.trim().isEmpty ?? true) ? null : imageUrl!.trim(),
    if (latitude != null && longitude != null) 'latitude': latitude,
    if (latitude != null && longitude != null) 'longitude': longitude,
  };

  factory MaterialModel.fromJson(Map<String, dynamic> json) {
    return MaterialModel(
      id: json['id'] as String,
      supplierId: json['supplier_id'] as String,
      supplierName: (json['supplier_name'] as String?) ?? 'Supplier',
      supplierPhone: (json['supplier_phone'] as String?) ?? '',
      name: json['name'] as String,
      category: json['category'] as String,
      description: (json['description'] as String?) ?? '',
      price: (json['price'] as num).toDouble(),
      unit: json['unit'] as String,
      quantity: (json['quantity'] as num).toInt(),
      location: (json['location'] as String?) ?? '',
      imageUrl: json['image_url'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'supplier_id': supplierId,
    'name': name,
    'category': category,
    'description': description,
    'price': price,
    'unit': unit,
    'quantity': quantity,
    'location': location,
    'image_url': imageUrl,
  };
}
