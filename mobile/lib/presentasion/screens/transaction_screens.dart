import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../features/notifications/data/repositories/notification_repository.dart';
import '../../features/notifications/presentation/pages/notifications_page.dart';
import '../../features/products/data/models/product_overview.dart';
import '../../features/products/data/models/stock_movement.dart';
import '../../features/products/data/repositories/product_repository.dart';
import '../widgets/app_shell.dart';
import '../widgets/sale_entry_sheet.dart';
import '../widgets/stock_in_sheet.dart';
import '../widgets/top_alert_banner.dart';

// ---------- Helper tanggal ----------
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];
const _weekdays = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

String _fmtDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

String _fmtTime(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} WIB';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

int _daysAgoFromToday(DateTime d) {
  final today = _dateOnly(DateTime.now());
  return today.difference(_dateOnly(d)).inDays;
}

String _groupLabel(DateTime day) {
  final daysAgo = _daysAgoFromToday(day);
  final name = daysAgo == 0
      ? 'Hari ini'
      : daysAgo == 1
          ? 'Kemarin'
          : _weekdays[day.weekday - 1];
  return '${name.toUpperCase()}  ·  ${_fmtDate(day).toUpperCase()}';
}

// ---------- Jenis dan label mutasi ----------
enum TxType { keluar, masuk, penyesuaian }

TxType _txType(StockMovement movement) => switch (movement.type) {
      StockMovementType.outgoing => TxType.keluar,
      StockMovementType.incoming => TxType.masuk,
      StockMovementType.adjustment => TxType.penyesuaian,
    };

String _movementSign(StockMovement movement) {
  if (movement.type == StockMovementType.outgoing) return '-';
  if (movement.type == StockMovementType.incoming) return '+';
  return movement.stockAfter >= movement.stockBefore ? '+' : '-';
}

// =====================================================================
class TransactionScreens extends StatefulWidget {
  const TransactionScreens({super.key});

  @override
  State<TransactionScreens> createState() => _TransactionScreensState();
}

class _TransactionScreensState extends State<TransactionScreens> {
  final _searchCtrl = TextEditingController();
  late final ProductRepository _repository;
  late Future<List<StockMovement>> _txFuture;
  List<StockMovement>? _lastData;

