import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:umkm_sight/core/storage/session_storage.dart';
import 'package:umkm_sight/features/auth/data/models/store_model.dart';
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

    final authenticated = authBloc.stream.firstWhere(
      (state) => state.status == AuthStatus.authenticated,
    );
    authBloc.add(const AuthLoginRequested(
        email: 'user@example.com', password: 'secret'));
    await authenticated;
  });

  tearDown(() => authBloc.close());

  test('shows loading and updates the authenticated user after success',
      () async {
    final updateCompleter = Completer<String>();
    authRepository.updateCompleter = updateCompleter;
    final loading = authBloc.stream.firstWhere(
      (state) => state.profileUpdateStatus == ProfileUpdateStatus.loading,
    );
    final updated = authBloc.stream.firstWhere(
      (state) => state.profileUpdateStatus == ProfileUpdateStatus.success,
    );
    authBloc.add(const AuthProfileNameUpdateRequested(name: 'Nama Baru'));

    final loadingState = await loading;
    expect(loadingState.user?.name, 'Nama Awal');
    updateCompleter.complete('Nama Baru');
    final state = await updated;

    expect(authRepository.updatedName, 'Nama Baru');
    expect(state.status, AuthStatus.authenticated);
    expect(state.user?.name, 'Nama Baru');
  });

  test('keeps the existing user and reports failure when saving fails',
      () async {
    authRepository.failure = const AuthFailure('Gagal menyimpan nama.');
    final failed = authBloc.stream.firstWhere(
      (state) => state.profileUpdateStatus == ProfileUpdateStatus.failure,
    );
    authBloc.add(const AuthProfileNameUpdateRequested(name: 'Nama Baru'));

    final state = await failed;

    expect(state.status, AuthStatus.authenticated);
    expect(state.user?.name, 'Nama Awal');
    expect(state.profileUpdateError, 'Gagal menyimpan nama.');
  });

  test('keeps the current email while Supabase confirmation is pending',
      () async {
    authRepository.emailResult = const EmailUpdateResult(
      email: 'user@example.com',
      pendingEmail: 'new@example.com',
    );
    final updated = authBloc.stream.firstWhere(
      (state) => state.profileUpdateStatus == ProfileUpdateStatus.success,
    );
    authBloc.add(const AuthEmailUpdateRequested(email: 'new@example.com'));

    final state = await updated;

    expect(state.user?.email, 'user@example.com');
    expect(state.user?.pendingEmail, 'new@example.com');
    expect(state.profileUpdateMessage, contains('konfirmasi'));
  });

  test('updates store details in the authenticated user state', () async {
    authRepository.storeResult = const StoreModel(
      id: 'store-id',
      storeName: 'Toko Baru',
      category: 'Kuliner',
      address: 'Jalan Baru',
      phone: '08123456789',
    );
    final updated = authBloc.stream.firstWhere(
      (state) => state.profileUpdateStatus == ProfileUpdateStatus.success,
    );
    authBloc.add(const AuthStoreUpdateRequested(
      storeName: 'Toko Baru',
      category: 'Kuliner',
      address: 'Jalan Baru',
      phone: '08123456789',
    ));

    final state = await updated;

    expect(state.user?.store?.storeName, 'Toko Baru');
    expect(state.user?.store?.category, 'Kuliner');
    expect(state.user?.store?.phone, '08123456789');
  });

  test('updates profile photo path and public URL in the user state', () async {
    authRepository.photoResult = const ProfilePhotoUpdateResult(
      path: 'user-id/profile.jpg',
      url:
          'https://example.supabase.co/storage/v1/object/public/profile-photos/user-id/profile.jpg',
    );
    final updated = authBloc.stream.firstWhere(
      (state) => state.profileUpdateStatus == ProfileUpdateStatus.success,
    );
    authBloc.add(
      AuthProfilePhotoUpdateRequested(image: XFile('profile.jpg')),
    );

    final state = await updated;

    expect(state.user?.avatarPath, 'user-id/profile.jpg');
    expect(state.user?.avatarUrl, contains('/profile-photos/'));
  });
}

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository({
    required super.client,
    required super.sessionStorage,
  });

  static const _user = UserModel(
    id: 'user-id',
    name: 'Nama Awal',
    email: 'user@example.com',
    role: 'OWNER',
  );

  String? updatedName;
  AuthFailure? failure;
  Completer<String>? updateCompleter;
  EmailUpdateResult? emailResult;
  StoreModel? storeResult;
  ProfilePhotoUpdateResult? photoResult;

  @override
  Future<UserModel> login({
    required String email,
    required String password,
  }) async =>
      _user;

  @override
  Future<String> updateProfileName(String name) async {
    if (failure != null) throw failure!;
    updatedName = name;
    final completer = updateCompleter;
    if (completer != null) return completer.future;
    return name.trim();
  }

  @override
  Future<EmailUpdateResult> updateEmail(String email) async =>
      emailResult ?? EmailUpdateResult(email: email);

  @override
  Future<StoreModel> updateStore({
    required String storeName,
    required String category,
    required String address,
    required String phone,
  }) async =>
      storeResult ??
      StoreModel(
        id: 'store-id',
        storeName: storeName,
        category: category,
        address: address,
        phone: phone,
      );

  @override
  Future<ProfilePhotoUpdateResult> updateProfilePhoto(XFile image) async =>
      photoResult ??
      const ProfilePhotoUpdateResult(
        path: 'user-id/profile.jpg',
        url: 'https://example.supabase.co/profile.jpg',
      );
}
