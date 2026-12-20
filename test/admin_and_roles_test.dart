import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/app.dart';
import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/routing/app_router.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/features/admin/domain/admin_section.dart';
import 'package:shilphub/providers/app_providers.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test(
    'Internal role model supports 5 roles; public registration allows 4',
    () {
      expect(UserRole.values.length, 5);
      expect(UserRole.superAdmin.dbValue, 'super_admin');
      expect(UserRole.superAdmin.isAdmin, isTrue);
      expect(UserRole.superAdmin.isPublic, isFalse);

      expect(UserRole.publicRoles, const [
        UserRole.contractor,
        UserRole.worker,
        UserRole.supplier,
        UserRole.equipmentOwner,
      ]);
      expect(UserRole.publicRoles, isNot(contains(UserRole.superAdmin)));
    },
  );

  testWidgets('Unauthorized access to /admin redirects to access-denied', (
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

    expect(container.read(isAdminAuthorizedProvider), isFalse);

    container.read(appRouterProvider).go(RoutePaths.admin);
    await tester.pumpAndSettle();
    expect(find.text('Access Restricted'), findsOneWidget);

    container.read(appRouterProvider).go(RoutePaths.adminSection('users'));
    await tester.pumpAndSettle();
    expect(find.text('Access Restricted'), findsOneWidget);
  });

  testWidgets('All 17 Super Admin sections render cleanly on desktop & mobile', (
    tester,
  ) async {
    for (final size in const [Size(1280, 900), Size(390, 844)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      final container = ProviderContainer(
        overrides: [isAdminAuthorizedProvider.overrideWithValue(true)],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ShilpHubApp(),
        ),
      );
      await tester.pumpAndSettle();

      final router = container.read(appRouterProvider);
      for (final section in AdminSection.values) {
        router.go(RoutePaths.adminSection(section.slug));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason:
              'Admin section "${section.slug}" failed at ${size.width}x${size.height}.',
        );
      }

      container.dispose();
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
