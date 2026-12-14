import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../features/analytics/data/models/forecast_model.dart';
import '../../features/analytics/data/repositories/forecast_repository.dart';
import '../../features/products/data/models/product_overview.dart';
import '../../features/products/data/models/stock_movement_item.dart';
import '../../features/products/data/repositories/product_repository.dart';
import '../../features/products/presentation/widgets/product_form_dialog.dart';
import '../widgets/app_shell.dart';
import '../widgets/stock_in_sheet.dart';

// ---------- Helper tanggal ----------
const _monthsShort = [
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
const _monthsLong = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];
DateTime _dayOffset(int off) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day + off);
}

String _short(DateTime d) => '${d.day} ${_monthsShort[d.month - 1]}';
String _long(DateTime d) => '${d.day} ${_monthsLong[d.month - 1]} ${d.year}';

// ---------- Model tampilan gabungan dari data Supabase ----------
enum DetailStatus { habis, restock, pantau, aman }

class _ProductDetailData {
  final ProductOverview product;
  final Forecast? forecast;
  final List<int> history; // perkiraan stok 6 hari terakhir, terakhir = hari ini
  final List<StockMovementItem> moves;

  const _ProductDetailData({
    required this.product,
    required this.forecast,
    required this.history,
    required this.moves,
  });

  String get id => product.id;
  String get sku => product.stockCode;
  String get name => product.name;
  String get category => product.category ?? 'Umum';
  String get unit => product.unit;
  int get stock => product.currentStock;
  int get threshold => product.reorderThreshold;
  int? get daysLeft =>
      forecast != null ? forecast!.daysUntilStockout : product.daysUntilStockout;
  double get rate => forecast?.avgDailyDemand ?? 0.0;
  int get leadDays => 3;

  int get restockQty => math.max(
        threshold > 0 ? threshold * 2 : 10,
        rate > 0 ? (rate * 7).round() : 20,
      );

  DetailStatus get status {
    if (stock == 0) return DetailStatus.habis;
    final d = daysLeft;
    if (d == null) {
      if (threshold > 0 && stock <= threshold) return DetailStatus.pantau;
      return DetailStatus.aman;
    }
    if (d <= 3) return DetailStatus.restock;
    if (d <= 7) return DetailStatus.pantau;
    return DetailStatus.aman;
  }
}

({String label, Color fg, Color bg}) _statusStyle(
  BuildContext context,
  DetailStatus s,
) {
  switch (s) {
    case DetailStatus.habis:
      return (
        label: 'Stok Habis',
        fg: AppColors.dangerOf(context),
        bg: AppColors.dangerBgOf(context),
      );
    case DetailStatus.restock:
      return (
        label: 'Segera Restock',
        fg: AppColors.warningOf(context),
        bg: AppColors.warningBgOf(context),
      );
    case DetailStatus.pantau:
      return (
        label: 'Perlu Dipantau',
        fg: AppColors.warningOf(context),
        bg: AppColors.warningBgOf(context),
      );
    case DetailStatus.aman:
      return (
        label: 'Stok Aman',
        fg: AppColors.successOf(context),
        bg: AppColors.successBgOf(context),
      );
  }
}

class ProductDetailScreens extends StatefulWidget {
  final String sku;
  const ProductDetailScreens({super.key, required this.sku});

  @override
  State<ProductDetailScreens> createState() => _ProductDetailScreensState();
}

class _ProductDetailScreensState extends State<ProductDetailScreens> {
  late String _sku = widget.sku;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  List<ProductOverview> _products = [];
  _ProductDetailData? _detail;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final productRepo = context.read<ProductRepository>();
      final forecastRepo = context.read<ForecastRepository>();

      final allProducts = await productRepo.fetchProducts();
      final active = allProducts.where((p) => p.isActive).toList();
      final list = active.isNotEmpty ? active : allProducts;

      if (!mounted) return;
      if (list.isEmpty) {
        setState(() {
          _products = [];
          _detail = null;
          _loading = false;
        });
        return;
      }

