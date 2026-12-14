part of 'auth_bloc.dart';

sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

/// Dikirim saat aplikasi dibuka untuk memeriksa token sesi.
final class AuthSessionChecked extends AuthEvent {
  const AuthSessionChecked();
}

final class AuthLoginRequested extends AuthEvent {
  const AuthLoginRequested({required this.email, required this.password});

  final String email;
  final String password;

  @override
  List<Object?> get props => [email, password];
}

final class AuthGoogleSignInRequested extends AuthEvent {
  const AuthGoogleSignInRequested();
}

final class AuthRegisterRequested extends AuthEvent {
  const AuthRegisterRequested({
    required this.name,
    required this.storeName,
    required this.email,
    required this.password,
  });

  final String name;
  final String storeName;
  final String email;
  final String password;

  @override
  List<Object?> get props => [name, storeName, email, password];
}

final class AuthProfileNameUpdateRequested extends AuthEvent {
  const AuthProfileNameUpdateRequested({required this.name});

  final String name;

  @override
  List<Object?> get props => [name];
}

final class AuthEmailUpdateRequested extends AuthEvent {
  const AuthEmailUpdateRequested({required this.email});

  final String email;

  @override
  List<Object?> get props => [email];
}

final class AuthStoreUpdateRequested extends AuthEvent {
  const AuthStoreUpdateRequested({
    required this.storeName,
    required this.category,
    required this.address,
    required this.phone,
  });

  final String storeName;
  final String category;
  final String address;
  final String phone;

  @override
  List<Object?> get props => [storeName, category, address, phone];
}

final class AuthProfilePhotoUpdateRequested extends AuthEvent {
  const AuthProfilePhotoUpdateRequested({required this.image});

  final XFile image;

  @override
  List<Object?> get props => [image];
}

final class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested();
}

/// Dikirim setelah profil/toko berhasil diubah agar AuthBloc
/// menyimpan data terbaru ke state (dan session cache).
final class AuthProfileUpdated extends AuthEvent {
  const AuthProfileUpdated({required this.user});
  final UserModel user;

  @override
  List<Object?> get props => [user];
}
