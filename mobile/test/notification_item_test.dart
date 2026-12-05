import 'package:flutter_test/flutter_test.dart';
import 'package:umkm_sight/features/notifications/data/models/notification_item.dart';

void main() {
  group('NotificationItem.fromJson', () {
    test('membaca alert restock beserta data produk', () {
      final item = NotificationItem.fromJson(const {
        'id': 'notif-1',
        'type': 'RESTOCK_ALERT',
        'title': 'Stok Beras 5kg hampir habis',
        'message': 'Diprediksi habis dalam 3 hari',
        'is_read': false,
        'sent_at': '2026-12-05T07:00:00+00:00',
        'read_at': null,
        'product_id': 'product-1',
        'products': {
          'name': 'Beras Premium 5 kg',
          'unit': 'karung',
          'current_stock': 4,
        },
      });

      expect(item.id, 'notif-1');
      expect(item.type, NotificationType.restockAlert);
      expect(item.isRead, isFalse);
      expect(item.isUnread, isTrue);
      expect(item.productId, 'product-1');
      expect(item.productName, 'Beras Premium 5 kg');
      expect(item.productUnit, 'karung');
      expect(item.currentStock, 4);
      expect(item.canRestock, isTrue);
      expect(item.typeLabel, 'Perlu Restock');
    });

    test('laporan mingguan tanpa produk tidak bisa langsung restock', () {
      final item = NotificationItem.fromJson(const {
        'id': 'notif-2',
        'type': 'WEEKLY_REPORT',
        'title': 'Laporan mingguan',
        'message': 'Ringkasan penjualan 7 hari terakhir',
        'is_read': true,
        'sent_at': '2026-12-04T07:00:00+00:00',
        'read_at': '2026-12-04T08:00:00+00:00',
        'product_id': null,
        'products': null,
      });

      expect(item.type, NotificationType.weeklyReport);
      expect(item.isRead, isTrue);
      expect(item.readAt, isNotNull);
      expect(item.canRestock, isFalse);
    });

    test('tipe tak dikenal menjadi unknown tanpa crash', () {
      final item = NotificationItem.fromJson(const {
        'id': 'notif-3',
        'type': 'SOMETHING_NEW',
        'title': 'Info',
        'message': 'Pesan',
        'is_read': false,
        'sent_at': '2026-12-05T07:00:00+00:00',
        'product_id': null,
      });

      expect(item.type, NotificationType.unknown);
      expect(item.typeLabel, 'Informasi');
    });

    test('menolak is_read yang bukan boolean', () {
      expect(
        () => NotificationItem.fromJson(const {
          'id': 'notif-4',
          'type': 'LOW_STOCK',
          'title': 'Judul',
          'message': 'Pesan',
          'is_read': 'tidak',
          'sent_at': '2026-12-05T07:00:00+00:00',
        }),
        throwsFormatException,
      );
    });
  });
}