      final selected = list.firstWhere(
        (p) => p.stockCode == _sku,
        orElse: () => list.first,
      );
      _sku = selected.stockCode;

      final results = await Future.wait([
        forecastRepo.fetchLatestForecast(selected.id),
        forecastRepo.fetchRecentDailySales(selected.id, days: 6),
        productRepo.fetchProductMovements(selected.id, limit: 15),
      ]);

      if (!mounted) return;

      final forecast = results[0] as Forecast?;
      final sales = results[1] as List<double>;
      final moves = results[2] as List<StockMovementItem>;

      // Rekonstruksi perkiraan posisi stok 6 hari terakhir dari stok saat ini
      final history = List<int>.filled(6, selected.currentStock);
      for (var i = 4; i >= 0; i--) {
        final soldNextDay = (i + 1 < sales.length) ? sales[i + 1].round() : 0;
        history[i] = history[i + 1] + soldNextDay;
      }

      setState(() {
        _products = list;
        _detail = _ProductDetailData(
          product: selected,
          forecast: forecast,
          history: history,
          moves: moves,
        );
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _toast(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: isError ? AppColors.dangerOf(context) : null,
        ),
      );
  }

  Future<void> _pickProduct() async {
    if (_products.isEmpty) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _DetailProductPickerSheet(
        products: _products,
        selectedSku: _sku,
      ),
    );
    if (picked != null && picked != _sku) {
      setState(() => _sku = picked);
      await _load();
    }
  }

  Future<void> _edit(_ProductDetailData d) async {
    if (_busy) return;
    final form = await showProductFormDialog(context, product: d.product);
    if (form == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final repo = context.read<ProductRepository>();
      await repo.updateProduct(
        id: d.id,
        stockCode: form.stockCode,
        name: form.name,
        unit: form.unit,
        unitPrice: form.unitPrice,
        reorderThreshold: form.reorderThreshold,
        isMonitored: form.isMonitored,
      );
      if (form.image != null) {
        await repo.uploadProductImage(
          productId: d.id,
          image: form.image!,
          previousPath: d.product.imagePath,
        );
      }
      if (!mounted) return;
      _sku = form.stockCode;
      _toast('Data produk diperbarui');
      await _load();
    } catch (e) {
      if (!mounted) return;
      _toast('$e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stockIn(_ProductDetailData d) async {
    if (_busy) return;
    final result = await showStockInSheet(
      context,
      products: [
        StockInProduct(
          id: d.id,
          name: d.name,
          unit: d.unit,
          suggested: d.restockQty,
        ),
      ],
    );
    if (result == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await context.read<ProductRepository>().recordStockIn(
            productId: d.id,
            quantity: result.quantity,
          );
      if (!mounted) return;
      _toast(
        'Stok masuk ${result.quantity} ${d.unit} ${d.name} tersimpan.',
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      _toast('$e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundOf(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const _DetailBar(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline_rounded,
                  size: 48, color: AppColors.dangerOf(context)),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14, color: AppColors.textSecondaryOf(context)),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final d = _detail;
    if (d == null) {
      return const Center(
        child: Text(
          'Belum ada produk yang tersedia.',
          style: TextStyle(fontSize: 15, color: AppColors.textMuted),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _MonitorRow(
            isMonitored: d.product.isMonitored,
            onEdit: () => _edit(d),
          ),
          const SizedBox(height: 16),
          _ProductPicker(onTap: _pickProduct),
          const SizedBox(height: 16),
          _SummaryCard(d: d),
          const SizedBox(height: 16),
          const _SectionTitle('Prediksi Stok Habis'),
          const SizedBox(height: 12),
          if (d.daysLeft == null)
            const _NoForecast()
          else ...[
            _ForecastInfo(d: d),
            const SizedBox(height: 14),
            _ChartCard(d: d),
          ],
          const SizedBox(height: 16),
          const _SectionTitle('Rekomendasi Restock'),
          const SizedBox(height: 12),
          _RecommendationCard(d: d, onStockIn: () => _stockIn(d)),
          const SizedBox(height: 16),
          _SectionTitle(
            'Pergerakan Stok Terakhir',
            trailing: '${d.moves.length} Transaksi Terakhir',
          ),
          const SizedBox(height: 12),
          _MovesCard(d: d),
        ],
      ),
    );
  }
}

// ---------- Tombol ganti produk ----------
class _ProductPicker extends StatelessWidget {
  final VoidCallback onTap;
  const _ProductPicker({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primaryOf(context);
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    return SoftCard(
      onTap: onTap,
      radius: 8,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Icon(Icons.swap_horiz_rounded, color: primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Lihat produk lain',
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: textPrimary)),
          ),
          Icon(Icons.keyboard_arrow_down_rounded, color: textMuted, size: 20),
        ],
      ),
    );
  }
}

