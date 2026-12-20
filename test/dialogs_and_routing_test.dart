import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/app.dart';
import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/routing/app_router.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/widgets/route_map_sheet.dart';
import 'package:shilphub/models/equipment_model.dart';
import 'package:shilphub/models/material_model.dart';
import 'package:shilphub/models/profile_model.dart';
import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';
import 'package:shilphub/services/location_service.dart';

class _FakeLiveRoutingService implements RoutingService {
  const _FakeLiveRoutingService(this.estimate);
  final RouteEstimate? estimate;

  @override
  bool get isLive => true;

  @override
  Future<RouteEstimate?> calculateRoadRoute({
    required GeoPoint origin,
    required GeoPoint destination,
    required String originLabel,
    required String destinationLabel,
  }) async => estimate;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Material order dialog opens, cancels, reopens without errors', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const user = ProfileModel(
      id: 'u-buyer',
      fullName: 'Test Buyer',
      email: 'buyer@example.com',
      phoneNumber: '9876543210',
      location: 'Pune',
      role: UserRole.contractor,
      roles: [UserRole.contractor],
    );
    const mat = MaterialModel(
      id: 'mat-t1',
      supplierId: 'sup-1',
      supplierName: 'Shree Cement',
      supplierPhone: '',
      name: 'OPC 53 Cement',
      category: 'Cement & Concrete',
      description: 'Test cement',
      price: 400,
      unit: 'bag',
      quantity: 50,
      location: 'Pune',
    );

    final container = ProviderContainer(
      overrides: [
        isLiveMarketplaceProvider.overrideWithValue(true),
        authenticatedProfileProvider.overrideWithValue(user),
        materialsProvider.overrideWith((ref) async => const [mat]),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ShilpHubApp(),
      ),
    );
    await tester.pumpAndSettle();

    container.read(appRouterProvider).go(RoutePaths.materialDetail('mat-t1'));
    await tester.pumpAndSettle();

    // Open -> Cancel -> Reopen -> Cancel (regression for controller disposal!)
    await tester.ensureVisible(find.text('Place Order'));
    await tester.tap(find.text('Place Order'));
    await tester.pumpAndSettle();
    expect(find.text('Order OPC 53 Cement'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Place Order'));
    await tester.pumpAndSettle();
    expect(find.text('Order OPC 53 Cement'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Equipment rental dialog opens, cancels, reopens without errors',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const user = ProfileModel(
        id: 'u-renter',
        fullName: 'Test Renter',
        email: 'renter@example.com',
        phoneNumber: '9876543210',
        location: 'Pune',
        role: UserRole.contractor,
        roles: [UserRole.contractor],
      );
      const eqp = EquipmentModel(
        id: 'eqp-t1',
        ownerId: 'own-1',
        ownerName: 'Apex Fleet',
        ownerPhone: '',
        name: 'Excavator 20T',
        category: 'Excavators',
        description: 'Test excavator',
        rentalPrice: 10000,
        priceUnit: PriceUnit.daily,
        isAvailable: true,
        location: 'Pune',
      );

      final container = ProviderContainer(
        overrides: [
          isLiveMarketplaceProvider.overrideWithValue(true),
          authenticatedProfileProvider.overrideWithValue(user),
          equipmentListProvider.overrideWith((ref) async => const [eqp]),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ShilpHubApp(),
        ),
      );
      await tester.pumpAndSettle();

      container
          .read(appRouterProvider)
          .go(RoutePaths.equipmentDetail('eqp-t1'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Request Rental'));
      await tester.tap(find.text('Request Rental'));
      await tester.pumpAndSettle();
      expect(find.text('Rent Excavator 20T'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Request Rental'));
      await tester.pumpAndSettle();
      expect(find.text('Rent Excavator 20T'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('RouteMapView displays real road route and hides pending label', (
    tester,
  ) async {
    const snap = LocationSnapshot(
      originAddress: 'Hadapsar, Pune',
      originLatitude: 18.5018,
      originLongitude: 73.8636,
      destinationAddress: 'Camp, Pune',
      destinationLatitude: 18.5314,
      destinationLongitude: 73.8446,
      fulfillmentMethod: FulfillmentMethod.delivery,
    );

    const route = RouteEstimate(
      originLabel: 'Hadapsar, Pune',
      destinationLabel: 'Camp, Pune',
      distanceKm: 5.49,
      durationMinutes: 8,
      isRoadRoute: true,
      routeGeometry: [
        GeoPoint(latitude: 18.5018, longitude: 73.8636),
        GeoPoint(latitude: 18.5314, longitude: 73.8446),
      ],
      providerName: 'OpenRouteService',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          routingServiceProvider.overrideWithValue(
            const _FakeLiveRoutingService(route),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RouteMapView(
                title: 'Test Route',
                statusLabel: 'Approved',
                snapshot: snap,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('5.5 km'), findsOneWidget);
    expect(find.textContaining('8 min'), findsOneWidget);
    expect(find.text('Pending routing API'), findsNothing);
    expect(
      find.text('OpenRouteService Road Route · Not live tracking'),
      findsOneWidget,
    );
  });

  testWidgets('RouteMapView handles missing destination coordinates honestly', (
    tester,
  ) async {
    const snap = LocationSnapshot(
      originAddress: 'Hadapsar, Pune',
      originLatitude: 18.5018,
      originLongitude: 73.8636,
      destinationAddress: 'Badvel',
      fulfillmentMethod: FulfillmentMethod.delivery,
    );

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RouteMapView(
                title: 'Missing Coords Route',
                statusLabel: 'Requested',
                snapshot: snap,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Coordinates missing · Cannot route'), findsOneWidget);
    expect(find.text('Pending routing API'), findsNothing);
  });
}
