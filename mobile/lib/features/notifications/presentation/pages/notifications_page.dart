import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../features/products/data/repositories/product_repository.dart';
import '../../../../presentasion/widgets/app_shell.dart';
import '../../../../presentasion/widgets/stock_in_sheet.dart';
import '../../data/models/notification_item.dart';
import '../../data/repositories/notification_repository.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final NotificationRepository _repository;
  late final ProductRepository _productRepository;
  late Future<List<NotificationItem>> _future;
  NotificationFilter _filter = NotificationFilter.all;
  bool _markingAll = false;

  @override
  void initState() {
    super.initState();
    _repository = context.read<NotificationRepository>();
    _productRepository = context.read<ProductRepository>();
    _future = _repository.fetchNotifications(filter: _filter);
  }

  Future<void> _reload() async {
    final future = _repository.fetchNotifications(filter: _filter);
    setState(() {
      _future = future;
    });
    await future;
  }

  Future<void> _setFilter(NotificationFilter filter) async {
    if (_filter == filter) return;
    setState(() => _filter = filter);
    try {
      await _reload();
    } catch (_) {}
  }

  Future<void> _markAllRead() async {
    setState(() => _markingAll = true);
    try {
      await _repository.markAllAsRead();
      if (!mounted) return;
      await _reload();
      if (!mounted) return;
      _showSnack('Semua notifikasi ditandai sudah dibaca.');
    } catch (error) {
      if (!mounted) return;
      _showSnack('$error', isError: true);
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  Future<void> _markRead(NotificationItem item) async {
    if (item.isRead) return;
    try {
      await _repository.markAsRead(item.id);
      if (!mounted) return;
      await _reload();
    } catch (error) {
      if (!mounted) return;
      _showSnack('$error', isError: true);
    }
  }

  Future<void> _restock(NotificationItem item) async {
    final productId = item.productId;
    if (productId == null) return;

    final result = await showStockInSheet(
      context,
      products: [
        StockInProduct(
          id: productId,
          name: item.productName ?? 'Produk',
          unit: item.productUnit ?? 'pcs',
        ),
      ],
    );
    if (result == null || !mounted) return;

    try {
      await _productRepository.recordStockIn(
        productId: productId,
        quantity: result.quantity,
        note: 'Restock dari notifikasi',
      );
      if (!mounted) return;

      final before = item.currentStock ?? 0;
      final after = before + result.quantity;
      final minStock = item.reorderThreshold ?? 0;
      final isSafe = after > minStock;
      final isOut = after <= 0;

      if (isSafe) {
        await _repository.markAsRead(item.id);
        if (!mounted) return;
        await _reload();
        if (!mounted) return;
        await _showSuccessDialog(
          title: 'Stok berhasil diperbarui',
          message:
              '${item.productName ?? 'Produk'} sekarang $after ${item.productUnit ?? 'pcs'} (di atas batas minimum $minStock). Produk ini sudah aman dan dihapus dari notifikasi.',
          icon: Icons.check_circle_rounded,
          color: AppColors.success,
        );
      } else {
        // Masih menipis/habis: refresh agar angka stok/notif terupdate, item tetap ada.
        await _reload();
        if (!mounted) return;
        await _showSuccessDialog(
          title: isOut ? 'Stok masih habis' : 'Stok masih menipis',
          message: isOut
              ? '${item.productName ?? 'Produk'} sudah diperbarui, tetapi stoknya masih habis ($after ${item.productUnit ?? 'pcs'}). Batas minimum $minStock ${item.productUnit ?? 'pcs'}. Tombol Catat Restock masih tersedia, silakan tambah lagi.'
              : '${item.productName ?? 'Produk'} sudah diperbarui menjadi $after ${item.productUnit ?? 'pcs'}, tetapi masih di bawah/sama dengan batas minimum $minStock ${item.productUnit ?? 'pcs'}. Tombol Catat Restock masih tersedia, silakan tambah lagi.',
          icon: isOut ? Icons.error_outline_rounded : Icons.warning_amber_rounded,
          color: isOut ? AppColors.danger : AppColors.warning,
        );
      }
    } catch (error) {
      if (!mounted) return;
      _showSnack('$error', isError: true);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.danger : null,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _showSuccessDialog({
    required String title,
    required String message,
    required IconData icon,
    required Color color,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 30),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textSecondaryOf(context), height: 1.45),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: FilledButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Oke'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final surface = AppColors.surfaceOf(context);
    final textColor = AppColors.textPrimaryOf(context);

    return Scaffold(
      backgroundColor: AppColors.backgroundOf(context),
      bottomNavigationBar: const AppBottomNav(current: 4),
      appBar: AppBar(
        backgroundColor: surface,
        foregroundColor: textColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.asset(
                'assets/images/logo.png',
                width: 26,
                height: 26,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
            ),
            const SizedBox(width: 8),
            const Text('Notifikasi'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _markingAll ? null : _markAllRead,
            child: _markingAll
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Tandai semua'),
          ),
        ],
      ),
      body: Column(
        children: [
          _FilterBar(filter: _filter, onChanged: _setFilter),
          Expanded(
            child: FutureBuilder<List<NotificationItem>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return _MessageState(
                    icon: Icons.cloud_off_rounded,
                    title: 'Gagal memuat notifikasi',
                    message: '${snapshot.error}',
                    onRetry: _reload,
                  );
                }

                // Tanpa riwayat: hanya tampilkan notifikasi produk yang stoknya
                // masih di bawah/sama dengan batas minimum. Begitu produk aman,
                // notifikasinya hilang dari daftar.
                final items = (snapshot.data ?? const <NotificationItem>[])
                    .where((item) => !item.isStockSafe)
                    .toList();
                if (items.isEmpty) {
                  return _MessageState(
                    icon: Icons.notifications_off_outlined,
                    title: _filter == NotificationFilter.unread ? 'Tidak ada notifikasi baru' : 'Belum ada notifikasi',
                    message: _filter == NotificationFilter.unread
                        ? 'Semua notifikasi sudah Anda baca.'
                        : 'Peringatan stok otomatis akan muncul di sini.',
                  );
                }

                return RefreshIndicator(
                  onRefresh: _reload,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) => _NotificationCard(
                      item: items[index],
                      onTap: () => _markRead(items[index]),
                      onRestock: () => _restock(items[index]),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.filter, required this.onChanged});
  final NotificationFilter filter;
  final ValueChanged<NotificationFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          _FilterChip(label: 'Semua', selected: filter == NotificationFilter.all, onTap: () => onChanged(NotificationFilter.all)),
          const SizedBox(width: 8),
          _FilterChip(label: 'Belum dibaca', selected: filter == NotificationFilter.unread, onTap: () => onChanged(NotificationFilter.unread)),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primaryOf(context);
    return Material(
      color: selected ? primary : AppColors.chipOf(context),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: selected ? Colors.white : AppColors.textSecondaryOf(context)),
          ),
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.item, required this.onTap, required this.onRestock});
  final NotificationItem item;
  final VoidCallback onTap;
  final VoidCallback onRestock;

  @override
  Widget build(BuildContext context) {
    final surface = AppColors.surfaceOf(context);
    final border = AppColors.borderOf(context);
    final textColor = AppColors.textPrimaryOf(context);
    final muted = AppColors.textSecondaryOf(context);
    final stock = item.currentStock;
    final min = item.reorderThreshold;
    final hasStockInfo = stock != null && item.productId != null;

    // Status mengikuti stok terkini produk, bukan tipe notifikasi awal, supaya
    // label "Stok Habis" ikut berubah menjadi "Stok Menipis/Aman" setelah restock.
    final liveStatus = !hasStockInfo
        ? null
        : (stock <= 0
            ? (label: 'Stok Habis', fg: AppColors.dangerOf(context), bg: AppColors.dangerBgOf(context), icon: Icons.error_outline_rounded, status: 'Stok habis')
            : (min != null && stock <= min
                ? (label: 'Stok Menipis', fg: AppColors.warningOf(context), bg: AppColors.warningBgOf(context), icon: Icons.trending_down_rounded, status: 'Stok menipis ($stock ${item.productUnit ?? 'pcs'})')
                : (label: 'Stok Aman', fg: AppColors.successOf(context), bg: AppColors.successBgOf(context), icon: Icons.check_circle_rounded, status: 'Stok aman ($stock ${item.productUnit ?? 'pcs'})')));

    final style = liveStatus != null
        ? (icon: liveStatus.icon, fg: liveStatus.fg, bg: liveStatus.bg)
        : _styleFor(item.type, context);
    final badgeLabel = liveStatus?.label ?? item.typeLabel;
    final statusText = liveStatus?.status;
    final statusColor = liveStatus?.fg ?? muted;

    // Untuk notifikasi berbasis stok (OUT_OF_STOCK / LOW_STOCK), judul & pesan
    // ikut stok terkini agar teks "sudah habis" tidak muncul saat stok menipis.
    final name = item.productName ?? 'Produk';
    final unit = item.productUnit ?? 'pcs';
    final isStockStateType = item.type == NotificationType.outOfStock ||
        item.type == NotificationType.lowStock;
    var displayTitle = item.title;
    var displayMessage = item.message;
    if (liveStatus != null && isStockStateType && stock != null) {
      displayTitle = liveStatus.label;
      if (stock <= 0) {
        displayMessage = '$name sudah habis. Segera lakukan restock.';
      } else if (min != null && stock <= min) {
        displayMessage =
            '$name tinggal $stock $unit (batas minimum $min $unit). Segera lakukan restock.';
      } else {
        displayMessage =
            '$name sekarang $stock $unit, di atas batas minimum ${min ?? 0} $unit.';
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: item.isUnread ? style.fg.withValues(alpha: 0.45) : border, width: item.isUnread ? 1.4 : 1),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: style.bg, borderRadius: BorderRadius.circular(10)),
                  alignment: Alignment.center,
                  child: Icon(style.icon, size: 20, color: style.fg),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              displayTitle,
                              style: TextStyle(fontSize: 14, fontWeight: item.isUnread ? FontWeight.w700 : FontWeight.w600, color: textColor),
                            ),
                          ),
                          if (item.isUnread)
                            Container(width: 8, height: 8, margin: const EdgeInsets.only(top: 4, left: 8), decoration: BoxDecoration(color: style.fg, shape: BoxShape.circle)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(displayMessage, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: muted, height: 1.4)),
                      if (statusText != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                          decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(8)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.inventory_2_outlined, size: 14, color: statusColor),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(statusText, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: statusColor)),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: style.bg, borderRadius: BorderRadius.circular(999)),
                            child: Text(badgeLabel, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: style.fg)),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(_timeAgo(item.sentAt), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: muted)),
                          ),
                          const Spacer(),
                          if (item.canRestock)
                            FilledButton.tonalIcon(
                              onPressed: onRestock,
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                minimumSize: const Size(0, 34),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                visualDensity: VisualDensity.compact,
                              ),
                              icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
                              label: const Text('Catat Restock', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({required this.icon, required this.title, required this.message, this.onRetry});
  final IconData icon;
  final String title;
  final String message;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textSecondaryOf(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: muted),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimaryOf(context))),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: muted, height: 1.4)),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton.tonal(onPressed: () => onRetry!(), child: const Text('Coba lagi')),
            ],
          ],
        ),
      ),
    );
  }
}

({IconData icon, Color fg, Color bg}) _styleFor(NotificationType type, BuildContext context) {
  return switch (type) {
    NotificationType.outOfStock => (icon: Icons.error_outline_rounded, fg: AppColors.dangerOf(context), bg: AppColors.dangerBgOf(context)),
    NotificationType.restockAlert => (icon: Icons.inventory_2_outlined, fg: AppColors.warningOf(context), bg: AppColors.warningBgOf(context)),
    NotificationType.lowStock => (icon: Icons.trending_down_rounded, fg: AppColors.warningOf(context), bg: AppColors.warningBgOf(context)),
    NotificationType.weeklyReport => (icon: Icons.bar_chart_rounded, fg: AppColors.primaryOf(context), bg: AppColors.primaryTintOf(context)),
    NotificationType.unknown => (icon: Icons.notifications_none_rounded, fg: AppColors.textSecondaryOf(context), bg: AppColors.chipOf(context)),
  };
}

String _timeAgo(DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.isNegative || diff.inMinutes < 1) return 'Baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  if (diff.inDays < 7) return '${diff.inDays} hari lalu';
  return '${time.day}/${time.month}/${time.year}';
}
