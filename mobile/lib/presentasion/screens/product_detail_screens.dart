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
import 'profile_screens.dart';

// ---------- Warna tambahan khusus halaman ini ----------
const _kRedText = Color(0xFFB91C1C);
const _kRedBg = Color(0xFFFEE2E2);
const _kBrown = Color(0xFF9A3412);
const _kOrangeBg = Color(0xFFFFEDE0);
const _kGreen = Color(0xFF15803D);
const _kGreenBg = Color(0xFFDCFCE7);
const _kGrey = Color(0xFF334155);
const _kBox = Color(0xFFEFF2FB);
const _kInBg = Color(0xFFDDE5FF);
const _kInFg = Color(0xFF1D4ED8);
const _kDivider = Color(0x12000000);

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

({String label, Color fg, Color bg}) _statusStyle(DetailStatus s) {
  switch (s) {
    case DetailStatus.habis:
      return (label: 'Stok habis', fg: _kRedText, bg: _kRedBg);
    case DetailStatus.restock:
      return (label: 'Segera restock', fg: _kBrown, bg: _kOrangeBg);
    case DetailStatus.pantau:
      return (label: 'Perlu dipantau', fg: _kGrey, bg: AppColors.chip);
    case DetailStatus.aman:
      return (label: 'Stok aman', fg: _kGreen, bg: _kGreenBg);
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
          backgroundColor: isError ? _kRedText : null,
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
              const Icon(Icons.error_outline_rounded,
                  size: 48, color: _kRedText),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: AppColors.textMuted),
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
    return SoftCard(
      onTap: onTap,
      radius: 6,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: const Row(
        children: [
          Icon(Icons.swap_horiz_rounded, color: AppColors.primary),
          SizedBox(width: 12),
          Expanded(
            child: Text('Lihat produk lain',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark)),
          ),
          Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textMuted),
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
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 20, 10),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
              color: AppColors.shadow, blurRadius: 10, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back_rounded,
                color: AppColors.textDark, size: 26),
          ),
          const SizedBox(width: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.asset(
              'assets/images/logo.png',
              width: 28,
              height: 28,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('Detail Produk',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark)),
          ),
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreens()),
            ),
            child: const CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primary,
              child: Icon(Icons.person_outline_rounded, color: Colors.white),
            ),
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
    return Row(
      children: [
        const SizedBox(width: 4),
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: isMonitored ? AppColors.primary : AppColors.hint,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            isMonitored
                ? 'STATUS PEMANTAUAN AKTIF'
                : 'PEMANTAUAN NONAKTIF',
            style: const TextStyle(
              fontSize: 13,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w500,
              color: AppColors.textMuted,
            ),
          ),
        ),
        Material(
          color: AppColors.chip,
          borderRadius: BorderRadius.circular(6),
          child: InkWell(
            onTap: onEdit,
            borderRadius: BorderRadius.circular(6),
            child: const SizedBox(
              width: 46,
              height: 46,
              child: Icon(Icons.edit_outlined,
                  size: 22, color: AppColors.textDark),
            ),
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
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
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
    final s = _statusStyle(d.status);
    final divisor = d.threshold > 0 ? d.threshold * 2 : 20;
    final ratio = (d.stock / divisor).clamp(0.0, 1.0);
    final barColor = d.status == DetailStatus.aman ? _kGreen : s.fg;
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);

    return SoftCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(d.name,
                    style: TextStyle(
                        fontSize: 16,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: textPrimary)),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: s.bg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(s.label,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: s.fg)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('${d.sku}  •  ${d.category}',
              style: TextStyle(fontSize: 12, color: textMuted)),
          const SizedBox(height: 12),
          const Text('Sisa Stok Saat Ini',
              style: TextStyle(fontSize: 14, color: AppColors.textMuted)),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                    text: '${d.stock}',
                    style: TextStyle(
                        fontSize: 44,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        color: d.stock == 0 ? _kRedText : AppColors.textDark)),
                TextSpan(
                    text: ' ${d.unit}',
                    style: const TextStyle(
                        fontSize: 20, color: AppColors.textMuted)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ratio.toDouble(),
              minHeight: 8,
              backgroundColor: AppColors.chip,
              valueColor: AlwaysStoppedAnimation(barColor),
            ),
          ),
          const SizedBox(height: 8),
          Text('Ambang batas restock: ${d.threshold} ${d.unit}',
              style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
        ],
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
    final title = days == 0
        ? 'Stok sudah habis hari ini'
        : days == 1
            ? 'Stok akan habis besok'
            : 'Stok akan habis dalam $days hari';
    final dateText = days == 0 ? 'hari ini' : _long(_dayOffset(days));

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isUrgent ? _kRedBg : _kBox,
        borderRadius: BorderRadius.circular(8),
        border: isUrgent ? Border.all(color: _kRedText, width: 1) : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isUrgent ? _kRedText : _kBrown,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              isUrgent ? Icons.error_outline_rounded : Icons.hourglass_bottom_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 15,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: isUrgent
                            ? _kRedText
                            : AppColors.textPrimaryOf(context))),
                const SizedBox(height: 4),
                Text(
                    'Estimasi stok habis pada $dateText. '
                    'Lakukan restock sebelum stok kosong.',
                    style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _kBox,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: AppColors.textMuted),
          SizedBox(width: 12),
          Expanded(
            child: Text(
                'Belum ada prediksi stok untuk produk ini. Prediksi akan tersedia setelah ada data penjualan.',
                style: TextStyle(
                    fontSize: 14, height: 1.4, color: AppColors.textMuted)),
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

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 18,
            runSpacing: 6,
            children: [
              _Legend(
                  color: AppColors.textMuted, text: 'Aktual ($actualRange)'),
              _Legend(
                  color: AppColors.primary,
                  text: 'Prediksi ($forecastRange)',
                  bold: true),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 230,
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
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
              'Ini adalah perkiraan, bukan jaminan pasti. Stok bisa berubah sesuai penjualan sebenarnya.',
              style: TextStyle(
                  fontSize: 13, height: 1.4, color: AppColors.textMuted)),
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
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(text,
            style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
                color: bold ? AppColors.textDark : AppColors.textMuted)),
      ],
    );
  }
}

