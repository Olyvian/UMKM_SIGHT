import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:umkm_sight/core/storage/session_storage.dart';
import 'package:umkm_sight/features/auth/data/models/user_model.dart';
import 'package:umkm_sight/features/auth/data/repositories/auth_repository.dart';
import 'package:umkm_sight/features/auth/presentation/bloc/auth_bloc.dart';

void main() {
  late AuthBloc authBloc;
  late _FakeAuthRepository authRepository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    authRepository = _FakeAuthRepository(
      client: SupabaseClient(
        'https://example.supabase.co',
        'publishable-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      ),
      sessionStorage: SessionStorage(preferences),
    );
    authBloc = AuthBloc(authRepository: authRepository);
  });

  tearDown(() => authBloc.close());

  test('shows loading and authenticates after successful registration',
      () async {
    final completer = Completer<UserModel>();
    authRepository.registerCompleter = completer;
    final loading = authBloc.stream.firstWhere((state) => state.isSubmitting);
    final registered = authBloc.stream.firstWhere(
      (state) => state.status == AuthStatus.authenticated,
    );

    authBloc.add(_registerEvent);

    expect((await loading).isSubmitting, isTrue);
    completer.complete(_registeredUser);
    final state = await registered;

    expect(state.user, _registeredUser);
    expect(state.isSubmitting, isFalse);
    expect(state.registrationStatus, RegistrationStatus.idle);
    expect(state.errorMessage, isNull);
  });

  test('reports pending email verification as a successful registration',
      () async {
    authRepository.registerError = const AuthEmailVerificationRequired();
    final result = authBloc.stream.firstWhere(
      (state) =>
          state.registrationStatus ==
          RegistrationStatus.awaitingEmailVerification,
    );

    authBloc.add(_registerEvent);

    final state = await result;

    expect(state.status, AuthStatus.unauthenticated);
    expect(state.isSubmitting, isFalse);
    expect(state.errorMessage, isNull);
    expect(state.registrationMessage, contains('Pendaftaran berhasil'));
  });

  test('keeps duplicate email as a registration error', () async {
    authRepository.registerError = const AuthFailure('Email sudah terdaftar.');
    final result = authBloc.stream.firstWhere(
      (state) => state.errorMessage != null,
    );

    authBloc.add(_registerEvent);

    final state = await result;

    expect(state.status, AuthStatus.unauthenticated);
    expect(state.isSubmitting, isFalse);
    expect(state.registrationStatus, RegistrationStatus.idle);
    expect(state.errorMessage, 'Email sudah terdaftar.');
    expect(state.registrationMessage, isNull);
  });

  test('reports a network failure without marking registration successful',
      () async {
    authRepository.registerError = const AuthFailure(
      'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
    );
    final result = authBloc.stream.firstWhere(
      (state) => state.errorMessage != null,
    );

    authBloc.add(_registerEvent);

    final state = await result;

    expect(state.status, AuthStatus.unauthenticated);
    expect(state.isSubmitting, isFalse);
    expect(state.registrationStatus, RegistrationStatus.idle);
    expect(state.registrationMessage, isNull);
    expect(
      state.errorMessage,
      'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
    );
  });
}

const _registerEvent = AuthRegisterRequested(
  name: 'Nama Pengguna',
  storeName: 'Nama Toko',
  email: 'user@example.com',
  password: 'StrongPass123',
);

const _registeredUser = UserModel(
  id: 'user-id',
  name: 'Nama Pengguna',
  email: 'user@example.com',
  role: 'OWNER',
);

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository({
    required super.client,
    required super.sessionStorage,
  });

  Object? registerError;
  Completer<UserModel>? registerCompleter;

  @override
  Future<UserModel> register({
    required String name,
    required String storeName,
    required String email,
    required String password,
  }) async {
    final error = registerError;
    if (error != null) throw error;

    final completer = registerCompleter;
    if (completer != null) return completer.future;
    return _registeredUser;
  }
}