// ---------- Bar atas ----------
class _DetailBar extends StatelessWidget {
  const _DetailBar();

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimaryOf(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 16, 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        border: Border(
          bottom: BorderSide(color: AppColors.borderOf(context), width: 1),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: Icon(Icons.arrow_back_rounded, color: textPrimary, size: 22),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text('Detail Produk',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: textPrimary)),
          ),
        ],
      ),
    );
  }
}

// ---------- Baris status pemantauan ----------
class _MonitorRow extends StatelessWidget {
  final bool isMonitored;
  final VoidCallback onEdit;
  const _MonitorRow({required this.isMonitored, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final fg = isMonitored
        ? AppColors.successOf(context)
        : AppColors.textSecondaryOf(context);
    final bg = isMonitored
        ? AppColors.successBgOf(context)
        : AppColors.surfaceSecondaryOf(context);
    final border = AppColors.borderOf(context);
    final textPrimary = AppColors.textPrimaryOf(context);

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
              ),
              const SizedBox(width: 7),
              Text(
                isMonitored ? 'Pemantauan aktif' : 'Pemantauan nonaktif',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        OutlinedButton.icon(
          onPressed: onEdit,
          icon: Icon(Icons.edit_outlined, size: 15, color: textPrimary),
          label: Text('Edit',
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: textPrimary)),
          style: OutlinedButton.styleFrom(
            backgroundColor: AppColors.surfaceOf(context),
            side: BorderSide(color: border),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
            minimumSize: const Size(0, 34),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          ),
        ),
      ],
    );
  }
}

// ---------- Judul seksi ----------
class _SectionTitle extends StatelessWidget {
  final String title;
  final String? trailing;
  const _SectionTitle(this.title, {this.trailing});

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(title,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: textPrimary)),
          ),
          if (trailing != null)
            Text(trailing!, style: TextStyle(fontSize: 12, color: textMuted)),
        ],
      ),
    );
  }
}

