import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/models/material_model.dart';
import 'package:shilphub/repositories/interfaces/marketplace_repositories.dart';
import 'package:shilphub/repositories/supabase/supabase_marketplace_helpers.dart';

/// Explicit safe column projection matching migration 008 least-privilege grants.
/// Never requests `warehouse_address`, `latitude`, `longitude`, or `geo_point`.
const String _kMaterialSafeColumns =
    'id, supplier_id, name, category, description, price, unit, quantity, '
    'location, image_url, approx_latitude, approx_longitude, archived_at, '
    'created_at, updated_at';

class SupabaseMaterialRepository implements MaterialRepository {
  SupabaseMaterialRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<MaterialModel>> getMaterials({
    String? query,
    String? category,
    String? supplierId,
    double? nearLat,
    double? nearLng,
    double? maxRadiusKm,
  }) async {
    try {
      final useNearby =
          nearLat != null && nearLng != null && maxRadiusKm != null;
      final distanceById = <String, double>{};
      List<String>? orderedIds;

      if (useNearby) {
        final rpcRes = await _client.rpc<dynamic>(
          'find_nearby_materials',
          params: {
            'p_lat': nearLat,
            'p_lng': nearLng,
            'p_radius_km': maxRadiusKm,
            'p_category': (category != null && category.isNotEmpty)
                ? category
                : null,
          },
        );
        final rpcRows = (rpcRes as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList(growable: false);
        if (rpcRows.isEmpty) return const [];
        orderedIds = [];
        for (final row in rpcRows) {
          final id = row['id'] as String;
          orderedIds.add(id);
          final d = (row['distance_km'] as num?)?.toDouble();
          if (d != null) distanceById[id] = d;
        }
      }

      var req = _client
          .from('materials')
          .select(_kMaterialSafeColumns)
          .isFilter('archived_at', null);

      if (orderedIds != null) req = req.inFilter('id', orderedIds);
      if (category != null && category.isNotEmpty) {
        req = req.eq('category', category);
      }
      if (supplierId != null && supplierId.isNotEmpty) {
        req = req.eq('supplier_id', supplierId);
      }

      final data = await req.order('created_at', ascending: false);
      final rows = (data as List<dynamic>).whereType<Map<String, dynamic>>();
      final profiles = await fetchPublicProfileMap(_client);

      final list = rows
          .map(
            (r) => MaterialModel.fromSupabase(
              r,
              publicProfile: profiles[r['supplier_id']],
              distanceKm: distanceById[r['id']],
            ),
          )
          .toList();

      if (orderedIds != null) {
        final idx = {
          for (var i = 0; i < orderedIds.length; i++) orderedIds[i]: i,
        };
        list.sort(
          (a, b) => (idx[a.id] ?? 999999).compareTo(idx[b.id] ?? 999999),
        );
      }

      final q = (query ?? '').trim().toLowerCase();
      if (q.isEmpty) return list;
      return list.where((m) {
        return '${m.name} ${m.category} ${m.supplierName} ${m.location} ${m.description}'
            .toLowerCase()
            .contains(q);
      }).toList();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load materials: $error');
    }
  }

  @override
  Future<MaterialModel?> getMaterialById(String id) async {
    try {
      final row = await _client
          .from('materials')
          .select(_kMaterialSafeColumns)
          .eq('id', id)
          .maybeSingle();
      if (row == null) return null;
      final profiles = await fetchPublicProfileMap(_client);
      return MaterialModel.fromSupabase(
        row,
        publicProfile: profiles[row['supplier_id']],
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load material details: $error');
    }
  }

  @override
  Future<void> createMaterial(MaterialModel material) async {
    try {
      await _client.from('materials').insert(material.toInsertPayload());
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to post material: $error');
    }
  }

  Future<void> updateMaterial(MaterialModel material) async {
    try {
      final row = await _client
          .from('materials')
          .update(material.toUpdatePayload())
          .eq('id', material.id)
          .select('id')
          .maybeSingle();
      if (row == null) {
        throw const UnauthorizedException(
          'Material update rejected. Verify ownership and active status.',
        );
      }
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }

  Future<void> archiveMaterial(String materialId) async {
    try {
      await _client
          .from('materials')
          .update({'archived_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', materialId);
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }
}
