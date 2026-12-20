import 'dart:async';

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
import 'package:shilphub/services/auth_service.dart';
import 'package:shilphub/services/supabase_service.dart';

class _FakeAuthService implements AuthService {
  _FakeAuthService({this.requireEmailConfirm = false, this.seedProfile});

  final bool requireEmailConfirm;
  final ProfileModel? seedProfile;
  final _controller = StreamController<AuthChangeSignal>.broadcast();

  UserRole? lastSignUpRole;
  Map<String, dynamic>? lastUpdatePayload;
  String? lastResetEmail;
  String? lastResendEmail;
  AuthSessionUser? _current;

  @override
  bool get isConfigured => true;

  @override
  AuthSessionUser? get currentUser => _current;

  @override
  Stream<AuthChangeSignal> get onAuthStateChanged => _controller.stream;

  @override
  Future<SignUpResult> signUp({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required String location,
    required UserRole role,
  }) async {
    if (!role.isPublic || role.isAdmin) {
      throw const AuthServiceException(
        'Public registration cannot assign super_admin.',
        code: 'forbidden_role',
      );
    }
    lastSignUpRole = role;
    if (requireEmailConfirm) {
      return SignUpResult(
        userId: 'usr-new',
        email: email,
        requiresEmailConfirmation: true,
      );
    }
    final profile = ProfileModel(
      id: 'usr-new',
      fullName: fullName,
      email: email,
      phoneNumber: phoneNumber,
      location: location,
      role: role,
      roles: [role],
    );
    _current = AuthSessionUser(
      id: profile.id,
      email: email,
      emailConfirmedAt: DateTime.now(),
    );
    return SignUpResult(
      userId: profile.id,
      email: email,
      requiresEmailConfirmation: false,
      profile: profile,
    );
  }

  @override
  Future<ProfileModel> signIn({
    required String email,
    required String password,
  }) async {
    final p =
        seedProfile ??
        ProfileModel(
          id: 'usr-1',
          fullName: 'Test Contractor',
          email: email,
          phoneNumber: '9876543210',
          location: 'Pune',
          role: UserRole.contractor,
          roles: const [UserRole.contractor],
        );
    _current = AuthSessionUser(
      id: p.id,
      email: p.email,
      emailConfirmedAt: DateTime.now(),
    );
    return p;
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _controller.add(const AuthChangeSignal(kind: AuthEventKind.signedOut));
  }

  @override
  Future<void> resendVerificationEmail(String email) async {
    lastResendEmail = email;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    lastResetEmail = email;
  }

  @override
  Future<void> updatePassword(String newPassword) async {}

  @override
  Future<ProfileModel> fetchProfileAndRoles(
    String userId, {
    String? email,
  }) async {
    return seedProfile ??
        ProfileModel(
          id: userId,
          fullName: 'Loaded User',
          email: email ?? 'u@example.com',
          phoneNumber: '9999999999',
          location: 'Mumbai',
          role: UserRole.supplier,
          roles: const [UserRole.supplier],
        );
  }