// ---------- Kartu ringkasan produk ----------
class _SummaryCard extends StatelessWidget {
  final _ProductDetailData d;
  const _SummaryCard({required this.d});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = _statusStyle(context, d.status);
    final divisor = d.threshold > 0 ? d.threshold * 2 : 20;
    final ratio = (d.stock / divisor).clamp(0.0, 1.0);
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final secondaryBg = AppColors.surfaceSecondaryOf(context);
    final border = AppColors.borderOf(context);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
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
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 3.5, color: s.fg),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(d.name,
                                  style: TextStyle(
                                      fontSize: 16,
                                      height: 1.3,
                                      fontWeight: FontWeight.w700,
                                      color: textPrimary)),
                              const SizedBox(height: 2),
                              Text(d.category,
                                  style: TextStyle(
                                      fontSize: 12, color: textMuted)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: s.bg,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(s.label,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: s.fg)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text('Sisa stok saat ini',
                        style: TextStyle(fontSize: 12, color: textMuted)),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                              text: '${d.stock}',
                              style: TextStyle(
                                  fontSize: 28,
                                  height: 1.15,
                                  fontWeight: FontWeight.w700,
                                  color: d.stock == 0
                                      ? AppColors.dangerOf(context)
                                      : textPrimary)),
                          TextSpan(
                              text: ' ${d.unit}',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: textMuted)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: ratio.toDouble(),
                        minHeight: 6,
                        backgroundColor: secondaryBg,
                        valueColor: AlwaysStoppedAnimation(s.fg),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('Ambang batas restock: ${d.threshold} ${d.unit}',
                        style: TextStyle(fontSize: 12, color: textMuted)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Informasi perkiraan habis ----------
class _ForecastInfo extends StatelessWidget {
  final _ProductDetailData d;
  const _ForecastInfo({required this.d});

  @override
  Widget build(BuildContext context) {
    final days = d.daysLeft!;
    final isUrgent = days <= 3;
    final accent = isUrgent
        ? AppColors.dangerOf(context)
        : AppColors.warningOf(context);
    final accentBg = isUrgent
        ? AppColors.dangerBgOf(context)
        : AppColors.warningBgOf(context);
    final title = days == 0
        ? 'Stok sudah habis hari ini'
        : days == 1
            ? 'Stok akan habis besok'
            : 'Stok akan habis dalam $days hari';
    final dateText = days == 0 ? 'hari ini' : _long(_dayOffset(days));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accentBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              isUrgent
                  ? Icons.error_outline_rounded
                  : Icons.hourglass_bottom_rounded,
              color: Colors.white,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 14,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: isUrgent
                            ? accent
                            : AppColors.textPrimaryOf(context))),
                const SizedBox(height: 3),
                Text(
                    'Estimasi stok habis pada $dateText. '
                    'Lakukan restock sebelum stok kosong.',
                    style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: AppColors.textSecondaryOf(context))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoForecast extends StatelessWidget {
  const _NoForecast();

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textSecondaryOf(context);
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: muted, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
                'Belum ada prediksi stok untuk produk ini. Prediksi akan tersedia setelah ada data penjualan.',
                style: TextStyle(fontSize: 12.5, height: 1.4, color: muted)),
          ),
        ],
      ),
    );
  }
}

// ---------- Kartu grafik ----------
class _ChartCard extends StatelessWidget {
  final _ProductDetailData d;
  const _ChartCard({required this.d});

