import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/config/app_config.dart';
import 'package:shilphub/models/chat_models.dart';
import 'package:shilphub/models/equipment_model.dart';
import 'package:shilphub/models/job_model.dart';
import 'package:shilphub/models/material_model.dart';
import 'package:shilphub/models/profile_model.dart';
import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/models/transaction_models.dart';
import 'package:shilphub/models/worker_profile_model.dart';
import 'package:shilphub/providers/auth_provider.dart';
import 'package:shilphub/repositories/interfaces/marketplace_repositories.dart';
import 'package:shilphub/repositories/mock/mock_data.dart';
import 'package:shilphub/repositories/mock/mock_repositories.dart';
import 'package:shilphub/repositories/supabase/supabase_address_repository.dart';
import 'package:shilphub/repositories/supabase/supabase_admin_repository.dart';
import 'package:shilphub/repositories/supabase/supabase_chat_repository.dart';
import 'package:shilphub/repositories/supabase/supabase_equipment_repository.dart';
import 'package:shilphub/repositories/supabase/supabase_job_repository.dart';
import 'package:shilphub/repositories/supabase/supabase_material_repository.dart';
import 'package:shilphub/repositories/supabase/supabase_order_repository.dart';
import 'package:shilphub/repositories/supabase/supabase_rental_repository.dart';
import 'package:shilphub/repositories/supabase/supabase_supplier_repository.dart';
import 'package:shilphub/repositories/supabase/supabase_worker_repository.dart';
import 'package:shilphub/services/location_service.dart';
import 'package:shilphub/services/marketplace_storage_service.dart';
import 'package:shilphub/services/supabase_routing_service.dart';
import 'package:shilphub/services/supabase_service.dart';

// ---------------------------------------------------------------------------
// Theme & Backend State
// ---------------------------------------------------------------------------

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.light;

  void toggle() {
    state = state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

final supabaseStateProvider = Provider<SupabaseState>((ref) {
  return SupabaseService.state;
});

final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  final state = ref.watch(supabaseStateProvider);
  return state.isReady ? Supabase.instance.client : null;
});

final isUsingMockDataProvider = Provider<bool>((ref) {
  final supabase = ref.watch(supabaseStateProvider);
  return AppConfig.useMockRepositories || !supabase.isReady;
});

final currentProfileProvider = Provider<ProfileModel>((ref) {
  // Uses live authenticated Supabase profile when signed in; falls back to
  // clearly labeled demo preview profile only for non-auth mock widgets.
  return ref.watch(authenticatedProfileProvider) ?? MockData.demoProfile;
});

/// Centralized authorization flag guarding `/admin*` routes.
///
/// Whenever Supabase is initialized (staging or production), mock preview
/// authorization (`ADMIN_UI_PREVIEW`) is completely disabled and access is
/// granted strictly when the server-loaded `user_roles` table confirms
/// `super_admin` AND `account_status == 'active'`.
final isAdminAuthorizedProvider = Provider<bool>((ref) {
  final supabaseState = ref.watch(supabaseStateProvider);
  final authState = ref.watch(authStateProvider);
  if (supabaseState.isInitialized) {
    return authState.isActiveSuperAdmin;
  }
  return AppConfig.allowAdminUiPreview;
});

final locationServiceProvider = Provider<LocationService>(
  (ref) => const DeviceLocationService(),
);

final geocodingServiceProvider = Provider<GeocodingService>(
  (ref) => const UnconfiguredGeocodingService(),
);

final routingServiceProvider = Provider<RoutingService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client != null) return SupabaseRoutingService(client);
  return const UnconfiguredRoutingService();
});

final marketplaceStorageServiceProvider = Provider<MarketplaceStorageService>((
  ref,
) {
  final client = ref.watch(supabaseClientProvider);
  return MarketplaceStorageService(client);
});

final savedAddressesProvider = Provider<List<SavedAddressModel>>(
  (ref) => MockData.savedAddresses,
);

/// Holds the user-selected search reference location (no background GPS).
class ActiveLocationNotifier extends Notifier<SavedAddressModel?> {
  @override
  SavedAddressModel? build() => null;

  void setLocation(SavedAddressModel? address) {
    state = address;
  }
}

final activeLocationProvider =
    NotifierProvider<ActiveLocationNotifier, SavedAddressModel?>(
      ActiveLocationNotifier.new,
    );

// ---------------------------------------------------------------------------
// Shared Repositories (swap mock -> Supabase in Phases 4–9 without UI edits)
// ---------------------------------------------------------------------------

final isWorkersJobsLiveProvider = Provider<bool>((ref) {
  return ref.watch(supabaseStateProvider).isInitialized;
});

