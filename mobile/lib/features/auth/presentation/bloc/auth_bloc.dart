import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/models/user_model.dart';
import '../../data/repositories/auth_repository.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({required AuthRepository authRepository})
      : _authRepository = authRepository,
        super(const AuthState()) {
    on<AuthSessionChecked>(_onSessionChecked);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthGoogleSignInRequested>(_onGoogleSignInRequested);
    on<AuthRegisterRequested>(_onRegisterRequested);
    on<AuthProfileNameUpdateRequested>(_onProfileNameUpdateRequested);
    on<AuthEmailUpdateRequested>(_onEmailUpdateRequested);
    on<AuthStoreUpdateRequested>(_onStoreUpdateRequested);
    on<AuthProfilePhotoUpdateRequested>(_onProfilePhotoUpdateRequested);
    on<AuthLogoutRequested>(_onLogoutRequested);
    on<AuthProfileUpdated>(_onProfileUpdated);
  }

  final AuthRepository _authRepository;

  static const _unexpectedError = 'Terjadi kesalahan tak terduga. Coba lagi.';

  Future<void> _onSessionChecked(
    AuthSessionChecked event,
    Emitter<AuthState> emit,
  ) async {
    try {
      final user = await _authRepository.restoreSession();
      if (user != null) {
        emit(AuthState(status: AuthStatus.authenticated, user: user));
        return;
      }
    } catch (_) {
      // Sesi tidak dapat dipulihkan: perlakukan sebagai belum login.
    }
    emit(const AuthState(status: AuthStatus.unauthenticated));
  }

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true));
    try {
      final user = await _authRepository.login(
        email: event.email,
        password: event.password,
      );
      emit(AuthState(status: AuthStatus.authenticated, user: user));
    } on AuthFailure catch (e) {
      emit(AuthState(
          status: AuthStatus.unauthenticated, errorMessage: e.message));
    } catch (_) {
      emit(
        const AuthState(
          status: AuthStatus.unauthenticated,
          errorMessage: _unexpectedError,
        ),
      );
    }
  }

  Future<void> _onGoogleSignInRequested(
    AuthGoogleSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true));
    try {
      final user = await _authRepository.signInWithGoogle();
      emit(AuthState(status: AuthStatus.authenticated, user: user));
    } on AuthCancelled {
      emit(const AuthState(status: AuthStatus.unauthenticated));
    } on AuthFailure catch (e) {
      emit(AuthState(
          status: AuthStatus.unauthenticated, errorMessage: e.message));
    } catch (_) {
      emit(
        const AuthState(
          status: AuthStatus.unauthenticated,
          errorMessage: _unexpectedError,
        ),
      );
    }
  }

  Future<void> _onRegisterRequested(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(
      state.copyWith(
        isSubmitting: true,
        registrationStatus: RegistrationStatus.idle,
        registrationMessage: null,
      ),
    );
    try {
      final user = await _authRepository.register(
        name: event.name,
        storeName: event.storeName,
        email: event.email,
        password: event.password,
      );
      emit(AuthState(status: AuthStatus.authenticated, user: user));
    } on AuthEmailVerificationRequired catch (e) {
      emit(
        AuthState(
          status: AuthStatus.unauthenticated,
          registrationStatus: RegistrationStatus.awaitingEmailVerification,
          registrationMessage: e.message,
        ),
      );
    } on AuthFailure catch (e) {
      emit(AuthState(
          status: AuthStatus.unauthenticated, errorMessage: e.message));
    } catch (_) {
      emit(
        const AuthState(
          status: AuthStatus.unauthenticated,
          errorMessage: _unexpectedError,
        ),
      );
    }
  }

  Future<void> _onProfileNameUpdateRequested(
    AuthProfileNameUpdateRequested event,
    Emitter<AuthState> emit,
  ) async {
    final user = state.user;
    if (state.status != AuthStatus.authenticated || user == null) {
      emit(
        state.copyWith(
          profileUpdateStatus: ProfileUpdateStatus.failure,
          profileUpdateError: 'Sesi login berakhir. Silakan masuk kembali.',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        profileUpdateStatus: ProfileUpdateStatus.loading,
        profileUpdateMessage: null,
        profileUpdateError: null,
      ),
    );
    try {
      final savedName = await _authRepository.updateProfileName(event.name);
      if (state.status != AuthStatus.authenticated ||
          state.user?.id != user.id) {
        return;
      }
      emit(
        state.copyWith(
          user: user.copyWith(name: savedName),
          profileUpdateStatus: ProfileUpdateStatus.success,
          profileUpdateMessage: 'Nama berhasil diperbarui.',
          profileUpdateError: null,
        ),
      );
    } on AuthFailure catch (e) {
      if (state.status != AuthStatus.authenticated ||
          state.user?.id != user.id) {
        return;
      }
      emit(
        state.copyWith(
          profileUpdateStatus: ProfileUpdateStatus.failure,
          profileUpdateError: e.message,
        ),
      );
    } catch (_) {
      if (state.status != AuthStatus.authenticated ||
          state.user?.id != user.id) {
        return;
      }
      emit(
        state.copyWith(
          profileUpdateStatus: ProfileUpdateStatus.failure,
          profileUpdateError: _unexpectedError,
        ),
      );
    }
  }

  Future<void> _onEmailUpdateRequested(
    AuthEmailUpdateRequested event,
    Emitter<AuthState> emit,
  ) async {
    final user = state.user;
    if (state.status != AuthStatus.authenticated || user == null) {
      emit(
        state.copyWith(
          profileUpdateStatus: ProfileUpdateStatus.failure,
          profileUpdateError: 'Sesi login berakhir. Silakan masuk kembali.',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        profileUpdateStatus: ProfileUpdateStatus.loading,
        profileUpdateMessage: null,
        profileUpdateError: null,
      ),
    );
    try {
      final result = await _authRepository.updateEmail(event.email);
      if (state.status != AuthStatus.authenticated ||
          state.user?.id != user.id) {
        return;
      }
      emit(
        state.copyWith(
          user: user.copyWith(
            email: result.email,
            pendingEmail: result.pendingEmail,
            clearPendingEmail: result.pendingEmail == null,
          ),
          profileUpdateStatus: ProfileUpdateStatus.success,
          profileUpdateMessage: result.requiresConfirmation
              ? 'Tautan konfirmasi dikirim ke alamat email. Email akun '
                  'berubah setelah konfirmasi selesai.'
              : 'Email berhasil diperbarui.',
          profileUpdateError: null,
        ),
      );
    } on AuthFailure catch (e) {
      _emitProfileUpdateFailure(emit, user, e.message);
    } catch (_) {
      _emitProfileUpdateFailure(emit, user, _unexpectedError);
    }
  }

  Future<void> _onStoreUpdateRequested(
    AuthStoreUpdateRequested event,
    Emitter<AuthState> emit,
  ) async {
    final user = state.user;
    if (state.status != AuthStatus.authenticated || user == null) {
      emit(
        state.copyWith(
          profileUpdateStatus: ProfileUpdateStatus.failure,
          profileUpdateError: 'Sesi login berakhir. Silakan masuk kembali.',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        profileUpdateStatus: ProfileUpdateStatus.loading,
        profileUpdateMessage: null,
        profileUpdateError: null,
      ),
    );
    try {
      final store = await _authRepository.updateStore(
        storeName: event.storeName,
        category: event.category,
        address: event.address,
        phone: event.phone,
      );
      if (state.status != AuthStatus.authenticated ||
          state.user?.id != user.id) {
        return;
      }
      emit(
        state.copyWith(
          user: user.copyWith(store: store),
          profileUpdateStatus: ProfileUpdateStatus.success,
          profileUpdateMessage: 'Informasi toko berhasil diperbarui.',
          profileUpdateError: null,
        ),
      );
    } on AuthFailure catch (e) {
      _emitProfileUpdateFailure(emit, user, e.message);
    } catch (_) {
      _emitProfileUpdateFailure(emit, user, _unexpectedError);
    }
  }

  Future<void> _onProfilePhotoUpdateRequested(
    AuthProfilePhotoUpdateRequested event,
    Emitter<AuthState> emit,
  ) async {
    final user = state.user;
    if (state.status != AuthStatus.authenticated || user == null) {
      emit(
        state.copyWith(
          profileUpdateStatus: ProfileUpdateStatus.failure,
          profileUpdateError: 'Sesi login berakhir. Silakan masuk kembali.',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        profileUpdateStatus: ProfileUpdateStatus.loading,
        profileUpdateMessage: null,
        profileUpdateError: null,
      ),
    );
    try {
      final result = await _authRepository.updateProfilePhoto(event.image);
      if (state.status != AuthStatus.authenticated ||
          state.user?.id != user.id) {
        return;
      }
      emit(
        state.copyWith(
          user: user.copyWith(
            avatarPath: result.path,
            avatarUrl: result.url,
          ),
          profileUpdateStatus: ProfileUpdateStatus.success,
          profileUpdateMessage: result.warningMessage ??
              'Foto profil berhasil diperbarui. Foto ini dapat dilihat publik.',
          profileUpdateError: null,
        ),
      );
    } on AuthFailure catch (e) {
      _emitProfileUpdateFailure(emit, user, e.message);
    } catch (_) {
      _emitProfileUpdateFailure(emit, user, _unexpectedError);
    }
  }

  void _emitProfileUpdateFailure(
    Emitter<AuthState> emit,
    UserModel user,
    String message,
  ) {
    if (state.status != AuthStatus.authenticated || state.user?.id != user.id) {
      return;
    }
    emit(
      state.copyWith(
        profileUpdateStatus: ProfileUpdateStatus.failure,
        profileUpdateMessage: null,
        profileUpdateError: message,
      ),
    );
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await _authRepository.logout();
    emit(const AuthState(status: AuthStatus.unauthenticated));
  }

  void _onProfileUpdated(
    AuthProfileUpdated event,
    Emitter<AuthState> emit,
  ) {
    emit(state.copyWith(
      status: AuthStatus.authenticated,
      user: event.user,
    ));
  }
}
