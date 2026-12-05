part of 'auth_bloc.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

enum RegistrationStatus { idle, awaitingEmailVerification }

enum ProfileUpdateStatus { idle, loading, success, failure }

class AuthState extends Equatable {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.isSubmitting = false,
    this.errorMessage,
    this.registrationStatus = RegistrationStatus.idle,
    this.registrationMessage,
    this.profileUpdateStatus = ProfileUpdateStatus.idle,
    this.profileUpdateMessage,
    this.profileUpdateError,
  });

  final AuthStatus status;
  final UserModel? user;
  final bool isSubmitting;
  final String? errorMessage;
  final RegistrationStatus registrationStatus;
  final String? registrationMessage;
  final ProfileUpdateStatus profileUpdateStatus;
  final String? profileUpdateMessage;
  final String? profileUpdateError;

  /// `errorMessage` sengaja tidak dipertahankan: setiap perubahan state
  /// menghapus pesan error sebelumnya kecuali diisi ulang.
  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    bool? isSubmitting,
    String? errorMessage,
    RegistrationStatus? registrationStatus,
    String? registrationMessage,
    ProfileUpdateStatus? profileUpdateStatus,
    String? profileUpdateMessage,
    String? profileUpdateError,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: errorMessage,
      registrationStatus: registrationStatus ?? this.registrationStatus,
      registrationMessage: registrationMessage,
      profileUpdateStatus: profileUpdateStatus ?? this.profileUpdateStatus,
      profileUpdateMessage: profileUpdateMessage,
      profileUpdateError: profileUpdateError,
    );
  }

  @override
  List<Object?> get props => [
        status,
        user,
        isSubmitting,
        errorMessage,
        registrationStatus,
        registrationMessage,
        profileUpdateStatus,
        profileUpdateMessage,
        profileUpdateError,
      ];
}
