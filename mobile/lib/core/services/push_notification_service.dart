import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Layanan push notification untuk UMKM Sight.
///
/// Tanggung jawab:
/// 1. Inisialisasi Firebase & FCM saat aplikasi mulai.
/// 2. Mengambil FCM token dan menyimpannya ke tabel `device_tokens` di Supabase.
/// 3. Menangani notifikasi yang datang saat aplikasi di foreground / background.
/// 4. Menampilkan notifikasi lokal dengan suara dan getaran (seperti WhatsApp).
class PushNotificationService {
  PushNotificationService._();
  static final PushNotificationService instance =
      PushNotificationService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  static const String _channelId = 'umkm_sight_channel';
  static const String _channelName = 'UMKM Sight Notifikasi';

  Future<void> init() async {
    if (_initialized) return;

    await Firebase.initializeApp();

    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    final token = await _messaging.getToken();
    if (token != null && kDebugMode) {
      debugPrint('FCM Token: $token');
    }

    await _saveFcmTokenToSupabase(token);

    _messaging.onTokenRefresh.listen((newToken) async {
      await _saveFcmTokenToSupabase(newToken);
    });

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      _showLocalNotification(message);
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('Notifikasi dibuka: ${message.notification?.title}');
    });

    final initialMessage =
        await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      debugPrint('Notifikasi awal: ${initialMessage.notification?.title}');
    }

    await _initLocalNotifications();

    _initialized = true;
  }

  Future<void> _initLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const settings = InitializationSettings(android: androidSettings);
    await _localNotifications.initialize(
      settings,
      onDidReceiveNotificationResponse: (details) {
        debugPrint('Notifikasi diklik: ${details.payload}');
      },
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(
          AndroidNotificationChannel(
            _channelId,
            _channelName,
            importance: Importance.high,
            playSound: true,
            enableVibration: true,
            vibrationPattern: Int64List.fromList([0, 500, 500, 500]),
          ),
        );
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    final androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Notifikasi stok dan prediksi habis',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 500, 500, 500]),
    );
    final details = NotificationDetails(android: androidDetails);

    await _localNotifications.show(
      notification.hashCode,
      notification.title,
      notification.body,
      details,
      payload: message.data['product_id'],
    );
  }

  Future<void> _saveFcmTokenToSupabase(String? token) async {
    if (token == null || token.isEmpty) return;

    final authUser = Supabase.instance.client.auth.currentUser;
    if (authUser == null) return;

    try {
      await Supabase.instance.client.from('device_tokens').upsert(
        {'fcm_token': token, 'platform': 'android'},
        onConflict: 'fcm_token',
      );
    } catch (e) {
      debugPrint('Gagal menyimpan FCM token ke Supabase: $e');
    }
  }

  Future<void> removeFcmToken() async {
    final authUser = Supabase.instance.client.auth.currentUser;
    if (authUser == null) return;

    try {
      await Supabase.instance.client
          .from('device_tokens')
          .delete()
          .eq('user_id', authUser.id);
    } catch (e) {
      debugPrint('Gagal menghapus FCM token: $e');
    }
  }
}
