import 'dart:io' show SocketException;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show PlatformException;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../../core/config/supabase_config.dart';
import '../../../../core/services/push_notification_service.dart';
import '../../../../core/storage/session_storage.dart';
import '../models/store_model.dart';
import '../models/user_model.dart';

/// Error yang pesannya aman ditampilkan langsung ke pengguna.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Pengguna membatalkan dialog pemilihan akun (mis. Google Sign-In).
class AuthCancelled implements Exception {
  const AuthCancelled();
}

/// Pendaftaran berhasil, tetapi Supabase mewajibkan verifikasi email dulu
/// sehingga belum ada sesi aktif.
class AuthEmailVerificationRequired extends AuthFailure {
  const AuthEmailVerificationRequired()
      : super(
          'Pendaftaran berhasil. Kami mengirim tautan verifikasi ke email '
          'Anda. Verifikasi dulu, lalu masuk.',
        );
}

class EmailUpdateResult {
  const EmailUpdateResult({required this.email, this.pendingEmail});

  final String email;
  final String? pendingEmail;

  bool get requiresConfirmation => pendingEmail != null;
}

class ProfilePhotoUpdateResult {
  const ProfilePhotoUpdateResult({
    required this.path,
    required this.url,
    this.warningMessage,
  });

  final String path;
  final String url;
  final String? warningMessage;
}

/// Autentikasi lewat Supabase Auth; profil & toko dibaca dari tabel
/// `profiles` dan `stores` (lihat supabase/schema.sql).
class AuthRepository {
  AuthRepository({
    required sb.SupabaseClient client,
    required SessionStorage sessionStorage,
  })  : _client = client,
        _storage = sessionStorage;

  final sb.SupabaseClient _client;
  final SessionStorage _storage;

  sb.GoTrueClient get _auth => _client.auth;

  /// Deep link yang dibuka dari tautan reset kata sandi di email.
  static const passwordRecoveryRedirect = 'umkmsight://reset-password';

  /// True bila perangkat ini sedang memegang sesi pemulihan kata sandi
  /// (dibuat saat tautan reset dari email dibuka).
  bool get hasRecoverySession => _auth.currentSession != null;

  static const _offlineMessage =
      'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
  static const _profilePhotoBucket = 'profile-photos';
  static const _maxProfilePhotoBytes = 5 * 1024 * 1024;