final workerRepositoryProvider = Provider<WorkerRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client != null) return SupabaseWorkerRepository(client);
  return const MockWorkerRepository();
});

final jobRepositoryProvider = Provider<JobRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client != null) return SupabaseJobRepository(client);
  return const MockJobRepository();
});
final isLiveMarketplaceProvider = Provider<bool>((ref) {
  return ref.watch(supabaseStateProvider).isInitialized;
});

final materialRepositoryProvider = Provider<MaterialRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client != null) return SupabaseMaterialRepository(client);
  return const MockMaterialRepository();
});

final supplierRepositoryProvider = Provider<SupplierRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client != null) return SupabaseSupplierRepository(client);
  return const MockSupplierRepository();
});

final equipmentRepositoryProvider = Provider<EquipmentRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client != null) return SupabaseEquipmentRepository(client);
  return const MockEquipmentRepository();
});

final rentalRepositoryProvider = Provider<RentalRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client != null) return SupabaseRentalRepository(client);
  return const MockRentalRepository();
});

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client != null) return SupabaseOrderRepository(client);
  return const MockOrderRepository();
});

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client != null) return SupabaseChatRepository(client);
  return const MockChatRepository();
});

final addressRepositoryProvider = Provider<SupabaseAddressRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return SupabaseAddressRepository(client);
});

final adminRepositoryProvider = Provider<SupabaseAdminRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return SupabaseAdminRepository(client);
});

final liveSavedAddressesProvider = FutureProvider<List<SavedAddressModel>>((
  ref,
) async {
  final repo = ref.watch(addressRepositoryProvider);
  final user = ref.watch(authenticatedProfileProvider);
  if (repo == null || user == null) return MockData.savedAddresses;
  return repo.getMyAddresses(user.id);
});

// ---------------------------------------------------------------------------
// Shared Read Providers
// ---------------------------------------------------------------------------

final workersProvider = FutureProvider<List<WorkerProfileModel>>((ref) {
  return ref.watch(workerRepositoryProvider).getWorkers();
});

final workerDetailProvider = FutureProvider.family<WorkerProfileModel?, String>(
  (ref, id) {
    return ref.watch(workerRepositoryProvider).getWorkerById(id);
  },
);

final myWorkerProfileProvider = FutureProvider<WorkerProfileModel?>((ref) {
  final profile = ref.watch(authenticatedProfileProvider);
  if (profile == null) return null;
  return ref.watch(workerRepositoryProvider).getMyWorkerProfile(profile.id);
});

final jobsProvider = FutureProvider<List<JobModel>>((ref) {
  return ref.watch(jobRepositoryProvider).getJobs();
});

final jobDetailProvider = FutureProvider.family<JobModel?, String>((ref, id) {
  return ref.watch(jobRepositoryProvider).getJobById(id);
});

final jobApplicationsProvider =
    FutureProvider.family<List<JobApplicationModel>, String>((ref, jobId) {
      return ref.watch(jobRepositoryProvider).getApplicationsForJob(jobId);
    });

final myJobApplicationsProvider = FutureProvider<List<JobApplicationModel>>((
  ref,
) async {
  final myWp = await ref.watch(myWorkerProfileProvider.future);
  if (myWp == null) return const [];
  return ref.watch(jobRepositoryProvider).getMyApplications(myWp.id);
});

final materialsProvider = FutureProvider<List<MaterialModel>>((ref) {
  return ref.watch(materialRepositoryProvider).getMaterials();
});

final suppliersProvider = FutureProvider<List<ProfileModel>>((ref) {
  return ref.watch(supplierRepositoryProvider).getSuppliers();
});

final equipmentListProvider = FutureProvider<List<EquipmentModel>>((ref) {
  return ref.watch(equipmentRepositoryProvider).getEquipment();
});

final rentalsProvider = FutureProvider<List<RentalModel>>((ref) {
  final isLive = ref.watch(isLiveMarketplaceProvider);
  final user = ref.watch(authenticatedProfileProvider);
  if (isLive && user == null) return const [];
  return ref.watch(rentalRepositoryProvider).getRentals();
});

final ordersProvider = FutureProvider<List<OrderModel>>((ref) {
  final isLive = ref.watch(isLiveMarketplaceProvider);
  final user = ref.watch(authenticatedProfileProvider);
  if (isLive && user == null) return const [];
  return ref.watch(orderRepositoryProvider).getOrders();
});

final conversationsProvider = FutureProvider<List<ConversationModel>>((ref) {
  return ref.watch(chatRepositoryProvider).getConversations();
});
