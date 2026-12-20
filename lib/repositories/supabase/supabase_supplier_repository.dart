import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/models/profile_model.dart';
import 'package:shilphub/repositories/interfaces/marketplace_repositories.dart';
import 'package:shilphub/repositories/supabase/supabase_marketplace_helpers.dart';

/// Discovers active suppliers strictly from public material listings joined
/// with safe `get_marketplace_profiles()` display metadata (no private email/phone).
class SupabaseSupplierRepository implements SupplierRepository {
  SupabaseSupplierRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<ProfileModel>> getSuppliers({String? query}) async {
    try {
      final matRows = await _client
          .from('materials')
          .select('supplier_id, location, approx_latitude, approx_longitude')
          .isFilter('archived_at', null);

      final supplierMeta = <String, Map<String, dynamic>>{};
      for (final row
          in (matRows as List<dynamic>).whereType<Map<String, dynamic>>()) {
        final sid = row['supplier_id'] as String?;
        if (sid != null && !supplierMeta.containsKey(sid)) {
          supplierMeta[sid] = row;
        }
      }
      if (supplierMeta.isEmpty) return const [];

      final publicProfiles = await fetchPublicProfileMap(_client);
      final suppliers = <ProfileModel>[];

      for (final entry in supplierMeta.entries) {
        final prof = publicProfiles[entry.key];
        final meta = entry.value;
        suppliers.add(
          ProfileModel(
            id: entry.key,
            fullName: (prof?['full_name'] as String?) ?? 'ShilpHub Supplier',
            email: '',
            phoneNumber: '',
            location:
                (prof?['location'] as String?) ??
                (meta['location'] as String?) ??
                '',
            companyName: prof?['company_name'] as String?,
            avatarUrl: prof?['avatar_url'] as String?,
            isVerified: (prof?['is_verified'] as bool?) ?? false,
            role: UserRole.supplier,
            roles: const [UserRole.supplier],
            latitude: (meta['approx_latitude'] as num?)?.toDouble(),
            longitude: (meta['approx_longitude'] as num?)?.toDouble(),
          ),
        );
      }

      final q = (query ?? '').trim().toLowerCase();
      if (q.isEmpty) return suppliers;
      return suppliers.where((s) {
        return '${s.fullName} ${s.companyName ?? ''} ${s.location}'
            .toLowerCase()
            .contains(q);
      }).toList();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to load suppliers: $error');
    }
  }

  @override
  Future<ProfileModel?> getSupplierById(String id) async {
    final all = await getSuppliers();
    for (final s in all) {
      if (s.id == id) return s;
    }
    return null;
  }
}