  /// Memulihkan sesi yang disimpan Supabase. Null jika belum login.
  Future<UserModel?> restoreSession() async {
    final authUser = _auth.currentUser;
    if (_auth.currentSession == null || authUser == null) {
      await _storage.clear();
      return null;
    }

    try {
      return await _loadAndCacheProfile(authUser);
    } catch (_) {
      // Profil tidak bisa diambil (mis. offline): pakai cache bila cocok.
      final cached = _storage.getUser();
      if (cached != null && cached['id'] == authUser.id) {
        try {
          return UserModel.fromJson(cached);
        } catch (_) {
          // cache rusak, lanjut ke metadata
        }
      }
      return _fromMetadata(authUser);
    }
  }

  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    try {
      final res = await _auth.signInWithPassword(
        email: email,
        password: password,
      );
      final authUser = res.user ?? res.session?.user;
      if (authUser == null) {
        throw const AuthFailure('Email atau kata sandi salah.');
      }
      await saveFcmToken();
      return await _resolveUser(authUser);
    } catch (e) {
      throw _failure(e, fallback: 'Masuk gagal. Coba lagi.');
    }
  }

  Future<UserModel> signInWithGoogle() async {
    // Di Web (Chrome), gunakan alur OAuth Supabase langsung (redirect browser).
    if (kIsWeb) {
      try {
        await _auth.signInWithOAuth(sb.OAuthProvider.google);
        // Browser akan redirect ke Google lalu kembali ke aplikasi;
        // jangan tampilkan error sambil menunggu redirect.
        throw const AuthCancelled();
      } on AuthCancelled {
        rethrow;
      } catch (e) {
        throw _failure(e, fallback: 'Masuk dengan Google (Web) gagal: $e');
      }
    }

    const webClientId = SupabaseConfig.googleWebClientId;
    if (webClientId.isEmpty) {
      throw const AuthFailure(
        'Google Sign-In belum dikonfigurasi (GOOGLE_WEB_CLIENT_ID kosong).',
      );
    }

    try {
      final googleSignIn = GoogleSignIn(serverClientId: webClientId);
      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        throw const AuthCancelled();
      }
      final googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken;
      final accessToken = googleAuth.accessToken;
      if (idToken == null) {
        throw const AuthFailure(
          'Token Google tidak ditemukan. Pastikan Web Client ID & SHA-1 sudah sesuai.',
        );
      }

      final res = await _auth.signInWithIdToken(
        provider: sb.OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );
      final authUser = res.user ?? res.session?.user;
      if (authUser == null) {
        throw const AuthFailure('Masuk dengan Google gagal. Coba lagi.');
      }

      await saveFcmToken();
      return await _resolveUser(authUser);
    } on AuthCancelled {
      rethrow;
    } on PlatformException catch (e) {
      final detail = e.message ?? e.code;
      if (detail.contains('10:')) {
        throw const AuthFailure(
          'Konfigurasi Google Android belum cocok (Error 10: cek SHA-1 & Package Name).',
        );
      }
      if (detail.contains('12500:')) {
        throw const AuthFailure(
          'Login Google ditolak (Error 12500: cek OAuth Consent Screen / Test Users).',
        );
      }
      throw AuthFailure('Masuk dengan Google gagal ($detail).');
    } catch (e) {
      throw _failure(e, fallback: 'Masuk dengan Google gagal: $e');
    }
  }

  Future<UserModel> register({
    required String name,
    required String storeName,
    required String email,
    required String password,
  }) async {
    try {
      // name & store_name dibaca oleh trigger handle_new_user di database
      // untuk membuat baris profiles dan stores.
      final res = await _auth.signUp(
        email: email,
        password: password,
        data: {'name': name, 'store_name': storeName},
      );

      final authUser = res.user;
      if (authUser == null) {
        throw const AuthFailure('Pendaftaran gagal. Coba lagi.');
      }
      // Email yang sudah terdaftar & terverifikasi: Supabase tidak melempar
      // error (demi privasi), tetapi mengembalikan identities kosong.
      if (authUser.identities != null && authUser.identities!.isEmpty) {
        throw const AuthFailure('Email sudah terdaftar.');
      }
      if (res.session == null) {
        throw const AuthEmailVerificationRequired();
      }
      await saveFcmToken();
      return await _resolveUser(authUser);
    } catch (e) {
      throw _failure(e, fallback: 'Pendaftaran gagal. Coba lagi.');
    }
  }

  Future<String> updateProfileName(String name) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw const AuthFailure('Nama tidak boleh kosong.');
    }

    try {
      final authUser = _auth.currentUser;
      if (authUser == null) {
        throw const AuthFailure('Sesi login berakhir. Silakan masuk kembali.');
      }

      final row = await _client
          .from('profiles')
          .update({'name': normalizedName})
          .eq('id', authUser.id)
          .select('name')
          .maybeSingle();
      if (row == null) {
        throw const AuthFailure(
          'Profil tidak ditemukan atau tidak dapat diakses.',
        );
      }

      final savedName = row['name'] as String;
      final cachedUser = _storage.getUser();
      if (cachedUser != null && cachedUser['id'] == authUser.id) {
        await _storage.saveUser({...cachedUser, 'name': savedName});
      }
      return savedName;
    } catch (e) {
      throw _failure(e, fallback: 'Gagal menyimpan nama. Coba lagi.');
    }
  }

  Future<EmailUpdateResult> updateEmail(String email) async {
    final normalizedEmail = email.trim();
    if (normalizedEmail.isEmpty) {
      throw const AuthFailure('Email tidak boleh kosong.');
    }

    try {
      final authUser = _auth.currentUser;
      if (authUser == null) {
        throw const AuthFailure('Sesi login berakhir. Silakan masuk kembali.');
      }

      final response = await _auth.updateUser(
        sb.UserAttributes(email: normalizedEmail),
      );
      final updatedUser = response.user;
      if (updatedUser == null) {
        throw const AuthFailure('Gagal memperbarui email. Coba lagi.');
      }

      final result = EmailUpdateResult(
        email: updatedUser.email ?? authUser.email ?? normalizedEmail,
        pendingEmail: updatedUser.newEmail,
      );
      await _updateCachedUser(authUser.id, {
        'email': result.email,
        'pending_email': result.pendingEmail,
      });
      return result;
    } catch (e) {
      throw _failure(e, fallback: 'Gagal memperbarui email. Coba lagi.');
    }
  }

  Future<StoreModel> updateStore({
    required String storeName,
    required String category,
    required String address,
    required String phone,
  }) async {
    final normalizedStoreName = storeName.trim();
    final normalizedCategory = category.trim();
    if (normalizedStoreName.isEmpty || normalizedCategory.isEmpty) {
      throw const AuthFailure('Nama toko dan kategori wajib diisi.');
    }

    try {
      final authUser = _auth.currentUser;
      if (authUser == null) {
        throw const AuthFailure('Sesi login berakhir. Silakan masuk kembali.');
      }

      final row = await _client
          .from('stores')
          .update({
            'store_name': normalizedStoreName,
            'category': normalizedCategory,
            'address': address.trim().isEmpty ? null : address.trim(),
            'phone': phone.trim().isEmpty ? null : phone.trim(),
          })
          .eq('user_id', authUser.id)
          .select(
            'id, store_name, category, address, phone, created_at, '
            'notify_low_stock, notify_out_of_stock, notify_weekly_report, '
            'alert_threshold_days',
          )
          .maybeSingle();
      if (row == null) {
        throw const AuthFailure(
          'Informasi toko tidak ditemukan atau tidak dapat diakses.',
        );
      }

      final store = StoreModel.fromJson(row);
      await _updateCachedUser(authUser.id, {'store': store.toJson()});
      return store;
    } catch (e) {
      throw _failure(e, fallback: 'Gagal menyimpan informasi toko. Coba lagi.');
    }
  }

  Future<ProfilePhotoUpdateResult> updateProfilePhoto(XFile image) async {
    final authUser = _auth.currentUser;
    if (authUser == null) {
      throw const AuthFailure('Sesi login berakhir. Silakan masuk kembali.');
    }

    final extension = image.name.split('.').last.toLowerCase();
    final contentType = switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => throw const AuthFailure('Format foto harus JPG, PNG, atau WEBP.'),
    };
    final bytes = await image.readAsBytes();
    if (bytes.isEmpty) {
      throw const AuthFailure('File foto kosong.');
    }
    if (bytes.length > _maxProfilePhotoBytes) {
      throw const AuthFailure('Ukuran foto maksimal 5 MB.');
    }

    final Map<String, dynamic>? profile;
    try {
      profile = await _client
          .from('profiles')
          .select('avatar_path')
          .eq('id', authUser.id)
          .maybeSingle();
    } catch (e) {
      throw _failure(e, fallback: 'Gagal memuat profil. Coba lagi.');
    }
    if (profile == null) {
      throw const AuthFailure(
        'Profil tidak ditemukan atau tidak dapat diakses.',
      );
    }

    final previousPath = profile['avatar_path'] as String?;
    final path =
        '${authUser.id}/profile_${DateTime.now().microsecondsSinceEpoch}.$extension';
    try {
      await _client.storage.from(_profilePhotoBucket).uploadBinary(
            path,
            bytes,
            fileOptions: sb.FileOptions(
              contentType: contentType,
              upsert: false,
            ),
          );
    } on sb.StorageException catch (e) {
      throw AuthFailure('Gagal mengunggah foto profil: ${e.message}');
    }

    final Map<String, dynamic>? updatedProfile;
    try {
      updatedProfile = await _client
          .from('profiles')
          .update({'avatar_path': path})
          .eq('id', authUser.id)
          .select('avatar_path')
          .maybeSingle();
    } catch (e) {
      final cleanupError = await _removeUnreferencedProfilePhoto(path);
      final failure = _failure(e, fallback: 'Gagal menyimpan path foto.');
      if (cleanupError != null) {
        throw AuthFailure(
          '${failure.message} Foto sementara juga gagal dihapus: '
          '$cleanupError',
        );
      }
      throw failure;
    }
    if (updatedProfile == null) {
      final cleanupError = await _removeUnreferencedProfilePhoto(path);
      if (cleanupError != null) {
        throw AuthFailure(
          'Profil tidak dapat diperbarui dan foto sementara gagal dihapus: '
          '$cleanupError',
        );
      }
      throw const AuthFailure(
        'Profil tidak ditemukan atau tidak dapat diakses.',
      );
    }

    final url = _client.storage.from(_profilePhotoBucket).getPublicUrl(path);
    await _updateCachedUser(authUser.id, {
      'avatar_path': path,
      'avatar_url': url,
    });

    String? warningMessage;
    if (previousPath != null && previousPath != path) {
      try {
        await _client.storage.from(_profilePhotoBucket).remove([previousPath]);
      } on sb.StorageException catch (e) {
        warningMessage =
            'Foto baru tersimpan, tetapi foto lama gagal dihapus: ${e.message}';
      }
    }

    return ProfilePhotoUpdateResult(
      path: path,
      url: url,
      warningMessage: warningMessage,
    );
  }

  Future<String?> _removeUnreferencedProfilePhoto(String path) async {
    try {
      await _client.storage.from(_profilePhotoBucket).remove([path]);
      return null;
    } on sb.StorageException catch (e) {
      return e.message;
    }
  }

  Future<void> _updateCachedUser(
    String userId,
    Map<String, dynamic> updates,
  ) async {
    final cachedUser = _storage.getUser();
    if (cachedUser == null || cachedUser['id'] != userId) return;
    await _storage.saveUser({...cachedUser, ...updates});
  }

  Future<void> logout() async {
    try {
      await PushNotificationService.instance.removeFcmToken();
    } catch (_) {}
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    try {
      await _auth.signOut();
    } catch (_) {
      // Server tidak terjangkau: tetap hapus sesi di perangkat ini.
      try {
        await _auth.signOut(scope: sb.SignOutScope.local);
      } catch (_) {}
    }
    await _storage.clear();
  }

  /// Simpan FCM token ke tabel `device_tokens` setelah login/registrasi.
  Future<void> saveFcmToken() async {
    final authUser = _auth.currentUser;
    if (authUser == null) return;

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;

      await _client.from('device_tokens').upsert(
        {'fcm_token': token, 'platform': 'android'},
        onConflict: 'fcm_token',
      );
    } catch (_) {
      // Gagal simpan token: tidak blokir alur login.
    }
  }

  /// Mengirim tautan reset kata sandi ke [email].
  ///
  /// Supabase tidak memberi tahu apakah email terdaftar (mencegah orang
  /// menebak akun), jadi pemanggil harus menampilkan pesan yang sama untuk
  /// semua email.
  Future<void> requestPasswordReset(String email) async {
    try {
      await _auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: passwordRecoveryRedirect,
      );
    } catch (e) {
      throw _failure(e, fallback: 'Gagal mengirim tautan reset. Coba lagi.');
    }
  }

  /// Menyimpan kata sandi baru memakai sesi pemulihan dari tautan email.
  Future<void> updatePassword(String password) async {
    try {
      await _auth.updateUser(sb.UserAttributes(password: password));
    } on sb.AuthSessionMissingException {
      throw const AuthFailure(
        'Tautan reset tidak valid atau sudah kedaluwarsa. '
        'Minta tautan baru dari halaman Lupa kata sandi.',
      );
    } catch (e) {
      throw _failure(e,
          fallback: 'Gagal menyimpan kata sandi baru. Coba lagi.');
    }
  }

  /// Memperbarui kata sandi pengguna yang sedang login (bukan via reset link).
  /// [currentPassword] dipakai untuk re-authentikasi sebelum update.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final authUser = _auth.currentUser;
    if (authUser == null || authUser.email == null) {
      throw const AuthFailure('Sesi tidak ditemukan. Silakan masuk kembali.');
    }
    // Re-autentikasi untuk verifikasi kata sandi lama.
    try {
      await _auth.signInWithPassword(
        email: authUser.email!,
        password: currentPassword,
      );
    } catch (_) {
      throw const AuthFailure('Kata sandi saat ini salah.');
    }
    try {
      await _auth.updateUser(sb.UserAttributes(password: newPassword));
    } catch (e) {
      throw _failure(e, fallback: 'Gagal memperbarui kata sandi. Coba lagi.');
    }
  }

  /// Memperbarui nama dan/atau email profil pengguna yang sedang login.
  Future<({UserModel user, bool emailConfirmationSent})> updateProfile({
    required String name,
    required String email,
  }) async {
    var authUser = _auth.currentUser;
    if (authUser == null) {
      throw const AuthFailure('Sesi tidak ditemukan. Silakan masuk kembali.');
    }
    try {
      // Perbarui nama di tabel profiles.
      await _client
          .from('profiles')
          .update({'name': name.trim()}).eq('id', authUser.id);

      // Perbarui email di Supabase Auth hanya jika berubah.
      final trimmedEmail = email.trim().toLowerCase();
      var emailConfirmationSent = false;
      if (trimmedEmail != (authUser.email ?? '').toLowerCase()) {
        final res =
            await _auth.updateUser(sb.UserAttributes(email: trimmedEmail));
        authUser = res.user ?? authUser;
        emailConfirmationSent =
            (authUser.email ?? '').toLowerCase() != trimmedEmail;
      }

      final updated = await _loadAndCacheProfile(authUser);
      return (user: updated, emailConfirmationSent: emailConfirmationSent);
    } catch (e) {
      throw _failure(e, fallback: 'Gagal memperbarui profil. Coba lagi.');
    }
  }

  /// Memperbarui preferensi notifikasi toko di tabel `stores`.
  Future<UserModel> updateNotificationPreferences({
    required bool notifyLowStock,
    required bool notifyOutOfStock,
    required bool notifyWeeklyReport,
    required int alertThresholdDays,
  }) async {
    final authUser = _auth.currentUser;
    if (authUser == null) {
      throw const AuthFailure('Sesi tidak ditemukan. Silakan masuk kembali.');
    }
    try {
      await _client.from('stores').update({
        'notify_low_stock': notifyLowStock,
        'notify_out_of_stock': notifyOutOfStock,
        'notify_weekly_report': notifyWeeklyReport,
        'alert_threshold_days': alertThresholdDays.clamp(1, 30),
      }).eq('user_id', authUser.id);

      return await _loadAndCacheProfile(authUser);
    } catch (e) {
      throw _failure(e,
          fallback: 'Gagal menyimpan preferensi notifikasi. Coba lagi.');
    }
  }

  /// Mengambil statistik ringkas untuk halaman Profil:
  /// jumlah item aktif (dari view `store_summary`) dan jumlah transaksi bulan ini
  /// (dari tabel `stock_movements` tipe IN/OUT).
  Future<({int activeItems, int monthlyTransactions})>
      fetchProfileStats() async {
    try {
      final now = DateTime.now();
      final monthStart =
          DateTime(now.year, now.month, 1).toUtc().toIso8601String();

      final summaryRow =
          await _client.from('store_summary').select('active_items').single();
      final movementRows = await _client
          .from('stock_movements')
          .select('id')
          .inFilter('movement_type', const ['IN', 'OUT']).gte(
              'created_at', monthStart);

      return (
        activeItems: (summaryRow['active_items'] as num?)?.toInt() ?? 0,
        monthlyTransactions: (movementRows as List).length,
      );
    } catch (_) {
      return (activeItems: 0, monthlyTransactions: 0);
    }
  }

  // ---------------------------------------------------------------------------

  /// Profil dari database; bila gagal, jatuh ke metadata akun.
  Future<UserModel> _resolveUser(sb.User authUser) async {
    try {
      return await _loadAndCacheProfile(authUser);
    } catch (_) {
      return _fromMetadata(authUser);
    }
  }

  Future<UserModel> _loadAndCacheProfile(sb.User authUser) async {
    final row = await _client
        .from('profiles')
        .select(
          'name, role, avatar_path, stores(id, store_name, category, address, phone, created_at, '
          'notify_low_stock, notify_out_of_stock, notify_weekly_report, '
          'alert_threshold_days)',
        )
        .eq('id', authUser.id)
        .single();

    final stores = row['stores'];
    final rawStore =
        stores is List ? (stores.isEmpty ? null : stores.first) : stores;
    final storeMap = rawStore is Map<String, dynamic>
        ? Map<String, dynamic>.from(rawStore)
        : null;

    final metaCategory =
        (authUser.userMetadata?['store_category'] as String?)?.trim();
    final storedCategory = storeMap?['category'];
    if (storeMap != null &&
        (storedCategory is! String || storedCategory.trim().isEmpty) &&
        metaCategory != null &&
        metaCategory.isNotEmpty) {
      storeMap['category'] = metaCategory;
    }

    final user = UserModel.fromJson({
      'id': authUser.id,
      'name': row['name'],
      'email': authUser.email ?? '',
      'role': row['role'] ?? 'OWNER',
      if (storeMap != null) 'store': storeMap,
      'avatar_path': row['avatar_path'],
      'avatar_url': row['avatar_path'] == null
          ? null
          : _client.storage
              .from(_profilePhotoBucket)
              .getPublicUrl(row['avatar_path'] as String),
      'pending_email': authUser.newEmail,
    });
    await _storage.saveUser(user.toJson());
    return user;
  }

  UserModel _fromMetadata(sb.User authUser) {
    final meta = authUser.userMetadata ?? const <String, dynamic>{};
    final name = (meta['name'] as String?)?.trim();
    final storeName = (meta['store_name'] as String?)?.trim();
    final category = (meta['store_category'] as String?)?.trim();
    return UserModel.fromJson({
      'id': authUser.id,
      'name': (name == null || name.isEmpty) ? 'Pemilik Toko' : name,
      'email': authUser.email ?? '',
      'role': 'OWNER',
      'pending_email': authUser.newEmail,
      if (storeName != null && storeName.isNotEmpty)
        'store': {
          'id': '',
          'store_name': storeName,
          if (category != null && category.isNotEmpty) 'category': category,
        },
    });
  }

  /// Mengubah error apa pun menjadi pesan yang ramah pengguna, sehingga
  /// AuthBloc selalu menerima AuthFailure (loading tidak pernah menggantung).
  AuthFailure _failure(Object error, {required String fallback}) {
    if (error is AuthFailure) return error;

    if (error is SocketException || error is sb.AuthRetryableFetchException) {
      return const AuthFailure(_offlineMessage);
    }

    if (error is sb.AuthException) {
      final code = error.code ?? '';
      final message = error.message.toLowerCase();

      if (code == 'invalid_credentials' ||
          message.contains('invalid login credentials')) {
        return const AuthFailure('Email atau kata sandi salah.');
      }
      if (code == 'email_not_confirmed' ||
          message.contains('email not confirmed')) {
        return const AuthFailure(
          'Email belum diverifikasi. Cek kotak masuk Anda.',
        );
      }
      if (code == 'user_already_exists' ||
          code == 'email_exists' ||
          message.contains('already registered')) {
        return const AuthFailure('Email sudah terdaftar.');
      }
      if (code == 'weak_password') {
        return const AuthFailure(
          'Kata sandi terlalu lemah. Gunakan kombinasi yang lebih kuat.',
        );
      }
      if (code.contains('rate_limit') || '${error.statusCode}' == '429') {
        return const AuthFailure(
          'Terlalu banyak percobaan. Coba lagi beberapa saat.',
        );
      }
    }

    return AuthFailure(fallback);
  }
}
