import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/app.dart';
import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/routing/app_router.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/models/profile_model.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this._initial);

  final AppAuthState _initial;

  @override
  AppAuthState build() => _initial;

  void emit(AppAuthState next) => state = next;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const adminProfile = ProfileModel(
    id: 'u-admin',
    fullName: 'Super Admin',
    email: 'admin@example.com',
    phoneNumber: '',
    location: 'Pune',
    role: UserRole.superAdmin,
    roles: [UserRole.contractor, UserRole.superAdmin],
    accountStatus: AccountStatus.active,
  );

  const suspendedAdminProfile = ProfileModel(
    id: 'u-admin-susp',
    fullName: 'Suspended Admin',
    email: 'admin.susp@example.com',
    phoneNumber: '',
    location: 'Pune',
    role: UserRole.superAdmin,
    roles: [UserRole.contractor, UserRole.superAdmin],
    accountStatus: AccountStatus.suspended,
  );

  const contractorProfile = ProfileModel(
    id: 'u-contractor',
    fullName: 'Normal Contractor',
    email: 'contractor@example.com',
    phoneNumber: '',
    location: 'Pune',
    role: UserRole.contractor,
    roles: [UserRole.contractor],
    accountStatus: AccountStatus.active,
  );

  testWidgets('Cold /admin load holds spinner while loading, then allows active super_admin', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late _TestAuthNotifier notifier;
    final container = ProviderContainer(
      overrides: [
        isLiveMarketplaceProvider.overrideWithValue(true),
        authStateProvider.overrideWith(() {
          notifier = _TestAuthNotifier(
            const AppAuthState(status: AuthStatus.loading),
          );
          return notifier;
        }),
        isAdminAuthorizedProvider.overrideWith((ref) {
          return ref.watch(authStateProvider).isActiveSuperAdmin;
        }),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ShilpHubApp(),
      ),
    );
    container.read(appRouterProvider).go(RoutePaths.admin);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // Must NOT redirect to access-denied and must NOT show admin dashboard yet.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Access Restricted'), findsNothing);

    // Delayed profile + role hydration completes for active super_admin.
    notifier.emit(
      const AppAuthState(
        status: AuthStatus.authenticated,
        profile: adminProfile,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Access Restricted'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(
      container
          .read(appRouterProvider)
          .routerDelegate
          .currentConfiguration
          .uri
          .path,
      RoutePaths.admin,
    );

    // Logout from protected route redirects immediately to access-denied.
    notifier.emit(const AppAuthState(status: AuthStatus.unauthenticated));
    await tester.pumpAndSettle();
    expect(find.text('Access Restricted'), findsOneWidget);
  });

  testWidgets('Cold /admin load redirects non-admin, suspended admin, and anon after loading', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final finalState in const [
      AppAuthState(status: AuthStatus.authenticated, profile: contractorProfile),
      AppAuthState(
        status: AuthStatus.authenticated,
        profile: suspendedAdminProfile,
      ),
      AppAuthState(status: AuthStatus.unauthenticated),
    ]) {
      late _TestAuthNotifier notifier;
      final container = ProviderContainer(
        overrides: [
          isLiveMarketplaceProvider.overrideWithValue(true),
          authStateProvider.overrideWith(() {
            notifier = _TestAuthNotifier(
              const AppAuthState(status: AuthStatus.loading),
            );
            return notifier;
          }),
          isAdminAuthorizedProvider.overrideWith((ref) {
            return ref.watch(authStateProvider).isActiveSuperAdmin;
          }),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          key: UniqueKey(),
          container: container,
          child: const ShilpHubApp(),
        ),
      );
      container.read(appRouterProvider).go(RoutePaths.admin);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      notifier.emit(finalState);
      await tester.pumpAndSettle();
      expect(find.text('Access Restricted'), findsOneWidget);
      container.dispose();
    }
  });
}
