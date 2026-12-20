import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/app.dart';
import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/routing/app_router.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/models/profile_model.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const contractor = ProfileModel(
    id: 'c-1',
    fullName: 'Test Contractor',
    email: 'c@test.invalid',
    phoneNumber: '9876543210',
    location: 'Pune',
    role: UserRole.contractor,
    roles: [UserRole.contractor],
  );
  const supplier = ProfileModel(
    id: 's-1',
    fullName: 'Test Supplier',
    email: 's@test.invalid',
    phoneNumber: '9876543210',
    location: 'Pune',
    role: UserRole.supplier,
    roles: [UserRole.supplier],
  );
  const owner = ProfileModel(
    id: 'o-1',
    fullName: 'Test Owner',
    email: 'o@test.invalid',
    phoneNumber: '9876543210',
    location: 'Pune',
    role: UserRole.equipmentOwner,
    roles: [UserRole.equipmentOwner],
  );
  const suspendedSupplier = ProfileModel(
    id: 'ss-1',
    fullName: 'Suspended Supplier',
    email: 'ss@test.invalid',
    phoneNumber: '9876543210',
    location: 'Pune',
    role: UserRole.supplier,
    roles: [UserRole.supplier],
    accountStatus: AccountStatus.suspended,
  );

  Future<ProviderContainer> pumpLiveAs(
    WidgetTester tester,
    ProfileModel user,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        isLiveMarketplaceProvider.overrideWithValue(true),
        isWorkersJobsLiveProvider.overrideWithValue(true),
        authenticatedProfileProvider.overrideWithValue(user),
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
    return container;
  }

  testWidgets('Contractor cannot see or open Post Material / Post Equipment', (
    tester,
  ) async {
    final container = await pumpLiveAs(tester, contractor);
    final router = container.read(appRouterProvider);

    router.go(RoutePaths.materials);
    await tester.pumpAndSettle();
    expect(find.text('Post Material'), findsNothing);
    expect(find.byType(DemoDataBanner), findsNothing);

    router.go(RoutePaths.postMaterial);
    await tester.pumpAndSettle();
    expect(find.text('Post a Material'), findsNothing);

    router.go(RoutePaths.equipment);
    await tester.pumpAndSettle();
    expect(find.text('Post Equipment'), findsNothing);

    router.go(RoutePaths.postEquipment);
    await tester.pumpAndSettle();
    expect(
      find.text('Equipment Yard Location (Origin for Rentals)'),
      findsNothing,
    );

    router.go(RoutePaths.jobs);
    await tester.pumpAndSettle();
    expect(find.text('Post Job'), findsOneWidget);
  });

  testWidgets('Active Supplier sees Post Material and can open route', (
    tester,
  ) async {
    final container = await pumpLiveAs(tester, supplier);
    final router = container.read(appRouterProvider);

    router.go(RoutePaths.materials);
    await tester.pumpAndSettle();
    expect(find.text('Post Material'), findsOneWidget);

    router.go(RoutePaths.postMaterial);
    await tester.pumpAndSettle();
    expect(find.text('Post a Material'), findsOneWidget);
  });

  testWidgets('Active Equipment Owner sees Post Equipment and can open route', (
    tester,
  ) async {
    final container = await pumpLiveAs(tester, owner);
    final router = container.read(appRouterProvider);

    router.go(RoutePaths.equipment);
    await tester.pumpAndSettle();
    expect(find.text('Post Equipment'), findsOneWidget);

    router.go(RoutePaths.postEquipment);
    await tester.pumpAndSettle();
    expect(find.text('Post Equipment'), findsWidgets);
  });

  testWidgets('Suspended supplier cannot see Post Material or open route', (
    tester,
  ) async {
    final container = await pumpLiveAs(tester, suspendedSupplier);
    final router = container.read(appRouterProvider);

    router.go(RoutePaths.materials);
    await tester.pumpAndSettle();
    expect(find.text('Post Material'), findsNothing);

    router.go(RoutePaths.postMaterial);
    await tester.pumpAndSettle();
    expect(find.text('Post a Material'), findsNothing);
  });
}
