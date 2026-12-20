import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/app.dart';
import 'package:shilphub/core/routing/app_router.dart';
import 'package:shilphub/core/routing/route_names.dart';

final _allRoutes = <String>[
  RoutePaths.home,
  RoutePaths.marketplace,
  RoutePaths.workers,
  RoutePaths.workerDetail('wrk-001'),
  RoutePaths.jobs,
  RoutePaths.jobDetail('job-001'),
  RoutePaths.postJob,
  RoutePaths.materials,
  RoutePaths.materialDetail('mat-001'),
  RoutePaths.postMaterial,
  RoutePaths.suppliers,
  RoutePaths.supplierDetail('sup-001'),
  RoutePaths.equipment,
  RoutePaths.equipmentDetail('eqp-001'),
  RoutePaths.postEquipment,
  RoutePaths.rentals,
  RoutePaths.orders,
  RoutePaths.chat,
  RoutePaths.profile,
  RoutePaths.howItWorks,
  RoutePaths.login,
  RoutePaths.register,
];

Future<void> _verifyRoutesAt(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer();
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const ShilpHubApp()),
  );
  await tester.pumpAndSettle();

  final router = container.read(appRouterProvider);
  for (final path in _allRoutes) {
    router.go(path);
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'Route "$path" failed at ${size.width}x${size.height}.',
    );
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('All 22 ShilpHub routes render cleanly on desktop (1280x900)', (
    tester,
  ) async {
    await _verifyRoutesAt(tester, const Size(1280, 900));
  });

  testWidgets('All 22 ShilpHub routes render cleanly on tablet (820x1024)', (
    tester,
  ) async {
    await _verifyRoutesAt(tester, const Size(820, 1024));
  });

  testWidgets('All 22 ShilpHub routes render cleanly on mobile (390x844)', (
    tester,
  ) async {
    await _verifyRoutesAt(tester, const Size(390, 844));
  });

  testWidgets('Removed /ai-assistant route falls back to error view', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ShilpHubApp(),
      ),
    );
    await tester.pumpAndSettle();

    container.read(appRouterProvider).go('/ai-assistant');
    await tester.pumpAndSettle();

    expect(find.text('Page not found'), findsOneWidget);
  });
}