  @override
  Future<ProfileModel> updateProfile({
    required String userId,
    required ProfileUpdateInput input,
  }) async {
    lastUpdatePayload = input.toAllowedDbMap();
    return (seedProfile ??
            ProfileModel(
              id: userId,
              fullName: input.fullName,
              email: 'u@example.com',
              phoneNumber: input.phoneNumber,
              location: input.location,
              role: UserRole.contractor,
              roles: const [UserRole.contractor],
            ))
        .copyWith(
          fullName: input.fullName,
          phoneNumber: input.phoneNumber,
          location: input.location,
          companyName: input.companyName,
          bio: input.bio,
        );
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('ProfileModel.fromSupabase uses user_roles as authoritative source', () {
    final activeAdmin = ProfileModel.fromSupabase(
      profileJson: const {
        'id': 'u1',
        'full_name': 'Admin User',
        'email': 'admin@example.com',
        'phone_number': '9999999999',
        'location': 'Pune',
        'role': 'contractor', // intentionally ignored; user_roles is source of truth
        'account_status': 'active',
        'is_verified': true,
      },
      roleRows: const [
        {'role': 'contractor'},
        {'role': 'super_admin'},
      ],
    );

    expect(activeAdmin.role, UserRole.superAdmin);
    expect(activeAdmin.isActiveSuperAdmin, isTrue);
    expect(activeAdmin.isVerified, isTrue);

    final suspendedAdmin = ProfileModel.fromSupabase(
      profileJson: const {
        'id': 'u2',
        'full_name': 'Suspended Admin',
        'email': 'susp@example.com',
        'account_status': 'suspended',
      },
      roleRows: const [
        {'role': 'super_admin'},
      ],
    );

    expect(suspendedAdmin.isSuperAdmin, isTrue);
    expect(suspendedAdmin.isActiveSuperAdmin, isFalse);
  });

  test('ProfileUpdateInput strictly excludes protected server fields', () {
    const input = ProfileUpdateInput(
      fullName: ' Priya ',
      phoneNumber: ' 9876543210 ',
      location: ' Pune ',
      companyName: ' ',
      bio: 'Contractor bio',
    );
    final payload = input.toAllowedDbMap();

    expect(
      payload.keys,
      unorderedEquals([
        'full_name',
        'phone_number',
        'location',
        'company_name',
        'bio',
      ]),
    );
    expect(payload['company_name'], isNull);
    expect(payload.containsKey('role'), isFalse);
    expect(payload.containsKey('email'), isFalse);
    expect(payload.containsKey('is_verified'), isFalse);
    expect(payload.containsKey('account_status'), isFalse);
  });

  test(
    'AuthNotifier supports all 4 public roles and blocks super_admin',
    () async {
      final fake = _FakeAuthService();
      final container = ProviderContainer(
        overrides: [authServiceProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      for (final role in UserRole.publicRoles) {
        final res = await container
            .read(authStateProvider.notifier)
            .signUp(
              fullName: 'Test ${role.label}',
              email: '${role.dbValue}@example.com',
              phoneNumber: '9876543210',
              password: 'StrongPassword1',
              location: 'Pune',
              role: role,
            );
        expect(res, isNotNull);
        expect(res!.profile?.role, role);
        expect(fake.lastSignUpRole, role);
      }

      final blocked = await container
          .read(authStateProvider.notifier)
          .signUp(
            fullName: 'Rogue',
            email: 'rogue@example.com',
            phoneNumber: '9876543210',
            password: 'StrongPassword1',
            location: 'Pune',
            role: UserRole.superAdmin,
          );
      expect(blocked, isNull);
      expect(container.read(authStateProvider).errorCode, 'forbidden_role');
    },
  );

  test(
    'Email confirmation pending state never marks user authenticated',
    () async {
      final fake = _FakeAuthService(requireEmailConfirm: true);
      final container = ProviderContainer(
        overrides: [authServiceProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      final res = await container
          .read(authStateProvider.notifier)
          .signUp(
            fullName: 'Verify User',
            email: 'verify@example.com',
            phoneNumber: '9876543210',
            password: 'StrongPassword1',
            location: 'Pune',
            role: UserRole.worker,
          );

      expect(res?.requiresEmailConfirmation, isTrue);
      final auth = container.read(authStateProvider);
      expect(auth.status, AuthStatus.awaitingEmailConfirmation);
      expect(auth.isAuthenticated, isFalse);
    },
  );

  test(
    'Live backend rejects non-admin & suspended admin from /admin',
    () async {
      const normalUser = ProfileModel(
        id: 'u-normal',
        fullName: 'Normal Contractor',
        email: 'c@example.com',
        phoneNumber: '9876543210',
        location: 'Pune',
        role: UserRole.contractor,
        roles: [UserRole.contractor],
      );
      const suspendedAdmin = ProfileModel(
        id: 'u-susp-admin',
        fullName: 'Susp Admin',
        email: 'sa@example.com',
        phoneNumber: '9876543210',
        location: 'Pune',
        role: UserRole.superAdmin,
        roles: [UserRole.superAdmin],
        accountStatus: AccountStatus.suspended,
      );
      final activeAdmin = suspendedAdmin.copyWith(
        accountStatus: AccountStatus.active,
      );

      final c1 = ProviderContainer(
        overrides: [
          supabaseStateProvider.overrideWithValue(
            const SupabaseState(
              status: SupabaseStatus.connected,
              healthStatusCode: 200,
            ),
          ),
          authServiceProvider.overrideWithValue(
            _FakeAuthService(seedProfile: normalUser),
          ),
        ],
      );
      addTearDown(c1.dispose);
      await c1
          .read(authStateProvider.notifier)
          .signIn(email: 'c@example.com', password: 'Password123');
      expect(c1.read(isAdminAuthorizedProvider), isFalse);

      final c2 = ProviderContainer(
        overrides: [
          supabaseStateProvider.overrideWithValue(
            const SupabaseState(
              status: SupabaseStatus.connected,
              healthStatusCode: 200,
            ),
          ),
          authServiceProvider.overrideWithValue(
            _FakeAuthService(seedProfile: suspendedAdmin),
          ),
        ],
      );
      addTearDown(c2.dispose);
      await c2
          .read(authStateProvider.notifier)
          .signIn(email: 'sa@example.com', password: 'Password123');
      expect(c2.read(isAdminAuthorizedProvider), isFalse);

      final c3 = ProviderContainer(
        overrides: [
          supabaseStateProvider.overrideWithValue(
            const SupabaseState(
              status: SupabaseStatus.connected,
              healthStatusCode: 200,
            ),
          ),
          authServiceProvider.overrideWithValue(
            _FakeAuthService(seedProfile: activeAdmin),
          ),
        ],
      );
      addTearDown(c3.dispose);
      await c3
          .read(authStateProvider.notifier)
          .signIn(email: 'sa@example.com', password: 'Password123');
      expect(c3.read(isAdminAuthorizedProvider), isTrue);
    },
  );

  testWidgets(
    'RegisterScreen shows email confirmation view when session is null',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fake = _FakeAuthService(requireEmailConfirm: true);
      final container = ProviderContainer(
        overrides: [
          supabaseStateProvider.overrideWithValue(
            const SupabaseState(
              status: SupabaseStatus.connected,
              healthStatusCode: 200,
            ),
          ),
          authServiceProvider.overrideWithValue(fake),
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

      container.read(appRouterProvider).go(RoutePaths.register);
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Priya Sharma');
      await tester.enterText(fields.at(1), 'priya@example.com');
      await tester.enterText(fields.at(2), '9876543210');
      await tester.enterText(fields.at(3), 'Pune, Maharashtra');
      await tester.enterText(fields.at(4), 'StrongPass1!');
      await tester.enterText(fields.at(5), 'StrongPass1!');

      final btn = find.text('Create Account');
      await tester.ensureVisible(btn);
      await tester.tap(btn);
      await tester.pumpAndSettle();

      expect(find.text('Confirm Your Email'), findsOneWidget);
      expect(find.textContaining('priya@example.com'), findsOneWidget);
    },
  );
}
