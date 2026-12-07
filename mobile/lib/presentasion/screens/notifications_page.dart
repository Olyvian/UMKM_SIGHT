import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../widgets/app_shell.dart';
import 'product_detail_screens.dart';

/// Halaman Pusat Notifikasi — daftar notifikasi stok dari server.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<_NotificationItem> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final client = Supabase.instance.client;
      final authUser = client.auth.currentUser;
      if (authUser == null) {
        setState(() {
          _loading = false;
          _error = 'Sesi tidak ditemukan. Silakan masuk kembali.';
        });
        return;
      }

      final rows = await client
          .from('notifications')
          .select(
            'id, product_id, type, title, message, is_read, sent_at, '
            'products(name, stock_code, current_stock, unit)',
          )
          .eq('user_id', authUser.id)
          .order('sent_at', ascending: false);

      setState(() {
        _items = (rows as List)
            .map((r) => _NotificationItem.fromJson(r))
            .toList();
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Gagal memuat notifikasi: $e';
      });
    }
  }

  Future<void> _markAsRead(_NotificationItem item) async {
    if (item.isRead) return;
    try {
      await Supabase.instance.client
          .from('notifications')
          .update({
            'is_read': true,
            'read_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', item.id);

      setState(() {
        _items = _items
            .map((e) => e.id == item.id ? e.copyWith(isRead: true) : e)
            .toList();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menandai dibaca: $e'),
            backgroundColor: AppColors.dangerOf(context),
          ),
        );
      }
    }
  }

  Future<void> _onTap(_NotificationItem item) async {
    await _markAsRead(item);
    final sku = item.stockCode;
    if (!mounted || sku == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProductDetailScreens(sku: sku)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((e) => !e.isRead).length;

    return Scaffold(
      backgroundColor: AppColors.backgroundOf(context),
      appBar: AppBar(
        title: const Text('Pusat Notifikasi'),
        backgroundColor: AppColors.surfaceOf(context),
        foregroundColor: AppColors.textPrimaryOf(context),
        elevation: 0,
        centerTitle: false,
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _EmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: 'Notifikasi gagal dimuat',
                    message: _error!,
                    onRetry: _load,
                  )
                : _items.isEmpty
                    ? const _EmptyState(
                        icon: Icons.notifications_none_rounded,
                        title: 'Belum ada notifikasi',
                        message: 'Notifikasi stok akan muncul di sini.',
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                          children: [
                            _SummaryRow(total: _items.length, unread: unread),
                            const SizedBox(height: 12),
                            for (final item in _items) ...[
                              _NotificationCard(
                                item: item,
                                onTap: () => _onTap(item),
                              ),
                              const SizedBox(height: 10),
                            ],
                          ],
                        ),
                      ),
      ),
      bottomNavigationBar: const AppBottomNav(current: 4),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final int total;
  final int unread;
  const _SummaryRow({required this.total, required this.unread});

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textSecondaryOf(context);
    return Row(
      children: [
        Text(
          '$total notifikasi',
          style: TextStyle(fontSize: 13, color: muted),
        ),
        const Spacer(),
        if (unread > 0)
          _Pill(
            text: '$unread belum dibaca',
            color: AppColors.primaryOf(context),
          ),
      ],
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final _NotificationItem item;
  final VoidCallback onTap;
  const _NotificationCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tone = _toneFor(context, item.type);
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final border = AppColors.borderOf(context);
    final hasProduct = item.stockCode != null;

    return Material(
      color: item.isRead
          ? AppColors.surfaceOf(context)
          : AppColors.primaryTintOf(context),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: item.isRead ? border : tone.color.withValues(alpha: 0.4),
            ),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tone.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(tone.icon, color: tone.color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.productName ?? item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        if (!item.isRead) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: tone.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: tone.color,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: textMuted,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (item.currentStock != null && item.unit != null)
                          _Pill(
                            text: 'Stok ${item.currentStock} ${item.unit}',
                            color: tone.color,
                          ),
                        const Spacer(),
                        Text(
                          _formatTime(item.sentAt),
                          style: TextStyle(fontSize: 11, color: textMuted),
                        ),
                        if (hasProduct) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: textMuted,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  _Tone _toneFor(BuildContext context, String type) {
    switch (type) {
      case 'OUT_OF_STOCK':
        return _Tone(AppColors.dangerOf(context), Icons.error_outline_rounded);
      case 'LOW_STOCK':
        return _Tone(AppColors.warningOf(context), Icons.warning_amber_rounded);
      case 'RESTOCK_ALERT':
        return _Tone(
          AppColors.primaryOf(context),
          Icons.inventory_2_outlined,
        );
      default:
        return _Tone(
          AppColors.textSecondaryOf(context),
          Icons.info_outline_rounded,
        );
    }
  }

  String _formatTime(String? iso) {
    if (iso == null) return '';
    try {
      final d = DateTime.parse(iso).toLocal();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final dDate = DateTime(d.year, d.month, d.day);

      final time =
          '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
      if (dDate == today) return 'Hari ini, $time';
      if (dDate == yesterday) return 'Kemarin, $time';
      return '${d.day} ${_monthShort[d.month - 1]} ${d.year}, $time';
    } catch (_) {
      return iso;
    }
  }

  static const _monthShort = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
}

class _Tone {
  final Color color;
  final IconData icon;
  const _Tone(this.color, this.icon);
}

class _NotificationItem {
  final String id;
  final String? productId;
  final String type;
  final String title;
  final String message;
  final bool isRead;
  final String? sentAt;
  final String? productName;
  final String? stockCode;
  final int? currentStock;
  final String? unit;

  const _NotificationItem({
    required this.id,
    required this.productId,
    required this.type,
    required this.title,
    required this.message,
    required this.isRead,
    this.sentAt,
    this.productName,
    this.stockCode,
    this.currentStock,
    this.unit,
  });

  factory _NotificationItem.fromJson(Map<String, dynamic> json) {
    final products = json['products'];
    final product = products is Map ? Map<String, dynamic>.from(products) : null;

    return _NotificationItem(
      id: json['id'] as String,
      productId: json['product_id'] as String?,
      type: json['type'] as String? ?? '',
      title: _labelFor(json['type'] as String?, json['title'] as String?),
      message: json['message'] as String? ?? '',
      isRead: json['is_read'] as bool? ?? false,
      sentAt: json['sent_at'] as String?,
      productName: product?['name'] as String?,
      stockCode: product?['stock_code'] as String?,
      currentStock: (product?['current_stock'] as num?)?.toInt(),
      unit: product?['unit'] as String?,
    );
  }

  static String _labelFor(String? type, String? fallback) {
    switch (type) {
      case 'OUT_OF_STOCK':
        return 'Stok habis';
      case 'LOW_STOCK':
        return 'Stok menipis';
      case 'RESTOCK_ALERT':
        return 'Perlu restock';
      default:
        return fallback ?? 'Notifikasi';
    }
  }

  _NotificationItem copyWith({bool? isRead}) {
    return _NotificationItem(
      id: id,
      productId: productId,
      type: type,
      title: title,
      message: message,
      isRead: isRead ?? this.isRead,
      sentAt: sentAt,
      productName: productName,
      stockCode: stockCode,
      currentStock: currentStock,
      unit: unit,
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  const _Pill({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final VoidCallback? onRetry;
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 48, color: AppColors.textHintOf(context)),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimaryOf(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              message,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondaryOf(context),
              ),
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba lagi'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
