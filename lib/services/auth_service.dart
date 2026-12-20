import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/models/profile_model.dart';

/// Event emitted when authentication state changes.
enum AuthEventKind {
  initialSession,
  signedIn,
  signedOut,
  tokenRefreshed,
  userUpdated,
  passwordRecovery,
}

@immutable
class AuthChangeSignal {
  const AuthChangeSignal({required this.kind, this.userId, this.email});

  final AuthEventKind kind;
  final String? userId;
  final String? email;
}

@immutable
class AuthSessionUser {
  const AuthSessionUser({
    required this.id,
    required this.email,
    this.emailConfirmedAt,
  });

  final String id;
  final String email;
  final DateTime? emailConfirmedAt;

  bool get isEmailConfirmed => emailConfirmedAt != null;
}

@immutable
class SignUpResult {
  const SignUpResult({
    required this.userId,
    required this.email,
    required this.requiresEmailConfirmation,
    this.profile,
  });

  final String userId;
  final String email;
  final bool requiresEmailConfirmation;
  final ProfileModel? profile;
}

@immutable
class ProfileUpdateInput {
  const ProfileUpdateInput({
    required this.fullName,
    required this.phoneNumber,
    required this.location,
    this.companyName,
    this.bio,
  });

  final String fullName;
  final String phoneNumber;
  final String location;
  final String? companyName;
  final String? bio;

  /// Explicitly whitelisted user-editable columns matching migration 008 grants.
  /// Never includes `id`, `email`, `role`, `is_verified`, `account_status`,
  /// `archived_at`, or derived `geo_point`/`approx_*` columns.
  Map<String, dynamic> toAllowedDbMap() => {
    'full_name': fullName.trim(),
    'phone_number': phoneNumber.trim(),
    'location': location.trim(),
    'company_name': (companyName?.trim().isEmpty ?? true)
        ? null
        : companyName!.trim(),
    'bio': (bio?.trim().isEmpty ?? true) ? null : bio!.trim(),
  };
}

class AuthServiceException implements Exception {
  const AuthServiceException(this.message, {this.code});

  final String message;
  final String? code;

  bool get isEmailNotConfirmed =>
      code == 'email_not_confirmed' ||
      message.toLowerCase().contains('email not confirmed');

  @override
  String toString() => message;
}

/// Shared authentication & profile contract for Flutter Web and Android.
abstract interface class AuthService {
  bool get isConfigured;

  AuthSessionUser? get currentUser;

  Stream<AuthChangeSignal> get onAuthStateChanged;

  Future<SignUpResult> signUp({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required String location,
    required UserRole role,
  });

  Future<ProfileModel> signIn({
    required String email,
    required String password,
  });

  Future<void> signOut();

  Future<void> resendVerificationEmail(String email);

  Future<void> sendPasswordResetEmail(String email);

  Future<void> updatePassword(String newPassword);

  Future<ProfileModel> fetchProfileAndRoles(String userId, {String? email});

  Future<ProfileModel> updateProfile({
    required String userId,
    required ProfileUpdateInput input,
  });
}