  TxType? _type; // null = semua
  bool _last30 = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _repository = context.read<ProductRepository>();
    _txFuture = _load();
  }

  Future<List<StockMovement>> _load() async {
    final movements = await _repository.fetchStockMovements();
    _lastData = movements;
    return movements;
  }

  void _reload() {
    setState(() {
      _txFuture = _load();
    });
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() {
      _txFuture = future;
    });
    try {
      await future;
    } catch (_) {
      // Error ditampilkan oleh FutureBuilder.
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.error : null,
        ),
      );
  }

  String _errorText(Object error) =>
      error is ProductFailure ? error.message : error.toString();

  Future<List<ProductOverview>> _loadActiveProducts() async {
    final products = await _repository.fetchProducts();
    return products.where((product) => product.isActive).toList();
  }

  Future<void> _openSaleEntry() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final activeProducts = await _loadActiveProducts();
      final products = activeProducts
          .where((p) => p.currentStock > 0)
          .map(
            (product) => SaleEntryProduct(
              id: product.id,
              name: product.name,
              unit: product.unit,
              availableStock: product.currentStock,
            ),
          )
          .toList();
      if (!mounted) return;
      if (products.isEmpty) {
        _showMessage(
          'Belum ada produk aktif yang stoknya tersedia.',
          isError: true,
        );
        return;
      }

      final result = await showSaleEntrySheet(context, products: products);
      if (result == null || !mounted) return;
      final productId = result.product.id;
      if (productId == null) {
        _showMessage('Produk tidak dikenali. Muat ulang halaman.',
            isError: true);
        return;
      }

      await _repository.recordSale(
        productId: productId,
        quantity: result.quantity,
        transactionDate: result.dateTime,
      );
      if (!mounted) return;
      _showMessage(
        'Penjualan ${result.quantity} ${result.product.unit} '
        '${result.product.name} tersimpan.',
      );

      final soldProduct = activeProducts
          .cast<ProductOverview?>()
          .firstWhere((p) => p?.id == productId, orElse: () => null);
      final remaining = (soldProduct?.currentStock ?? result.product.availableStock) - result.quantity;
      final minStock = soldProduct?.reorderThreshold ?? 0;
      final isLow = soldProduct == null ? false : (soldProduct.isMonitored && remaining <= minStock);
      try {
        await context.read<NotificationRepository>().fetchUnreadCount();
      } catch (_) {}
      if (isLow && mounted) {
        await showLowStockTopBanner(
          context,
          productName: result.product.name,
          remainingStock: remaining < 0 ? 0 : remaining,
          unit: result.product.unit,
          minStock: minStock,
          onView: () {
            if (!mounted) return;
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder: (_, __, ___) => const NotificationsPage(),
                transitionDuration: Duration.zero,
              ),
            );
          },
        );
      }

      _reload();
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Gagal mencatat penjualan: ${_errorText(error)}',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openStockIn() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final products = await _loadActiveProducts();
      if (!mounted) return;
      if (products.isEmpty) {
        _showMessage(
          'Belum ada produk aktif. Tambahkan produk lebih dulu.',
          isError: true,
        );
        return;
      }

      final suppliers = await _repository.fetchSuppliers();
      if (!mounted) return;
      final result = await showStockInSheet(
        context,
        suppliers: suppliers,
        includePurchaseDetails: true,
        products: [
          for (final p in products)
            StockInProduct(
              id: p.id,
              name: p.name,
              unit: p.unit,
              currentStock: p.currentStock,
            ),
        ],
      );
      if (result == null || !mounted) return;
      final productId = result.product.id;
      if (productId == null) {
        _showMessage('Produk tidak dikenali. Muat ulang halaman.',
            isError: true);
        return;
      }

      await _repository.recordStockIn(
        productId: productId,
        quantity: result.quantity,
        note: result.note,
        supplierId: result.supplierId,
      );
      if (!mounted) return;
      _showMessage(
        'Stok masuk ${result.quantity} ${result.product.unit} '
        '${result.product.name} tersimpan.',
      );
      _reload();
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Gagal mencatat stok masuk: ${_errorText(error)}',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundOf(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AppTopBar(),
            Expanded(
              child: FutureBuilder<List<StockMovement>>(
                future: _txFuture,
                initialData: _lastData,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError && !snapshot.hasData) {
                    return _LoadError(
                      message: snapshot.error.toString(),
                      onRetry: _reload,
                    );
                  }

                  final allTx = snapshot.data ?? const <StockMovement>[];
                  final query = _searchCtrl.text.trim().toLowerCase();

                  final todayOut = allTx
                      .where((t) =>
                          t.type == StockMovementType.outgoing &&
                          _daysAgoFromToday(t.createdAt) == 0)
                      .length;
                  final weekIn = allTx
                      .where((t) =>
                          t.type == StockMovementType.incoming &&
                          _daysAgoFromToday(t.createdAt) >= 0 &&
                          _daysAgoFromToday(t.createdAt) < 7)
                      .length;

                  final list = allTx
                      .where((t) =>
                          (_type == null || _txType(t) == _type) &&
                          (!_last30 ||
                              (_daysAgoFromToday(t.createdAt) >= 0 &&
                                  _daysAgoFromToday(t.createdAt) <= 30)) &&
                          (query.isEmpty ||
                              t.productName.toLowerCase().contains(query) ||
                              (t.note?.toLowerCase().contains(query) ?? false)))
                      .toList()
                    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

                  // Kelompokkan per hari kalender (urutan sudah menurun)
                  final groups = <DateTime, List<StockMovement>>{};
                  for (final t in list) {
                    final day = _dateOnly(t.createdAt);
                    groups.putIfAbsent(day, () => []).add(t);
                  }

                  final hasFilter =
                      query.isNotEmpty || _type != null || _last30;

                  return RefreshIndicator(
                    onRefresh: _refresh,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      children: [
                        _Header(onRefresh: _reload),
                        const SizedBox(height: 12),
                        _ActionRow(
                          onSale: _openSaleEntry,
                          onStockIn: _openStockIn,
                          busy: _busy,
                        ),
                        const SizedBox(height: 12),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _SummaryCard(
                                  label: 'Keluar hari ini',
                                  value: '$todayOut',
                                  unit: 'transaksi',
                                  icon: Icons.north_east_rounded,
                                  iconBg: AppColors.dangerBgOf(context),
                                  iconFg: AppColors.dangerOf(context),
                                  valueColor: AppColors.dangerOf(context),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _SummaryCard(
                                  label: 'Masuk 7 hari terakhir',
                                  value: '$weekIn',
                                  unit: 'kali',
                                  icon: Icons.south_west_rounded,
                                  iconBg: AppColors.successBgOf(context),
                                  iconFg: AppColors.successOf(context),
                                  valueColor: AppColors.successOf(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _SearchField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 10),
                        _FilterRow(
                          type: _type,
                          last30: _last30,
                          onType: (t) => setState(() => _type = t),
                          onLast30: () => setState(() => _last30 = !_last30),
                        ),
                        const SizedBox(height: 18),
                        if (list.isEmpty)
                          _EmptyState(
                            message: hasFilter
                                ? 'Belum ada transaksi yang cocok'
                                : 'Belum ada riwayat transaksi',
                          ),
                        for (final entry in groups.entries) ...[
                          _GroupHeader(
                            label: _groupLabel(entry.key),
                            count: entry.value.length,
                          ),
                          const SizedBox(height: 8),
                          for (final tx in entry.value)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _TxCard(
                                tx: tx,
                                onTap: () => _showDetail(context, tx),
                              ),
                            ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppBottomNav(current: 2),
    );
  }
}

// ---------- Header ----------
class _Header extends StatelessWidget {
  final VoidCallback onRefresh;
  const _Header({required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Transaksi',
                  style: TextStyle(
                      fontSize: 20,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimaryOf(context))),
              const SizedBox(height: 2),
              Text('Riwayat keluar masuk persediaan barang',
                  style: TextStyle(
                      fontSize: 13, color: AppColors.textSecondaryOf(context))),
            ],
          ),
        ),
        const SizedBox(width: 12),
        SoftCard(
          onTap: onRefresh,
          radius: 6,
          padding: EdgeInsets.zero,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(Icons.refresh_rounded,
                color: AppColors.textSecondaryOf(context), size: 18),
          ),
        ),
      ],
    );
  }
}