  @override
  Widget build(BuildContext context) {
    final days = d.daysLeft!;
    final horizon = math.max(4, math.min(14, days + 2));
    final pastDays = d.history.length - 1;

    final actualRange =
        '${_short(_dayOffset(-pastDays))} - ${_short(_dayOffset(0))}';
    final forecastRange =
        '${_short(_dayOffset(1))} - ${_short(_dayOffset(horizon))}';

    final primary = AppColors.primaryOf(context);
    final muted = AppColors.textSecondaryOf(context);
    final gridColor = AppColors.borderOf(context);
    final warningColor = AppColors.warningOf(context);

    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _Legend(color: muted, text: 'Aktual ($actualRange)'),
              _Legend(
                  color: primary,
                  text: 'Prediksi ($forecastRange)',
                  bold: true),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 220,
            child: TweenAnimationBuilder<double>(
              key: ValueKey(d.sku),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (_, progress, __) => CustomPaint(
                size: Size.infinite,
                painter: _StockChartPainter(
                  history: d.history,
                  stock: d.stock,
                  rate: d.rate,
                  daysLeft: days,
                  horizon: horizon,
                  depletionLabel:
                      days == 0 ? 'Hari ini' : _short(_dayOffset(days)),
                  progress: progress,
                  primaryColor: primary,
                  mutedColor: muted,
                  gridColor: gridColor,
                  warningColor: warningColor,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
              'Ini adalah perkiraan, bukan jaminan pasti. Stok bisa berubah sesuai penjualan sebenarnya.',
              style: TextStyle(fontSize: 12, height: 1.4, color: muted)),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String text;
  final bool bold;
  const _Legend({required this.color, required this.text, this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(text,
            style: TextStyle(
                fontSize: 12,
                fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
                color: bold
                    ? AppColors.textPrimaryOf(context)
                    : AppColors.textSecondaryOf(context))),
      ],
    );
  }
}

class _StockChartPainter extends CustomPainter {
  final List<int> history;
  final int stock, daysLeft, horizon;
  final double rate, progress;
  final String depletionLabel;
  final Color primaryColor;
  final Color mutedColor;
  final Color gridColor;
  final Color warningColor;

  const _StockChartPainter({
    required this.history,
    required this.stock,
    required this.rate,
    required this.daysLeft,
    required this.horizon,
    required this.depletionLabel,
    required this.progress,
    required this.primaryColor,
    required this.mutedColor,
    required this.gridColor,
    required this.warningColor,
  });

  void _dashed(Canvas canvas, Path path, Paint paint,
      {double dash = 7, double gap = 5}) {
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + dash, m.length)), paint);
        d += dash + gap;
      }
    }
  }

  TextPainter _tp(String t, TextStyle style) => TextPainter(
        text: TextSpan(text: t, style: style),
        textDirection: TextDirection.ltr,
      )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    const top = 26.0, bottomPad = 36.0, sideL = 8.0, sideR = 12.0;
    final chartBottom = size.height - bottomPad;
    final chartH = chartBottom - top;
    final past = history.length - 1;
    final totalDays = past + horizon;
    final maxV = math.max(math.max(history.reduce(math.max), stock), 1) * 1.15;

    double xOf(num day) =>
        sideL + (size.width - sideL - sideR) * (day + past) / totalDays;
    double yOf(double v) => top + chartH * (1 - v / maxV);

    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i < 2; i++) {
      final y = top + chartH * i / 2;
      canvas.drawLine(Offset(sideL, y), Offset(size.width - sideR, y), grid);
    }
    _dashed(
      canvas,
      Path()
        ..moveTo(sideL, chartBottom)
        ..lineTo(size.width - sideR, chartBottom),
      Paint()
        ..color = gridColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
      dash: 3,
      gap: 4,
    );
    final habis =
        _tp('Habis (0)', TextStyle(fontSize: 11, color: mutedColor));
    habis.paint(
        canvas,
        Offset(
            size.width - sideR - habis.width, chartBottom - habis.height - 5));

    final actualPts = [
      for (var i = 0; i <= past; i++)
        Offset(xOf(i - past), yOf(history[i].toDouble())),
    ];
    final actualLine = Path()..moveTo(actualPts.first.dx, actualPts.first.dy);
    for (final p in actualPts.skip(1)) {
      actualLine.lineTo(p.dx, p.dy);
    }
    final actualArea = Path.from(actualLine)
      ..lineTo(actualPts.last.dx, chartBottom)
      ..lineTo(actualPts.first.dx, chartBottom)
      ..close();
    canvas.drawPath(
      actualArea,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            mutedColor.withValues(alpha: 0.16),
            mutedColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTRB(sideL, top, size.width, chartBottom)),
    );
    canvas.drawPath(
      actualLine,
      Paint()
        ..color = mutedColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (final p in actualPts.take(actualPts.length - 1)) {
      canvas.drawCircle(p, 3.5, Paint()..color = mutedColor);
    }

    final tx = xOf(0);
    _dashed(
      canvas,
      Path()
        ..moveTo(tx, top - 4)
        ..lineTo(tx, chartBottom + 6),
      Paint()
        ..color = mutedColor.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
      dash: 4,
      gap: 4,
    );
    final hariIni =
        _tp('Hari Ini', TextStyle(fontSize: 11, color: mutedColor));
    hariIni.paint(canvas, Offset(tx + 6, 0));

    final effectiveRate =
        rate > 0 ? rate : (daysLeft > 0 ? stock / daysLeft : 0.0);
    final pts = [
      Offset(tx, yOf(stock.toDouble())),
      for (var d = 1; d <= horizon; d++)
        Offset(xOf(d), yOf(math.max(0.0, stock - effectiveRate * d))),
    ];
    final forecastLine = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      forecastLine.lineTo(p.dx, p.dy);
    }
    final forecastArea = Path.from(forecastLine)
      ..lineTo(pts.last.dx, chartBottom)
      ..lineTo(pts.first.dx, chartBottom)
      ..close();

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(
        tx - 1, 0, tx + (size.width - sideR - tx) * progress + 6, size.height));
    canvas.drawPath(
      forecastArea,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            primaryColor.withValues(alpha: 0.2),
            primaryColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTRB(tx, top, size.width, chartBottom)),
    );
    _dashed(
      canvas,
      forecastLine,
      Paint()
        ..color = primaryColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    canvas.drawCircle(pts.first, 6.5, Paint()..color = Colors.white);
    canvas.drawCircle(pts.first, 4.5, Paint()..color = primaryColor);

    if (daysLeft <= horizon && progress >= 0.999) {
      final p = Offset(xOf(daysLeft), chartBottom);
      canvas.drawCircle(p, 7, Paint()..color = Colors.white);
      canvas.drawCircle(p, 5, Paint()..color = warningColor);
      final label = _tp(
          depletionLabel,
          TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: warningColor));
      final x = (p.dx - label.width / 2)
          .clamp(0.0, size.width - label.width)
          .toDouble();
      label.paint(canvas, Offset(x, chartBottom + 12));
    }
  }

  @override
  bool shouldRepaint(covariant _StockChartPainter old) =>
      old.progress != progress ||
      old.stock != stock ||
      old.rate != rate ||
      old.horizon != horizon ||
      old.primaryColor != primaryColor ||
      old.mutedColor != mutedColor;
}