/// Production/staging implementation backed by a single shared Supabase client.
class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._client);

  final SupabaseClient _client;

  @override
  bool get isConfigured => true;

  @override
  AuthSessionUser? get currentUser {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    return _mapUser(user);
  }

  @override
  Stream<AuthChangeSignal> get onAuthStateChanged {
    return _client.auth.onAuthStateChange.map((event) {
      final kind = switch (event.event) {
        AuthChangeEvent.initialSession => AuthEventKind.initialSession,
        AuthChangeEvent.signedIn => AuthEventKind.signedIn,
        AuthChangeEvent.signedOut => AuthEventKind.signedOut,
        AuthChangeEvent.tokenRefreshed => AuthEventKind.tokenRefreshed,
        AuthChangeEvent.userUpdated => AuthEventKind.userUpdated,
        AuthChangeEvent.passwordRecovery => AuthEventKind.passwordRecovery,
        _ => AuthEventKind.tokenRefreshed,
      };
      final user = event.session?.user;
      return AuthChangeSignal(kind: kind, userId: user?.id, email: user?.email);
    });
  }

  String? get _webRedirectUrl {
    if (!kIsWeb) return null;
    return Uri.base.origin;
  }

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
        'Public registration is restricted to Contractor, Worker, Supplier, and Equipment Owner accounts.',
        code: 'forbidden_role',
      );
    }

    try {
      final response = await _client.auth.signUp(
        email: email.trim(),
        password: password,
        emailRedirectTo: _webRedirectUrl,
        // Exact metadata keys consumed by PostgreSQL `handle_new_auth_user()`.
        // Profile and `user_roles` rows are created atomically by that trigger.
        data: {
          'full_name': fullName.trim(),
          'phone_number': phoneNumber.trim(),
          'location': location.trim(),
          'role': role.dbValue,
        },
      );

      final user = response.user;
      if (user == null) {
        throw const AuthServiceException(
          'Registration did not return a user account. Please try again.',
        );
      }

      // Supabase returns `session == null` when email confirmation is required.
      if (response.session == null) {
        return SignUpResult(
          userId: user.id,
          email: user.email ?? email.trim(),
          requiresEmailConfirmation: true,
        );
      }

      final profile = await fetchProfileAndRoles(
        user.id,
        email: user.email ?? email.trim(),
      );
      return SignUpResult(
        userId: user.id,
        email: user.email ?? email.trim(),
        requiresEmailConfirmation: false,
        profile: profile,
      );
    } on AuthException catch (error) {
      throw _mapAuthException(error);
    } on PostgrestException catch (error) {
      throw _mapPostgrestException(error);
    } catch (error) {
      if (error is AuthServiceException) rethrow;
      throw AuthServiceException('Unable to complete registration: $error');
    }
  }

  @override
  Future<ProfileModel> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      final user = response.user;
      if (user == null || response.session == null) {
        throw const AuthServiceException(
          'Sign in failed. Please verify your credentials and try again.',
        );
      }

      return await fetchProfileAndRoles(
        user.id,
        email: user.email ?? email.trim(),
      );
    } on AuthException catch (error) {
      throw _mapAuthException(error);
    } on PostgrestException catch (error) {
      throw _mapPostgrestException(error);
    } catch (error) {
      if (error is AuthServiceException) rethrow;
      throw AuthServiceException('Unable to sign in: $error');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } on AuthException catch (error) {
      throw _mapAuthException(error);
    } catch (error) {
      throw AuthServiceException('Unable to sign out: $error');
    }
  }

  @override
  Future<void> resendVerificationEmail(String email) async {
    try {
      await _client.auth.resend(
        type: OtpType.signup,
        email: email.trim(),
        emailRedirectTo: _webRedirectUrl,
      );
    } on AuthException catch (error) {
      throw _mapAuthException(error);
    } catch (error) {
      throw AuthServiceException('Unable to resend verification email: $error');
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: _webRedirectUrl,
      );
    } on AuthException catch (error) {
      throw _mapAuthException(error);
    } catch (error) {
      throw AuthServiceException('Unable to send password reset email: $error');
    }
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
    } on AuthException catch (error) {
      throw _mapAuthException(error);
    } catch (error) {
      throw AuthServiceException('Unable to update password: $error');
    }
  }

  @override
  Future<ProfileModel> fetchProfileAndRoles(
    String userId, {
    String? email,
  }) async {
    try {
      Map<String, dynamic>? profileRow = await _selectProfileRow(userId);
      // Guard briefly in case a freshly-signed-up session queries before the
      // signup trigger transaction finishes committing in a pooled replica.
      if (profileRow == null) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        profileRow = await _selectProfileRow(userId);
      }

      if (profileRow == null) {
        throw const AuthServiceException(
          'Your profile record was not found in the database. '
          'Verify the signup trigger on shilphub-staging.',
          code: 'profile_missing',
        );
      }

      // Authoritative roles MUST come from `public.user_roles`, never metadata.
      final roleResponse = await _client
          .from('user_roles')
          .select('role')
          .eq('user_id', userId);

      final roleRows = (roleResponse as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);

      return ProfileModel.fromSupabase(
        profileJson: profileRow,
        roleRows: roleRows,
        fallbackEmail: email ?? _client.auth.currentUser?.email,
      );
    } on PostgrestException catch (error) {
      throw _mapPostgrestException(error);
    } catch (error) {
      if (error is AuthServiceException) rethrow;
      throw AuthServiceException('Unable to load user profile: $error');
    }
  }

  Future<Map<String, dynamic>?> _selectProfileRow(String userId) async {
    return _client
        .from('profiles')
        .select(
          'id, full_name, email, phone_number, location, company_name, bio, '
          'avatar_url, is_verified, account_status, latitude, longitude, '
          'created_at',
        )
        .eq('id', userId)
        .maybeSingle();
  }

  @override
  Future<ProfileModel> updateProfile({
    required String userId,
    required ProfileUpdateInput input,
  }) async {
    try {
      final updatedRow = await _client
          .from('profiles')
          .update(input.toAllowedDbMap())
          .eq('id', userId)
          .select(
            'id, full_name, email, phone_number, location, company_name, bio, '
            'avatar_url, is_verified, account_status, latitude, longitude, '
            'created_at',
          )
          .maybeSingle();

      if (updatedRow == null) {
        throw const AuthServiceException(
          'Profile update was rejected. Your account may be suspended or inactive.',
          code: 'update_rejected',
        );
      }

      final roleResponse = await _client
          .from('user_roles')
          .select('role')
          .eq('user_id', userId);

      final roleRows = (roleResponse as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);

      return ProfileModel.fromSupabase(
        profileJson: updatedRow,
        roleRows: roleRows,
        fallbackEmail: _client.auth.currentUser?.email,
      );
    } on PostgrestException catch (error) {
      throw _mapPostgrestException(error);
    } catch (error) {
      if (error is AuthServiceException) rethrow;
      throw AuthServiceException('Unable to update profile: $error');
    }
  }

  AuthSessionUser _mapUser(User user) {
    return AuthSessionUser(
      id: user.id,
      email: user.email ?? '',
      emailConfirmedAt: user.emailConfirmedAt != null
          ? DateTime.tryParse(user.emailConfirmedAt!)
          : null,
    );
  }

  AuthServiceException _mapAuthException(AuthException error) {
    final msg = error.message;
    final lower = msg.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return const AuthServiceException(
        'Incorrect email or password. Please try again.',
        code: 'invalid_credentials',
      );
    }
    if (lower.contains('email not confirmed')) {
      return const AuthServiceException(
        'Please verify your email address before signing in.',
        code: 'email_not_confirmed',
      );
    }
    if (lower.contains('user already registered') ||
        lower.contains('already exists')) {
      return const AuthServiceException(
        'An account with this email already exists. Try signing in instead.',
        code: 'user_already_exists',
      );
    }
    if (lower.contains('rate limit') || lower.contains('too many requests')) {
      return const AuthServiceException(
        'Too many attempts. Please wait a moment and try again.',
        code: 'rate_limit',
      );
    }
    return AuthServiceException(msg, code: error.statusCode);
  }

  AuthServiceException _mapPostgrestException(PostgrestException error) {
    if (error.code == '42501') {
      return const AuthServiceException(
        'Permission denied by database security policy.',
        code: '42501',
      );
    }
    return AuthServiceException(error.message, code: error.code);
  }
}

/// Safe fallback when Supabase credentials are not supplied (offline UI mode).
class UnconfiguredAuthService implements AuthService {
  const UnconfiguredAuthService();

  static const _err = AuthServiceException(
    'Supabase is not configured. Launch with --dart-define-from-file=config/env.staging.json.',
    code: 'not_configured',
  );

  @override
  bool get isConfigured => false;

  @override
  AuthSessionUser? get currentUser => null;

  @override
  Stream<AuthChangeSignal> get onAuthStateChanged => const Stream.empty();

  @override
  Future<ProfileModel> fetchProfileAndRoles(String userId, {String? email}) =>
      throw _err;

  @override
  Future<void> resendVerificationEmail(String email) => throw _err;

  @override
  Future<void> sendPasswordResetEmail(String email) => throw _err;

  @override
  Future<ProfileModel> signIn({
    required String email,
    required String password,
  }) => throw _err;

  @override
  Future<void> signOut() async {}

  @override
  Future<SignUpResult> signUp({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required String location,
    required UserRole role,
  }) => throw _err;

  @override
  Future<void> updatePassword(String newPassword) => throw _err;

  @override
  Future<ProfileModel> updateProfile({
    required String userId,
    required ProfileUpdateInput input,
  }) => throw _err;
}
