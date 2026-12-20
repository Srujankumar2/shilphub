import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/models/profile_model.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/services/auth_service.dart';

enum AuthStatus {
  /// Supabase credentials were not supplied at build/run time.
  unconfigured,

  /// Initial check or auth action is in flight.
  loading,

  /// Connected to Supabase, no signed-in session.
  unauthenticated,

  /// Sign-up succeeded, waiting for user to confirm their email link.
  awaitingEmailConfirmation,

  /// Signed in with a verified profile loaded from `public.profiles` +
  /// `public.user_roles`.
  authenticated,
}

@immutable
class AppAuthState {
  const AppAuthState({
    required this.status,
    this.profile,
    this.pendingEmail,
    this.errorMessage,
    this.errorCode,
    this.passwordRecoveryRequested = false,
  });

  final AuthStatus status;
  final ProfileModel? profile;
  final String? pendingEmail;
  final String? errorMessage;
  final String? errorCode;
  final bool passwordRecoveryRequested;

  bool get isLoading => status == AuthStatus.loading;
  bool get isAuthenticated =>
      status == AuthStatus.authenticated && profile != null;
  bool get isEmailNotConfirmedError =>
      errorCode == 'email_not_confirmed' ||
      (errorMessage?.toLowerCase().contains('verify your email') ?? false);

  /// Strict server-backed admin check matching backend `public.is_super_admin()`.
  bool get isActiveSuperAdmin =>
      isAuthenticated && (profile?.isActiveSuperAdmin ?? false);

  AppAuthState copyWith({
    AuthStatus? status,
    ProfileModel? profile,
    bool clearProfile = false,
    String? pendingEmail,
    bool clearPendingEmail = false,
    String? errorMessage,
    String? errorCode,
    bool clearError = false,
    bool? passwordRecoveryRequested,
  }) {
    return AppAuthState(
      status: status ?? this.status,
      profile: clearProfile ? null : (profile ?? this.profile),
      pendingEmail: clearPendingEmail
          ? null
          : (pendingEmail ?? this.pendingEmail),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      passwordRecoveryRequested:
          passwordRecoveryRequested ?? this.passwordRecoveryRequested,
    );
  }
}

/// Centralized post-login role-based navigation shared by Web and Android.
abstract final class RoleNavigation {
  static String homeRouteFor(ProfileModel profile) {
    if (profile.isActiveSuperAdmin) return RoutePaths.admin;
    return switch (profile.role) {
      UserRole.superAdmin => RoutePaths.profile,
      UserRole.contractor => RoutePaths.jobs,
      UserRole.worker => RoutePaths.jobs,
      UserRole.supplier => RoutePaths.materials,
      UserRole.equipmentOwner => RoutePaths.equipment,
    };
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return const UnconfiguredAuthService();
  return SupabaseAuthService(client);
});

class AuthNotifier extends Notifier<AppAuthState> {
  StreamSubscription<AuthChangeSignal>? _subscription;
  bool _manualAuthActionInFlight = false;

  AuthService get _service => ref.read(authServiceProvider);

  @override
  AppAuthState build() {
    final service = ref.watch(authServiceProvider);

    _subscription?.cancel();
    _subscription = null;

    if (!service.isConfigured) {
      return const AppAuthState(status: AuthStatus.unconfigured);
    }

    _subscription = service.onAuthStateChanged.listen(_handleAuthSignal);
    ref.onDispose(() {
      _subscription?.cancel();
      _subscription = null;
    });

    final existingUser = service.currentUser;
    if (existingUser != null) {
      // Hydrate persisted session asynchronously without blocking first frame.
      Future.microtask(
        () =>
            _loadProfileForSession(existingUser.id, email: existingUser.email),
      );
      return const AppAuthState(status: AuthStatus.loading);
    }

    return const AppAuthState(status: AuthStatus.unauthenticated);
  }

  Future<void> _handleAuthSignal(AuthChangeSignal signal) async {
    if (signal.kind == AuthEventKind.signedOut) {
      state = const AppAuthState(status: AuthStatus.unauthenticated);
      return;
    }

    if (signal.kind == AuthEventKind.passwordRecovery) {
      state = state.copyWith(passwordRecoveryRequested: true);
      if (signal.userId != null && state.profile == null) {
        await _loadProfileForSession(signal.userId!, email: signal.email);
      }
      return;
    }

    if (signal.userId != null && !_manualAuthActionInFlight) {
      final shouldFetch =
          state.profile == null ||
          state.profile!.id != signal.userId ||
          signal.kind == AuthEventKind.userUpdated;
      if (shouldFetch) {
        await _loadProfileForSession(signal.userId!, email: signal.email);
      }
    }
  }