// ---------- Rekomendasi restock ----------
class _RecommendationCard extends StatelessWidget {
  final _ProductDetailData d;
  final VoidCallback onStockIn;
  const _RecommendationCard({required this.d, required this.onStockIn});

  InlineSpan _message(BuildContext context) {
    final base = TextStyle(
      fontSize: 13.5,
      height: 1.45,
      color: AppColors.textPrimaryOf(context),
    );
    final days = d.daysLeft;

    if (days == null) {
      return TextSpan(
        style: base,
        text: d.status == DetailStatus.pantau
            ? 'Stok rendah. Segera tambah stok sebelum habis.'
            : 'Belum ada prediksi stok habis. Catat stok masuk saat barang tiba.',
      );
    }
    if (d.status == DetailStatus.aman) {
      return TextSpan(
        style: base,
        text: 'Stok masih aman. Perkiraan cukup sampai $dateText.',
      );
    }

    final untilDeadline = days - d.leadDays;
    final when = untilDeadline <= 0 ? ' secepatnya' : ' sebelum $dateText';

    return TextSpan(
      style: base,
      children: [
        const TextSpan(text: 'Disarankan tambah '),
        TextSpan(
            text: '${d.restockQty} ${d.unit}',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        TextSpan(text: '$when.'),
      ],
    );
  }

  String get dateText {
    final days = d.daysLeft;
    if (days == null || days == 0) return 'hari ini';
    return _long(_dayOffset(days));
  }

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primaryOf(context);
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(Icons.verified_outlined, color: primary, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text.rich(_message(context))),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onStockIn,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
              label: const Text('Tambah Stok Masuk'),
              style: FilledButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size.fromHeight(44),
                textStyle:
                    const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Pergerakan stok terakhir ----------
class _MovesCard extends StatelessWidget {
  final _ProductDetailData d;
  const _MovesCard({required this.d});

  @override
  Widget build(BuildContext context) {
    if (d.moves.isEmpty) {
      return SoftCard(
        padding: const EdgeInsets.all(18),
        child: Center(
          child: Text(
            'Belum ada riwayat pergerakan stok untuk produk ini.',
            style: TextStyle(
                fontSize: 13, color: AppColors.textSecondaryOf(context)),
          ),
        ),
      );
    }

    final border = AppColors.borderOf(context);
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < d.moves.length; i++) ...[
            _MoveRow(move: d.moves[i], unit: d.unit),
            if (i != d.moves.length - 1)
              Divider(height: 1, thickness: 1, color: border),
          ],
        ],
      ),
    );
  }
}

class _MoveRow extends StatelessWidget {
  final StockMovementItem move;
  final String unit;
  const _MoveRow({required this.move, required this.unit});