class _StockChartPainter extends CustomPainter {
  final List<int> history;
  final int stock, daysLeft, horizon;
  final double rate, progress;
  final String depletionLabel;

  const _StockChartPainter({
    required this.history,
    required this.stock,
    required this.rate,
    required this.daysLeft,
    required this.horizon,
    required this.depletionLabel,
    required this.progress,
  });

  static const _grid = Color(0x14000000);
  static const _line = Color(0xFF475569);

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
      ..color = _grid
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
        ..color = _grid
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
      dash: 3,
      gap: 4,
    );
    final habis = _tp(
        'Habis (0)', const TextStyle(fontSize: 12, color: AppColors.textMuted));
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
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x26475569), Color(0x00475569)],
        ).createShader(Rect.fromLTRB(sideL, top, size.width, chartBottom)),
    );
    canvas.drawPath(
      actualLine,
      Paint()
        ..color = _line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (final p in actualPts.take(actualPts.length - 1)) {
      canvas.drawCircle(p, 3.5, Paint()..color = _line);
    }

    final tx = xOf(0);
    _dashed(
      canvas,
      Path()
        ..moveTo(tx, top - 4)
        ..lineTo(tx, chartBottom + 6),
      Paint()
        ..color = const Color(0x80475569)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
      dash: 4,
      gap: 4,
    );
    final hariIni = _tp(
        'Hari Ini', const TextStyle(fontSize: 12, color: AppColors.textMuted));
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
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x332563EB), Color(0x002563EB)],
        ).createShader(Rect.fromLTRB(tx, top, size.width, chartBottom)),
    );
    _dashed(
      canvas,
      forecastLine,
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    canvas.drawCircle(pts.first, 6.5, Paint()..color = Colors.white);
    canvas.drawCircle(pts.first, 4.5, Paint()..color = AppColors.primary);

    if (daysLeft <= horizon && progress >= 0.999) {
      final p = Offset(xOf(daysLeft), chartBottom);
      canvas.drawCircle(p, 7, Paint()..color = Colors.white);
      canvas.drawCircle(p, 5, Paint()..color = _kBrown);
      final label = _tp(
          depletionLabel,
          const TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700, color: _kBrown));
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
      old.horizon != horizon;
}

// ---------- Rekomendasi restock ----------
class _RecommendationCard extends StatelessWidget {
  final _ProductDetailData d;
  final VoidCallback onStockIn;
  const _RecommendationCard({required this.d, required this.onStockIn});

  InlineSpan _message() {
    const base =
        TextStyle(fontSize: 16, height: 1.5, color: AppColors.textDark);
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
        text:
            'Stok masih aman. Perkiraan cukup sampai $dateText.',
      );
    }

    final untilDeadline = days - d.leadDays;
    final when = untilDeadline <= 0
        ? ' secepatnya'
        : ' sebelum $dateText';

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
    return SoftCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(Icons.verified_outlined,
                    color: AppColors.primary, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text.rich(_message())),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onStockIn,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
              label: const Text('Tambah Stok Masuk'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size.fromHeight(44),
                textStyle:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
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
      return const SoftCard(
        padding: EdgeInsets.all(20),
        child: Center(
          child: Text(
            'Belum ada riwayat pergerakan stok untuk produk ini.',
            style: TextStyle(fontSize: 14, color: AppColors.textMuted),
          ),
        ),
      );
    }

    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < d.moves.length; i++) ...[
            _MoveRow(move: d.moves[i], unit: d.unit),
            if (i != d.moves.length - 1)
              const Divider(height: 1, thickness: 1, color: _kDivider),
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
    final sign = isSale
        ? '-'
        : isAdj
            ? (move.stockAfter >= move.stockBefore ? '+' : '-')
            : '+';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: isSale || isAdj ? AppColors.chip : _kInBg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              isSale
                  ? Icons.shopping_bag_outlined
                  : isAdj
                      ? Icons.tune_rounded
                      : Icons.move_to_inbox_outlined,
              color: isSale || isAdj ? AppColors.textDark : _kInFg,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textDark)),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isSale ? _kRedBg : _kInBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('$sign${move.quantity} $unit',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isSale ? _kRedText : _kInFg)),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text('${_short(t)}, $time',
                    style: const TextStyle(
                        fontSize: 14, color: AppColors.textMuted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text('Sisa',
                  style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
              Text('${move.stockAfter} $unit',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimaryOf(context))),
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
          p.stockCode.toLowerCase().contains(q);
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
                style: TextStyle(fontSize: 13, color: textPrimary),
                decoration: InputDecoration(
                  hintText: 'Cari nama atau SKU...',
                  hintStyle: TextStyle(fontSize: 13, color: textMuted),
                  prefixIcon: Icon(Icons.search_rounded,
                      size: 18, color: textMuted),
                  filled: true,
                  fillColor: secondaryBg,
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                                          '${p.stockCode}  •  ${p.category ?? "Umum"}',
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
                                          ? _kRedBg
                                          : isLow
                                              ? _kOrangeBg
                                              : _kGreenBg,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${p.currentStock} ${p.unit}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: isOut
                                            ? _kRedText
                                            : isLow
                                                ? _kBrown
                                                : _kGreen,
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
