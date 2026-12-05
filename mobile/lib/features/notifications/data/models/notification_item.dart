/// Model data untuk Pusat Notifikasi.
///
/// Mapping tabel Supabase `public.notifications`:
///   - `id`, `type`, `title`, `message`, `is_read`, `sent_at`, `read_at`
///   - `product_id` (relasi ke `public.products`)
///
/// Kolom produk di-embed lewat PostgREST sebagai `products(...)` sehingga
/// notifikasi bisa langsung menampilkan nama produk & satuan tanpa query
/// tambahan.
library;

enum NotificationType {
  restockAlert,
  lowStock,
  outOfStock,
  weeklyReport,
  unknown
}

class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.isRead,
    required this.sentAt,
    this.readAt,
    this.productId,
    this.productName,
    this.productUnit,
    this.currentStock,
    this.reorderThreshold,
  });

  final String id;
  final NotificationType type;
  final String title;
  final String message;
  final bool isRead;
  final DateTime sentAt;
  final DateTime? readAt;

  /// Relasi produk (null untuk notifikasi non-produk seperti laporan mingguan).
  final String? productId;
  final String? productName;
  final String? productUnit;
  final int? currentStock;
  final int? reorderThreshold;

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    final product = json['products'] as Map<String, dynamic>?;

    return NotificationItem(
      id: _str(json['id'], 'id'),
      type: _type(json['type']),
      title: _str(json['title'], 'title'),
      message: _str(json['message'], 'message'),
      isRead: _bool(json['is_read'], 'is_read'),
      sentAt: DateTime.parse(_str(json['sent_at'], 'sent_at')).toLocal(),
      readAt: _nullableDate(json['read_at']),
      productId: _nullableStr(json['product_id']),
      productName: _nullableStr(product?['name']),
      productUnit: _nullableStr(product?['unit']),
      currentStock: _nullableInt(product?['current_stock']),
      reorderThreshold: _nullableInt(product?['reorder_threshold']),
    );
  }

  /// `true` bila stok produk sudah aman (di atas ambang batas minimum).
  /// Notifikasi produk seperti ini tidak ditampilkan lagi di Pusat Notifikasi.
  bool get isStockSafe =>
      productId != null &&
      currentStock != null &&
      reorderThreshold != null &&
      currentStock! > reorderThreshold!;

  /// `true` bila notifikasi bisa ditindaklanjuti dengan "Catat Restock".
  bool get canRestock =>
      productId != null && type != NotificationType.weeklyReport;

  bool get isUnread => !isRead;

  String get typeLabel => switch (type) {
        NotificationType.restockAlert => 'Perlu Restock',
        NotificationType.lowStock => 'Stok Menipis',
        NotificationType.outOfStock => 'Stok Habis',
        NotificationType.weeklyReport => 'Laporan Mingguan',
        NotificationType.unknown => 'Informasi',
      };
}

NotificationType _type(Object? value) => switch (value) {
      'RESTOCK_ALERT' => NotificationType.restockAlert,
      'LOW_STOCK' => NotificationType.lowStock,
      'OUT_OF_STOCK' => NotificationType.outOfStock,
      'WEEKLY_REPORT' => NotificationType.weeklyReport,
      _ => NotificationType.unknown,
    };

String _str(Object? value, String field) {
  if (value is String) return value;
  throw FormatException('$field harus berupa teks, dapat: $value');
}

String? _nullableStr(Object? value) {
  if (value == null) return null;
  if (value is String) return value;
  return value.toString();
}

bool _bool(Object? value, String field) {
  if (value is bool) return value;
  throw FormatException('$field harus berupa boolean, dapat: $value');
}

int? _nullableInt(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

DateTime? _nullableDate(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toLocal();
}