  @override
  Widget build(BuildContext context) {
    final t = move.createdAt;
    final time =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final isSale = move.isOut;
    final isAdj = move.movementType == 'ADJUSTMENT';
    final title = isSale
        ? 'Penjualan'
        : isAdj
            ? 'Koreksi Stok'
            : 'Stok Masuk';
    final isPositive = isAdj ? move.stockAfter >= move.stockBefore : !isSale;
    final sign = isPositive ? '+' : '-';

    final accent = isAdj
        ? AppColors.primaryOf(context)
        : isSale
            ? AppColors.dangerOf(context)
            : AppColors.successOf(context);
    final accentBg = isAdj
        ? AppColors.primaryOf(context).withValues(alpha: 0.10)
        : isSale
            ? AppColors.dangerBgOf(context)
            : AppColors.successBgOf(context);
    final deltaColor =
        isPositive ? AppColors.successOf(context) : AppColors.dangerOf(context);
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accentBg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              isSale
                  ? Icons.north_east_rounded
                  : isAdj
                      ? Icons.sync_alt_rounded
                      : Icons.south_west_rounded,
              color: accent,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: textPrimary)),
                const SizedBox(height: 2),
                Text('${_short(t)}, $time',
                    style: TextStyle(fontSize: 12, color: textMuted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('$sign${move.quantity}',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: deltaColor)),
              const SizedBox(height: 2),
              Text('Sisa ${move.stockAfter} $unit',
                  style: TextStyle(fontSize: 11.5, color: textMuted)),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailProductPickerSheet extends StatefulWidget {
  final List<ProductOverview> products;
  final String selectedSku;

  const _DetailProductPickerSheet({
    required this.products,
    required this.selectedSku,
  });

  @override
  State<_DetailProductPickerSheet> createState() =>
      _DetailProductPickerSheetState();
}

class _DetailProductPickerSheetState extends State<_DetailProductPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final primary = AppColors.primaryOf(context);
    final secondaryBg = AppColors.surfaceSecondaryOf(context);
    final borderColor = AppColors.borderOf(context);

    final q = _query.trim().toLowerCase();
    final filtered = widget.products.where((p) {
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          (p.category?.toLowerCase().contains(q) ?? false);
    }).toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.72,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text('Pilih Produk',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: textPrimary)),
                  ),
                  Text('${filtered.length} produk',
                      style: TextStyle(fontSize: 12, color: textMuted)),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) => setState(() => _query = v),
                textAlignVertical: TextAlignVertical.center,
                style: TextStyle(fontSize: 13, color: textPrimary),
                decoration: InputDecoration(
                  hintText: 'Cari nama produk atau kategori...',
                  hintStyle: TextStyle(fontSize: 13, color: textMuted),
                  prefixIcon: Icon(Icons.search_rounded,
                      size: 18, color: textMuted),
                  prefixIconConstraints:
                      const BoxConstraints(minWidth: 38, minHeight: 40),
                  filled: true,
                  fillColor: secondaryBg,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: filtered.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text('Produk tidak ditemukan.',
                              style: TextStyle(fontSize: 13, color: textMuted)),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (_, idx) {
                          final p = filtered[idx];
                          final selected = p.stockCode == widget.selectedSku;
                          final isOut = p.currentStock <= 0;
                          final isLow = !isOut &&
                              p.currentStock <= p.reorderThreshold;

                          return InkWell(
                            onTap: () => Navigator.pop(context, p.stockCode),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppColors.primaryTintOf(context)
                                    : secondaryBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: selected ? primary : borderColor,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          p.category ?? 'Umum',
                                          style: TextStyle(
                                              fontSize: 12, color: textMuted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isOut
                                          ? AppColors.dangerBgOf(context)
                                          : isLow
                                              ? AppColors.warningBgOf(context)
                                              : AppColors.successBgOf(context),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      '${p.currentStock} ${p.unit}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: isOut
                                            ? AppColors.dangerOf(context)
                                            : isLow
                                                ? AppColors.warningOf(context)
                                                : AppColors.successOf(context),
                                      ),
                                    ),
                                  ),
                                  if (selected) ...[
                                    const SizedBox(width: 8),
                                    Icon(Icons.check_circle_rounded,
                                        size: 18, color: primary),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