// ---------- Tombol aksi ----------
class _ActionRow extends StatelessWidget {
  final VoidCallback onSale, onStockIn;
  final bool busy;

  const _ActionRow({
    required this.onSale,
    required this.onStockIn,
    required this.busy,
  });

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimaryOf(context);
    final muted = AppColors.textSecondaryOf(context);

    return Row(
      children: [
        Expanded(
          child: SoftCard(
            onTap: busy ? null : onSale,
            radius: 6,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  busy
                      ? Icons.hourglass_top_rounded
                      : Icons.receipt_long_outlined,
                  size: 18,
                  color: busy ? muted : textPrimary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Catat Penjualan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: busy ? muted : textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Material(
            color: busy
                ? AppColors.surfaceSecondaryOf(context)
                : AppColors.primary,
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              onTap: busy ? null : onStockIn,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      busy
                          ? Icons.hourglass_top_rounded
                          : Icons.add_circle_outline_rounded,
                      size: 18,
                      color: busy ? muted : Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Stok Masuk',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: busy ? muted : Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------- Kartu ringkasan ----------
class _SummaryCard extends StatelessWidget {
  final String label, value, unit;
  final IconData icon;
  final Color iconBg, iconFg, valueColor;

  const _SummaryCard({
    required this.label,
    required this.value,
    required this.unit,
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final textMuted = AppColors.textSecondaryOf(context);

    return SoftCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 3, color: valueColor),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12, height: 1.3, color: textMuted)),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: iconBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(icon, size: 14, color: iconFg),
                      ),
                    ],
                  ),
                  const Spacer(),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(value,
                          style: TextStyle(
                              fontSize: 22,
                              height: 1.1,
                              fontWeight: FontWeight.w700,
                              color: valueColor)),
                      const SizedBox(width: 5),
                      Text(unit,
                          style: TextStyle(fontSize: 12, color: textMuted)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Pencarian ----------
class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  const _SearchField({required this.controller, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.borderOf(context), width: 1),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        textAlignVertical: TextAlignVertical.center,
        cursorColor: AppColors.primaryOf(context),
        style: TextStyle(fontSize: 14, color: AppColors.textPrimaryOf(context)),
        decoration: InputDecoration(
          hintText: 'Cari nama produk atau catatan...',
          hintStyle:
              TextStyle(fontSize: 14, color: AppColors.textHintOf(context)),
          prefixIcon: Icon(Icons.search_rounded,
              color: AppColors.textSecondaryOf(context), size: 18),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 38, minHeight: 40),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  icon: Icon(Icons.close_rounded,
                      color: AppColors.textSecondaryOf(context), size: 18),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
          suffixIconConstraints:
              const BoxConstraints(minWidth: 38, minHeight: 40),
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }
}

// ---------- Filter ----------
class _FilterRow extends StatelessWidget {
  final TxType? type;
  final bool last30;
  final ValueChanged<TxType?> onType;
  final VoidCallback onLast30;

  const _FilterRow({
    required this.type,
    required this.last30,
    required this.onType,
    required this.onLast30,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      clipBehavior: Clip.none,
      child: Row(
        children: [
          _Chip(
              label: 'Semua', active: type == null, onTap: () => onType(null)),
          const SizedBox(width: 6),
          _Chip(
              label: 'Barang keluar',
              active: type == TxType.keluar,
              onTap: () => onType(TxType.keluar)),
          const SizedBox(width: 6),
          _Chip(
              label: 'Barang masuk',
              active: type == TxType.masuk,
              onTap: () => onType(TxType.masuk)),
          const SizedBox(width: 6),
          _Chip(
              label: 'Penyesuaian',
              active: type == TxType.penyesuaian,
              onTap: () => onType(TxType.penyesuaian)),
          const SizedBox(width: 6),
          _Chip(
              label: '30 hari terakhir',
              icon: Icons.calendar_today_outlined,
              active: last30,
              onTap: onLast30),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool active;
  final VoidCallback onTap;
  const _Chip({
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final bg = active
        ? AppColors.primaryTintOf(context)
        : AppColors.surfaceSecondaryOf(context);
    final fg = active
        ? AppColors.primaryOf(context)
        : AppColors.textSecondaryOf(context);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 5),
            ],
            Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.2,
                    color: fg)),
          ],
        ),
      ),
    );
  }
}