  Future<void> _loadProfileForSession(String userId, {String? email}) async {
    try {
      final profile = await _service.fetchProfileAndRoles(userId, email: email);
      state = state.copyWith(
        status: AuthStatus.authenticated,
        profile: profile,
        clearError: true,
        clearPendingEmail: true,
      );
    } on AuthServiceException catch (error) {
      state = AppAuthState(
        status: AuthStatus.unauthenticated,
        errorMessage: error.message,
        errorCode: error.code,
      );
    }
  }

  Future<SignUpResult?> signUp({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required String location,
    required UserRole role,
  }) async {
    _manualAuthActionInFlight = true;
    state = state.copyWith(status: AuthStatus.loading, clearError: true);

    try {
      final result = await _service.signUp(
        fullName: fullName,
        email: email,
        phoneNumber: phoneNumber,
        password: password,
        location: location,
        role: role,
      );

      if (result.requiresEmailConfirmation) {
        state = AppAuthState(
          status: AuthStatus.awaitingEmailConfirmation,
          pendingEmail: result.email,
        );
      } else {
        state = AppAuthState(
          status: AuthStatus.authenticated,
          profile: result.profile,
        );
      }
      return result;
    } on AuthServiceException catch (error) {
      state = AppAuthState(
        status: AuthStatus.unauthenticated,
        errorMessage: error.message,
        errorCode: error.code,
      );
      return null;
    } finally {
      _manualAuthActionInFlight = false;
    }
  }

  Future<ProfileModel?> signIn({
    required String email,
    required String password,
  }) async {
    _manualAuthActionInFlight = true;
    state = state.copyWith(status: AuthStatus.loading, clearError: true);

    try {
      final profile = await _service.signIn(email: email, password: password);
      state = AppAuthState(status: AuthStatus.authenticated, profile: profile);
      return profile;
    } on AuthServiceException catch (error) {
      state = AppAuthState(
        status: AuthStatus.unauthenticated,
        pendingEmail: error.isEmailNotConfirmed ? email.trim() : null,
        errorMessage: error.message,
        errorCode: error.code,
      );
      return null;
    } finally {
      _manualAuthActionInFlight = false;
    }
  }

  Future<void> signOut() async {
    try {
      await _service.signOut();
    } on AuthServiceException catch (error) {
      state = state.copyWith(
        errorMessage: error.message,
        errorCode: error.code,
      );
      return;
    }
    state = AppAuthState(
      status: _service.isConfigured
          ? AuthStatus.unauthenticated
          : AuthStatus.unconfigured,
    );
  }

  Future<String?> resendVerificationEmail(String email) async {
    try {
      await _service.resendVerificationEmail(email);
      return null;
    } on AuthServiceException catch (error) {
      return error.message;
    }
  }

  Future<String?> sendPasswordResetEmail(String email) async {
    try {
      await _service.sendPasswordResetEmail(email);
      return null;
    } on AuthServiceException catch (error) {
      return error.message;
    }
  }

  Future<String?> updatePassword(String newPassword) async {
    try {
      await _service.updatePassword(newPassword);
      state = state.copyWith(passwordRecoveryRequested: false);
      return null;
    } on AuthServiceException catch (error) {
      return error.message;
    }
  }

  void dismissPasswordRecovery() {
    state = state.copyWith(passwordRecoveryRequested: false);
  }

  Future<void> refreshProfile() async {
    final user = _service.currentUser;
    if (user == null) return;
    await _loadProfileForSession(user.id, email: user.email);
  }

  Future<String?> updateProfile(ProfileUpdateInput input) async {
    final current = state.profile;
    if (current == null || !state.isAuthenticated) {
      return 'Sign in to update your profile.';
    }
    if (current.isSuspended) {
      return 'Suspended accounts cannot modify profile details.';
    }
    try {
      final updated = await _service.updateProfile(
        userId: current.id,
        input: input,
      );
      state = state.copyWith(profile: updated, clearError: true);
      return null;
    } on AuthServiceException catch (error) {
      return error.message;
    }
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}

final authStateProvider = NotifierProvider<AuthNotifier, AppAuthState>(
  AuthNotifier.new,
);

/// Returns the live authenticated Supabase profile, or `null` when signed out.
final authenticatedProfileProvider = Provider<ProfileModel?>((ref) {
  final auth = ref.watch(authStateProvider);
  return auth.isAuthenticated ? auth.profile : null;
});
