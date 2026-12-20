import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/repositories/supabase/supabase_marketplace_helpers.dart';

/// Owner-only repository for `public.saved_addresses`.
class SupabaseAddressRepository {
  SupabaseAddressRepository(this._client);

  final SupabaseClient _client;

  Future<List<SavedAddressModel>> getMyAddresses(String userId) async {
    try {
      final rows = await _client
          .from('saved_addresses')
          .select(
            'id, user_id, label, address_type, formatted_address, city, '
            'latitude, longitude, is_default',
          )
          .eq('user_id', userId)
          .order('is_default', ascending: false)
          .order('created_at', ascending: false);

      return (rows as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(
            (r) => SavedAddressModel(
              id: r['id'] as String,
              userId: r['user_id'] as String,
              label: r['label'] as String,
              addressType: AddressType.values.firstWhere(
                (t) => t.dbValue == r['address_type'],
                orElse: () => AddressType.delivery,
              ),
              formattedAddress: r['formatted_address'] as String,
              city: (r['city'] as String?) ?? '',
              latitude: (r['latitude'] as num).toDouble(),
              longitude: (r['longitude'] as num).toDouble(),
              isDefault: (r['is_default'] as bool?) ?? false,
            ),
          )
          .toList();
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }

  Future<void> saveAddress({
    required String userId,
    required String label,
    required AddressType addressType,
    required String formattedAddress,
    required String city,
    required double latitude,
    required double longitude,
    bool isDefault = false,
  }) async {
    try {
      await _client.from('saved_addresses').insert({
        'user_id': userId,
        'label': label.trim(),
        'address_type': addressType.dbValue,
        'formatted_address': formattedAddress.trim(),
        'city': city.trim(),
        'latitude': latitude,
        'longitude': longitude,
        'is_default': isDefault,
      });
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Unable to save address: $error');
    }
  }

  Future<void> deleteAddress(String id) async {
    try {
      await _client.from('saved_addresses').delete().eq('id', id);
    } on PostgrestException catch (error) {
      throw mapPostgrestError(error);
    }
  }
}