// ---------- Judul grup per hari ----------
class _GroupHeader extends StatelessWidget {
  final String label;
  final int count;
  const _GroupHeader({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textSecondaryOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: TextStyle(
                    fontSize: 12,
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w600,
                    color: muted)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.surfaceSecondaryOf(context),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text('$count aktivitas',
                style: TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w500, color: muted)),
          ),
        ],
      ),
    );
  }
}

// ---------- Kartu transaksi ----------
class _TxCard extends StatelessWidget {
  final StockMovement tx;
  final VoidCallback onTap;
  const _TxCard({required this.tx, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isOut = tx.type == StockMovementType.outgoing;
    final isIn = tx.type == StockMovementType.incoming;
    final fg = isOut
        ? AppColors.dangerOf(context)
        : isIn
            ? AppColors.successOf(context)
            : AppColors.textSecondaryOf(context);
    final iconBg = isOut
        ? AppColors.dangerBgOf(context)
        : isIn
            ? AppColors.successBgOf(context)
            : AppColors.surfaceSecondaryOf(context);
    final icon = isOut
        ? Icons.north_east_rounded
        : isIn
            ? Icons.south_west_rounded
            : Icons.sync_alt_rounded;
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final soldOut = tx.stockAfter == 0;

    return SoftCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, color: fg, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(tx.productName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: textPrimary)),
                    ),
                    const SizedBox(width: 8),
                    Text('${_movementSign(tx)}${tx.quantity}',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: fg)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(_fmtTime(tx.createdAt),
                    style: TextStyle(fontSize: 12, color: textMuted)),
                const SizedBox(height: 4),
                if (soldOut)
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                            color: AppColors.dangerOf(context),
                            shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Text('Sisa stok: 0 ${tx.unit} (Habis)',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.dangerOf(context))),
                    ],
                  )
                else
                  Text(
                      'Stok: ${tx.stockBefore} → ${tx.stockAfter} ${tx.unit}',
                      style: TextStyle(fontSize: 12, color: textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Kondisi kosong & galat ----------
class _EmptyState extends StatelessWidget {
  final String message;
  const _EmptyState({required this.message});

  @override
  Widget build(BuildContext context) {
    final textSecondary = AppColors.textSecondaryOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.surfaceSecondaryOf(context),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.receipt_long_outlined,
                size: 26, color: textSecondary),
          ),
          const SizedBox(height: 12),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: textSecondary)),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_outlined,
              size: 40, color: AppColors.dangerOf(context)),
          const SizedBox(height: 10),
          Text(
            'Riwayat transaksi gagal dimuat.\n$message',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13, color: AppColors.textSecondaryOf(context)),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}

