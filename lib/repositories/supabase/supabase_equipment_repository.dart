import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/models/equipment_model.dart';
import 'package:shilphub/repositories/interfaces/marketplace_repositories.dart';
import 'package:shilphub/repositories/supabase/supabase_marketplace_helpers.dart';

/// Explicit safe column projection matching migration 008 least-privilege grants.
/// Never requests `yard_address`, `latitude`, `longitude`, or `geo_point`.
const String _kEquipmentSafeColumns =
    'id, owner_id, name, category, description, rental_price, price_unit, '
    'is_available, location, image_url, approx_latitude, approx_longitude, '
    'archived_at, created_at, updated_at';

class SupabaseEquipmentRepository implements EquipmentRepository {
  SupabaseEquipmentRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<EquipmentModel>> getEquipment({
    String? query,
    String? category,
    bool? availableOnly,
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
          'find_nearby_equipment',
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
          .from('equipment')
          .select(_kEquipmentSafeColumns)
          .isFilter('archived_at', null);

      if (orderedIds != null) req = req.inFilter('id', orderedIds);
      if (category != null && category.isNotEmpty) {
        req = req.eq('category', category);
      }
      if (availableOnly == true) {
        req = req.eq('is_available', true);
      }

      final data = await req.order('created_at', ascending: false);
      final rows = (data as List<dynamic>).whereType<Map<String, dynamic>>();
      final profiles = await fetchPublicProfileMap(_client);

      final list = rows
          .map(
            (r) => EquipmentModel.fromSupabase(
              r,
              publicProfile: profiles[r['owner_id']],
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
      return list.where((e) {
        return '${e.name} ${e.category} ${e.ownerName} ${e.location} ${e.description}'
            .toLowerCase()
            .contains(q);
      }).toList();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load equipment: $error');
    }
  }

  @override
  Future<EquipmentModel?> getEquipmentById(String id) async {
    try {
      final row = await _client
          .from('equipment')
          .select(_kEquipmentSafeColumns)
          .eq('id', id)
          .maybeSingle();
      if (row == null) return null;
      final profiles = await fetchPublicProfileMap(_client);
      return EquipmentModel.fromSupabase(
        row,
        publicProfile: profiles[row['owner_id']],
      );
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load equipment details: $error');
    }
  }

  @override
  Future<void> createEquipment(EquipmentModel equipment) async {
    try {
      await _client.from('equipment').insert(equipment.toInsertPayload());
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to post equipment: $error');
    }
  }

  Future<void> updateEquipment(EquipmentModel equipment) async {
    try {
      final row = await _client
          .from('equipment')
          .update(equipment.toUpdatePayload())
          .eq('id', equipment.id)
          .select('id')
          .maybeSingle();
      if (row == null) {
        throw const UnauthorizedException(
          'Equipment update rejected. Verify ownership and active status.',
        );
      }
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }

  Future<void> archiveEquipment(String equipmentId) async {
    try {
      await _client
          .from('equipment')
          .update({'archived_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', equipmentId);
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }
}
