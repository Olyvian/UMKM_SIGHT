import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../features/products/data/repositories/product_repository.dart';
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
        backgroundColor: AppColors.surfaceOf(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 26),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimaryOf(ctx),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondaryOf(ctx),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: FilledButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6)),
                  ),
                  child: const Text('Oke',
                      style: TextStyle(fontWeight: FontWeight.w600)),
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
      appBar: AppBar(
        backgroundColor: surface,
        foregroundColor: textColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 4,
        title: Text(
          'Notifikasi',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.borderOf(context)),
        ),
        actions: [
          TextButton(
            onPressed: _markingAll ? null : _markAllRead,
            child: _markingAll
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    'Tandai semua',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryOf(context),
                    ),
                  ),
          ),
          const SizedBox(width: 4),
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
    final surface = AppColors.surfaceOf(context);
    final border = AppColors.borderOf(context);
    return Material(
      color: selected ? primary : surface,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: selected ? primary : border),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.textSecondaryOf(context),
            ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = AppColors.surfaceOf(context);
    final border = AppColors.borderOf(context);
    final textColor = AppColors.textPrimaryOf(context);
    final muted = AppColors.textSecondaryOf(context);
    final primary = AppColors.primaryOf(context);
    final stock = item.currentStock;
    final min = item.reorderThreshold;
    final hasStockInfo = stock != null && item.productId != null;

    // Status mengikuti stok terkini produk, bukan tipe notifikasi awal, supaya
    // label "Stok Habis" ikut berubah menjadi "Stok Menipis/Aman" setelah restock.
    final liveStatus = !hasStockInfo
        ? null
        : (stock <= 0
            ? (label: 'Stok Habis', fg: AppColors.dangerOf(context), bg: AppColors.dangerBgOf(context), icon: Icons.error_outline_rounded)
            : (min != null && stock <= min
                ? (label: 'Stok Menipis', fg: AppColors.warningOf(context), bg: AppColors.warningBgOf(context), icon: Icons.trending_down_rounded)
                : (label: 'Stok Aman', fg: AppColors.successOf(context), bg: AppColors.successBgOf(context), icon: Icons.check_circle_rounded)));

    final style = liveStatus != null
        ? (icon: liveStatus.icon, fg: liveStatus.fg, bg: liveStatus.bg)
        : _styleFor(item.type, context);
    final badgeLabel = liveStatus?.label ?? item.typeLabel;

    final name = item.productName?.trim();
    final unit = item.productUnit ?? 'pcs';
    final isStockStateType = item.type == NotificationType.outOfStock ||
        item.type == NotificationType.lowStock;

    // Hindari duplikasi status: tampilkan nama produk sebagai judul utama,
    // 1 badge status di atasnya, dan 1 baris keterangan stok ringkas.
    final displayTitle = (name != null && name.isNotEmpty) ? name : item.title;
    var displayMessage = item.message;
    if (liveStatus != null && isStockStateType && stock != null) {
      if (stock <= 0) {
        displayMessage = min != null
            ? 'Stok habis (batas minimum $min $unit). Segera lakukan restock.'
            : 'Stok habis. Segera lakukan restock.';
      } else if (min != null && stock <= min) {
        displayMessage =
            'Sisa $stock $unit dari batas minimum $min $unit. Segera restock.';
      } else {
        displayMessage =
            'Stok saat ini $stock $unit (di atas batas minimum ${min ?? 0} $unit).';
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: item.isUnread ? style.fg.withValues(alpha: 0.4) : border,
        ),
        boxShadow: isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0A0F172A),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 3.5, color: style.fg),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: style.bg,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                badgeLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: style.fg,
                                ),
                              ),
                            ),
                            if (item.isUnread) ...[
                              const SizedBox(width: 6),
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: style.fg,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                            const Spacer(),
                            Text(
                              _timeAgo(item.sentAt),
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          displayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          displayMessage,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: muted,
                            height: 1.4,
                          ),
                        ),
                        if (item.canRestock) ...[
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.tonalIcon(
                              onPressed: onRestock,
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    primary.withValues(alpha: 0.12),
                                foregroundColor: primary,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 0),
                                minimumSize: const Size(0, 34),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                visualDensity: VisualDensity.compact,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(6)),
                              ),
                              icon: const Icon(Icons.add_shopping_cart_rounded,
                                  size: 15),
                              label: const Text(
                                'Catat Restock',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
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
