import 'package:equatable/equatable.dart';

import 'store_model.dart';

class UserModel extends Equatable {
  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.store,
    this.avatarPath,
    this.avatarUrl,
    this.pendingEmail,
  });

  /// UUID pengguna (sama dengan auth.users.id di Supabase).
  final String id;
  final String name;
  final String email;

  /// "OWNER" atau "ADMIN" (lihat tabel profiles pada supabase/schema.sql).
  final String role;
  final StoreModel? store;
  final String? avatarPath;
  final String? avatarUrl;
  final String? pendingEmail;

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel(
        id: json['id'].toString(),
        name: json['name'] as String,
        email: json['email'] as String,
        role: (json['role'] as String?) ?? 'OWNER',
        store: json['store'] is Map<String, dynamic>
            ? StoreModel.fromJson(json['store'] as Map<String, dynamic>)
            : null,
        avatarPath: json['avatar_path'] as String?,
        avatarUrl: json['avatar_url'] as String?,
        pendingEmail: json['pending_email'] as String?,
      );

  UserModel copyWith({
    String? name,
    String? email,
    String? role,
    StoreModel? store,
    String? avatarPath,
    String? avatarUrl,
    String? pendingEmail,
    bool clearPendingEmail = false,
  }) =>
      UserModel(
        id: id,
        name: name ?? this.name,
        email: email ?? this.email,
        role: role ?? this.role,
        store: store ?? this.store,
        avatarPath: avatarPath ?? this.avatarPath,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        pendingEmail:
            clearPendingEmail ? null : pendingEmail ?? this.pendingEmail,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role,
        'store': store?.toJson(),
        'avatar_path': avatarPath,
        'avatar_url': avatarUrl,
        'pending_email': pendingEmail,
      };

  @override
  List<Object?> get props => [
        id,
        name,
        email,
        role,
        store,
        avatarPath,
        avatarUrl,
        pendingEmail,
      ];
}
