import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/app.dart';
import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/utils/validators.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Desktop web layout renders ShilpHub home cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: ShilpHubApp()));
    await tester.pumpAndSettle();

    expect(find.text(AppConstants.tagline), findsWidgets);
    expect(find.text('Marketplace Modules'), findsOneWidget);
    expect(find.text('Workers'), findsWidgets);
    expect(find.text('Materials'), findsWidgets);
    expect(find.text('Equipment'), findsWidgets);
  });

  testWidgets('Tablet viewport renders adaptive web layout without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(820, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: ShilpHubApp()));
    await tester.pumpAndSettle();

    expect(find.text(AppConstants.tagline), findsWidgets);
    expect(find.text('More'), findsOneWidget);
  });

  testWidgets('Mobile viewport renders 5-tab bottom navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: ShilpHubApp()));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Market'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });

  testWidgets('Navigation to Post Job form validates required fields', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: ShilpHubApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Post a Job').first);
    await tester.pumpAndSettle();

    expect(find.text('Post a Job'), findsOneWidget);
    final submitBtn = find.text('Validate & Preview Submission');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    expect(find.text('Job title is required.'), findsOneWidget);
  });

  test('UserRole enum maps consistently to DB snake_case values', () {
    expect(UserRole.contractor.dbValue, 'contractor');
    expect(UserRole.worker.dbValue, 'worker');
    expect(UserRole.supplier.dbValue, 'supplier');
    expect(UserRole.equipmentOwner.dbValue, 'equipment_owner');
    expect(UserRole.fromDb('equipment_owner'), UserRole.equipmentOwner);
  });

  test('Shared validators handle email, phone, password, and numbers', () {
    expect(Validators.email('bad-email'), isNotNull);
    expect(Validators.email('test@example.com'), isNull);
    expect(Validators.phone('12345'), isNotNull);
    expect(Validators.phone('+91 98200 12345'), isNull);
    expect(Validators.password('short'), isNotNull);
    expect(Validators.password('StrongPass1'), isNull);
    expect(Validators.confirmPassword('a', 'b'), isNotNull);
    expect(Validators.positiveNumber('0'), isNotNull);
    expect(Validators.positiveInt('5'), isNull);
  });
}
