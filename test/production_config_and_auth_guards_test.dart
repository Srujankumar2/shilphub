import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/app.dart';
import 'package:shilphub/core/config/app_config.dart';
import 'package:shilphub/core/config/env_config.dart';
import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/routing/app_router.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/models/profile_model.dart';
import 'package:shilphub/models/transaction_models.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';
import 'package:shilphub/repositories/interfaces/marketplace_repositories.dart';

class _CountingOrderRepository implements OrderRepository {
  int getOrdersCalls = 0;

  @override
  Future<List<OrderModel>> getOrders() async {
    getOrdersCalls++;
    return const [];
  }
}

class _CountingRentalRepository implements RentalRepository {
  int getRentalsCalls = 0;

  @override
  Future<List<RentalModel>> getRentals() async {
    getRentalsCalls++;
    return const [];
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const testUser = ProfileModel(
    id: 'u-contractor-1',
    fullName: 'Test Contractor',
    email: 'contractor@example.com',
    phoneNumber: '',
    location: 'Pune',
    role: UserRole.contractor,
    roles: [UserRole.contractor],
  );

  group('Production configuration safeguards', () {
    test('AppConfig disables mock repositories whenever APP_ENV=production', () {
      if (EnvConfig.isProduction) {
        expect(AppConfig.useMockRepositories, isFalse);
        expect(AppConfig.allowAdminUiPreview, isFalse);
      } else {
        // Default dev/test mode preserves mock behavior intentionally.
        expect(AppConfig.useMockRepositories, isTrue);
      }
    });
  });

  group('Anonymous Orders and Rentals API guards', () {
    test('ordersProvider skips repository when live and unauthenticated', () async {
      final countingOrders = _CountingOrderRepository();
      final container = ProviderContainer(
        overrides: [
          isLiveMarketplaceProvider.overrideWithValue(true),
          authenticatedProfileProvider.overrideWithValue(null),
          orderRepositoryProvider.overrideWithValue(countingOrders),
        ],
      );
      addTearDown(container.dispose);

      final result = await container.read(ordersProvider.future);
      expect(result, isEmpty);
      expect(countingOrders.getOrdersCalls, 0);
    });

    test('rentalsProvider skips repository when live and unauthenticated', () async {
      final countingRentals = _CountingRentalRepository();
      final container = ProviderContainer(
        overrides: [
          isLiveMarketplaceProvider.overrideWithValue(true),
          authenticatedProfileProvider.overrideWithValue(null),
          rentalRepositoryProvider.overrideWithValue(countingRentals),
        ],
      );
      addTearDown(container.dispose);

      final result = await container.read(rentalsProvider.future);
      expect(result, isEmpty);
      expect(countingRentals.getRentalsCalls, 0);
    });

    test('ordersProvider and rentalsProvider call repository when authenticated', () async {
      final countingOrders = _CountingOrderRepository();
      final countingRentals = _CountingRentalRepository();
      final container = ProviderContainer(
        overrides: [
          isLiveMarketplaceProvider.overrideWithValue(true),
          authenticatedProfileProvider.overrideWithValue(testUser),
          orderRepositoryProvider.overrideWithValue(countingOrders),
          rentalRepositoryProvider.overrideWithValue(countingRentals),
        ],
      );
      addTearDown(container.dispose);

      await container.read(ordersProvider.future);
      await container.read(rentalsProvider.future);
      expect(countingOrders.getOrdersCalls, 1);
      expect(countingRentals.getRentalsCalls, 1);
    });

    testWidgets(
      'Anonymous visits to /orders and /rentals show sign-in prompt with 0 repo calls',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final countingOrders = _CountingOrderRepository();
        final countingRentals = _CountingRentalRepository();

        final container = ProviderContainer(
          overrides: [
            isLiveMarketplaceProvider.overrideWithValue(true),
            authenticatedProfileProvider.overrideWithValue(null),
            orderRepositoryProvider.overrideWithValue(countingOrders),
            rentalRepositoryProvider.overrideWithValue(countingRentals),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const ShilpHubApp(),
          ),
        );

        container.read(appRouterProvider).go(RoutePaths.orders);
        await tester.pumpAndSettle();
        expect(find.text('Sign in to view your orders'), findsOneWidget);
        expect(countingOrders.getOrdersCalls, 0);

        container.read(appRouterProvider).go(RoutePaths.rentals);
        await tester.pumpAndSettle();
        expect(find.text('Sign in to view your rentals'), findsOneWidget);
        expect(countingRentals.getRentalsCalls, 0);
      },
    );
  });
}