// ---------- Detail transaksi (bottom sheet) ----------
void _showDetail(BuildContext context, StockMovement tx) {
  final fg = switch (tx.type) {
    StockMovementType.outgoing => AppColors.dangerOf(context),
    StockMovementType.incoming => AppColors.successOf(context),
    StockMovementType.adjustment => AppColors.textSecondaryOf(context),
  };
  final badgeBg = switch (tx.type) {
    StockMovementType.outgoing => AppColors.dangerBgOf(context),
    StockMovementType.incoming => AppColors.successBgOf(context),
    StockMovementType.adjustment => AppColors.surfaceSecondaryOf(context),
  };
  final movementLabel = switch (tx.type) {
    StockMovementType.outgoing => 'Barang keluar',
    StockMovementType.incoming => 'Barang masuk',
    StockMovementType.adjustment => 'Penyesuaian stok',
  };

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surfaceOf(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderOf(ctx),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          movementLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: fg,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(tx.productName,
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimaryOf(ctx))),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: Icon(Icons.close_rounded,
                      size: 18, color: AppColors.textSecondaryOf(ctx)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('${_movementSign(tx)}${tx.quantity} ${tx.unit}',
                style: TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w700, color: fg)),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceSecondaryOf(ctx),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderOf(ctx), width: 1),
              ),
              child: Column(
                children: [
                  _DetailRow(
                      label: 'Waktu',
                      value: '${_fmtDate(tx.createdAt)}, '
                          '${_fmtTime(tx.createdAt)}'),
                  _DetailRow(
                      label: 'Stok sebelum',
                      value: '${tx.stockBefore} ${tx.unit}'),
                  _DetailRow(
                      label: 'Stok sesudah',
                      value: '${tx.stockAfter} ${tx.unit}',
                      last: tx.note == null || tx.note!.trim().isEmpty),
                  if (tx.note != null && tx.note!.trim().isNotEmpty)
                    _DetailRow(label: 'Catatan', value: tx.note!, last: true),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DetailRow extends StatelessWidget {
  final String label, value;
  final bool last;
  const _DetailRow(
      {required this.label, required this.value, this.last = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13, color: AppColors.textSecondaryOf(context))),
          const SizedBox(width: 12),
          Flexible(
            child: Text(value,
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimaryOf(context))),
          ),
        ],
      ),
    );
  }
}
