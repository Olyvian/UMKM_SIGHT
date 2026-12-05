import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/notification_item.dart';

class NotificationFailure implements Exception {
  const NotificationFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

enum NotificationFilter { all, unread }

class NotificationRepository {
  NotificationRepository({required SupabaseClient client}) : _client = client;

  final SupabaseClient _client;
  final ValueNotifier<int> unreadCountNotifier = ValueNotifier<int>(0);

  static const _columns =
      'id, type, title, message, is_read, sent_at, read_at, product_id, '
      'products(name, unit, current_stock, reorder_threshold)';

  Future<List<NotificationItem>> fetchNotifications({
    NotificationFilter filter = NotificationFilter.all,
    int limit = 100,
  }) async {
    try {
      var query = _client.from('notifications').select(_columns);
      if (filter == NotificationFilter.unread) {
        query = query.eq('is_read', false);
      }
      final rows = await query.order('sent_at', ascending: false).limit(limit);
      return rows.map(NotificationItem.fromJson).toList();
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal memuat notifikasi.');
    } on FormatException catch (error) {
      throw NotificationFailure('Data notifikasi tidak sesuai: ${error.message}');
    }
  }

  Future<int> fetchUnreadCount() async {
    try {
      final rows =
          await _client.from('notifications').select('id').eq('is_read', false);
      final count = (rows as List).length;
      unreadCountNotifier.value = count;
      return count;
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal menghitung notifikasi.');
    }
  }

  Future<void> markAsRead(String id) async {
    try {
      await _client.from('notifications').update({
        'is_read': true,
        'read_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', id);
      await fetchUnreadCount();
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal menandai notifikasi.');
    }
  }

  Future<void> markAllAsRead() async {
    try {
      await _client.from('notifications').update({
        'is_read': true,
        'read_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('is_read', false);
      unreadCountNotifier.value = 0;
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal menandai semua notifikasi.');
    }
  }

  NotificationFailure _failure(PostgrestException error, String fallback) {
    if (const {'42P01', '42883', 'PGRST202', 'PGRST205'}.contains(error.code)) {
      return const NotificationFailure(
        'Tabel notifikasi belum tersedia. Jalankan schema.sql di Supabase SQL Editor.',
      );
    }
    if (error.code == '42501') {
      return const NotificationFailure(
        'Akses ditolak. Pastikan policy RLS notifikasi sudah aktif.',
      );
    }
    return NotificationFailure('$fallback ${error.message}');
  }
}
