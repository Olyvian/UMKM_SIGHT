import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/dashboard/data/models/home_data.dart';
import '../../features/dashboard/data/repositories/dashboard_repository.dart';
import '../../features/notifications/data/repositories/notification_repository.dart';
import '../../features/notifications/presentation/pages/notifications_page.dart';
import '../../features/products/data/models/product_overview.dart';
import '../../features/products/data/repositories/product_repository.dart';
import '../../features/products/presentation/widgets/product_detail_popup.dart';
import '../widgets/app_shell.dart';
import '../widgets/sale_entry_sheet.dart';
import '../widgets/stock_in_sheet.dart';
import '../widgets/top_alert_banner.dart';
import 'product_detail_screens.dart';
import 'product_screens.dart';
import 'transaction_screens.dart';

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

class _HomePayload {
  const _HomePayload({required this.home, required this.products});

  final HomeData home;
  final List<ProductOverview> products;
}

// =====================================================================
class HomeScreens extends StatefulWidget {
  const HomeScreens({super.key});

  @override
  State<HomeScreens> createState() => _HomeScreensState();
}

class _HomeScreensState extends State<HomeScreens> {
  late final DashboardRepository _repository;
  late final ProductRepository _productRepository;
  late Future<_HomePayload> _homeFuture;

  /// Data terakhir yang berhasil dimuat. Dipakai sebagai `initialData`
  /// supaya saat menyegarkan, isi beranda tetap tampil (tidak berkedip
  /// menjadi spinner) sampai data baru tiba.
  _HomePayload? _lastData;

  @override
  void initState() {
    super.initState();
    _repository = context.read<DashboardRepository>();
    _productRepository = context.read<ProductRepository>();
    _homeFuture = _load();
  }

  Future<_HomePayload> _load() async {
    final results = await Future.wait([
      _repository.fetchHome(),
      _productRepository.fetchProducts(),
    ]);
    final home = results[0] as HomeData;
    final products = (results[1] as List<ProductOverview>)
        .where((p) => p.isActive)
        .toList();
    final payload = _HomePayload(home: home, products: products);
    _lastData = payload;
    return payload;
  }

  void _reload() {
    setState(() {
      _homeFuture = _load();
    });
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() => _homeFuture = future);
    try {
      await future;
    } catch (_) {
      // Pesan galat ditampilkan oleh FutureBuilder.
    }
  }

  void _openProducts() {
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const ProductScreens(),
        transitionDuration: Duration.zero,
      ),
    );
  }

  void _openTransactions() {
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const TransactionScreens(),
        transitionDuration: Duration.zero,
      ),
    );
  }

  Future<void> _openProductDetail(ProductOverview product) async {
    final action = await showProductDetailPopup(
      context,
      product: product,
      showEdit: false,
      showStockIn: true,
    );
    if (!mounted || action == null) return;

    if (action == ProductPopupAction.fullDetail) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ProductDetailScreens(sku: product.stockCode),
        ),
      );
      if (mounted) _reload();
      return;
    }

    if (action == ProductPopupAction.stockIn) {
      final result = await showStockInSheet(
        context,
        products: [
          StockInProduct(
            id: product.id,
            name: product.name,
            unit: product.unit,
            currentStock: product.currentStock,
          ),
        ],
      );
      if (result == null || !mounted) return;
      try {
        await _productRepository.recordStockIn(
          productId: product.id,
          quantity: result.quantity,
          note: result.note,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Stok masuk ${result.quantity} ${product.unit} ${product.name} tersimpan.',
              ),
            ),
          );
        _reload();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Gagal mencatat stok masuk: $e'),
              backgroundColor: AppColors.dangerOf(context),
            ),
          );
      }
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
            const AppTopBar(),
            Expanded(
              child: FutureBuilder<_HomePayload>(
                future: _homeFuture,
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

                  final payload = snapshot.data!;
                  final data = payload.home;
                  final activeProducts = payload.products;

                  return RefreshIndicator(
                    onRefresh: _refresh,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      children: [
                        const _StoreInfoCard(),
                        const SizedBox(height: 12),
                        _StatRow(summary: data.summary),
                        const SizedBox(height: 12),
                        _ActionButtons(onDataChanged: _reload),
                        if (activeProducts.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          _SectionHeader(
                            title: 'Daftar Produk',
                            action: 'Lihat Semua',
                            onAction: _openProducts,
                          ),
                          const SizedBox(height: 8),
                          _ProductAutoCarousel(
                            products: activeProducts,
                            onTapProduct: _openProductDetail,
                          ),
                        ],
                        const SizedBox(height: 16),
                        _SectionHeader(
                          title: 'Perlu Perhatian',
                          subtitle:
                              'Prioritas restock berdasarkan perkiraan habis',
                          action: 'Lihat Semua',
                          onAction: _openProducts,
                        ),
                        const SizedBox(height: 10),
                        if (data.attention.isEmpty)
                          const _EmptyHint(
                            icon: Icons.check_circle_outline,
                            message: 'Semua stok dalam kondisi aman.',
                          )
                        else
                          for (final product in data.attention)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _ProductCard(
                                product: product,
                                onTap: () => _openProductDetail(product),
                              ),
                            ),
                        const SizedBox(height: 10),
                        _SectionHeader(
                          title: 'Aktivitas Terbaru',
                          action: 'Lihat Semua',
                          onAction: _openTransactions,
                        ),
                        const SizedBox(height: 10),
                        if (data.activities.isEmpty)
                          const _EmptyHint(
                            icon: Icons.history,
                            message: 'Belum ada aktivitas stok.',
                          )
                        else
                          for (final activity in data.activities)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _ActivityCard(activity: activity),
                            ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppBottomNav(current: 0),
    );
  }
}

// ---------- Kartu dasar (adaptif Light & Dark Mode) ----------
class _SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;

  const _SoftCard({
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.onTap,
    this.backgroundColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: padding,
      radius: 6,
      onTap: onTap,
      backgroundColor: backgroundColor,
      borderColor: borderColor,
      child: child,
    );
  }
}

// ---------- Kartu Informasi Toko (Hero Banner Berwarna) ----------
class _StoreInfoCard extends StatelessWidget {
  const _StoreInfoCard();

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthBloc bloc) => bloc.state.user);
    final ownerName = (user?.name.trim().isNotEmpty ?? false)
        ? user!.name.trim()
        : 'Pemilik Toko';
    final store = user?.store;
    final storeName = (store?.storeName.trim().isNotEmpty ?? false)
        ? store!.storeName.trim()
        : 'Toko Saya';
    final category = store?.category?.trim();
    final address = store?.address?.trim();
    final hasMeta = (category != null && category.isNotEmpty) ||
        (address != null && address.isNotEmpty);

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.primary,
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.22),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -24,
              top: -28,
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            Positioned(
              right: 36,
              bottom: -36,
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Halo, $ownerName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.82),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    storeName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  if (hasMeta) ...[
                    const SizedBox(height: 5),
                    Text(
                      [
                        if (category != null && category.isNotEmpty) category,
                        if (address != null && address.isNotEmpty) address,
                      ].join('  •  '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Carousel Produk Otomatis ----------
class _ProductAutoCarousel extends StatefulWidget {
  const _ProductAutoCarousel({
    required this.products,
    required this.onTapProduct,
  });

  final List<ProductOverview> products;
  final ValueChanged<ProductOverview> onTapProduct;

  @override
  State<_ProductAutoCarousel> createState() => _ProductAutoCarouselState();
}

class _ProductAutoCarouselState extends State<_ProductAutoCarousel> {
  late final PageController _controller;
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: 0.88);
    _startAutoSlide();
  }

  void _startAutoSlide() {
    _timer?.cancel();
    if (widget.products.length <= 1) return;
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_page + 1) % widget.products.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void didUpdateWidget(covariant _ProductAutoCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.products.length != widget.products.length) {
      if (_page >= widget.products.length) _page = 0;
      _startAutoSlide();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primaryOf(context);
    final borderColor = AppColors.borderOf(context);
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final itemCount = widget.products.length;
    final dotCount = itemCount > 7 ? 7 : itemCount;

    return Column(
      children: [
        SizedBox(
          height: 98,
          child: PageView.builder(
            controller: _controller,
            padEnds: false,
            itemCount: itemCount,
            onPageChanged: (index) => setState(() => _page = index),
            itemBuilder: (context, index) {
              final product = widget.products[index];
              final style = _statusStyle(context, product.status);
              return Padding(
                padding: EdgeInsets.only(right: index == itemCount - 1 ? 0 : 8),
                child: _SoftCard(
                  padding: const EdgeInsets.all(12),
                  onTap: () => widget.onTapProduct(product),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: style.bg,
                            border: Border.all(
                              color: style.fg.withValues(alpha: 0.2),
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: product.imageUrl != null
                              ? Image.network(
                                  product.imageUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Icon(
                                    Icons.inventory_2_outlined,
                                    size: 22,
                                    color: style.fg,
                                  ),
                                )
                              : Icon(
                                  Icons.inventory_2_outlined,
                                  size: 22,
                                  color: style.fg,
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _Pill(
                              text: style.label,
                              bg: style.bg,
                              fg: style.fg,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              product.name,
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
                              '${product.currentStock} ${product.unit}'
                              '${product.category != null && product.category!.trim().isNotEmpty ? '  •  ${product.category!.trim()}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: textMuted),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: textMuted,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (itemCount > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < dotCount; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: (_page % dotCount) == i ? 16 : 5,
                  height: 5,
                  margin: const EdgeInsets.symmetric(horizontal: 2.5),
                  decoration: BoxDecoration(
                    color: (_page % dotCount) == i ? primary : borderColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

// ---------- Kartu statistik ----------
class _StatRow extends StatelessWidget {
  const _StatRow({required this.summary});

  final HomeSummary summary;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            value: '${summary.activeItems}',
            label: 'Item aktif',
            color: AppColors.textPrimaryOf(context),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatCard(
            value: '${summary.needRestock}',
            label: 'Perlu restock',
            color: AppColors.warningOf(context),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatCard(
            value: '${summary.outOfStock}',
            label: 'Stok habis',
            color: AppColors.dangerOf(context),
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String value, label;
  final Color color;
  const _StatCard({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return _SoftCard(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondaryOf(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Tombol aksi ----------
class _ActionButtons extends StatefulWidget {
  const _ActionButtons({required this.onDataChanged});

  final VoidCallback onDataChanged;

  @override
  State<_ActionButtons> createState() => _ActionButtonsState();
}

class _ActionButtonsState extends State<_ActionButtons> {
  bool _busy = false;

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.dangerOf(context) : null,
        ),
      );
  }

  String _errorText(Object error, String fallback) {
    if (error is ProductFailure) return error.message;
    return '$fallback $error';
  }

  Future<List<ProductOverview>> _loadActiveProducts(
    ProductRepository repository,
  ) async {
    final products = await repository.fetchProducts();
    return products.where((product) => product.isActive).toList();
  }

  Future<void> _recordSale() async {
    if (_busy) return;
    final repository = context.read<ProductRepository>();
    setState(() => _busy = true);
    try {
      final products = (await _loadActiveProducts(repository))
          .where((product) => product.currentStock > 0)
          .toList();
      if (!mounted) return;
      if (products.isEmpty) {
        _showMessage(
          'Belum ada produk aktif yang stoknya tersedia.',
          isError: true,
        );
        return;
      }

      final result = await showSaleEntrySheet(
        context,
        products: [
          for (final product in products)
            SaleEntryProduct(
              id: product.id,
              name: product.name,
              unit: product.unit,
              availableStock: product.currentStock,
            ),
        ],
      );
      if (result == null || !mounted) return;

      final productId = result.product.id;
      if (productId == null) {
        _showMessage(
          'Produk tidak dikenali. Muat ulang beranda.',
          isError: true,
        );
        return;
      }

      await repository.recordSale(
        productId: productId,
        quantity: result.quantity,
        transactionDate: result.dateTime,
      );
      if (!mounted) return;

      _showMessage(
        'Penjualan ${result.quantity} ${result.product.unit} '
        '${result.product.name} tersimpan.',
      );

      final soldProduct =
          products.firstWhere((product) => product.id == productId);
      final remaining = soldProduct.currentStock - result.quantity;
      final minStock = soldProduct.reorderThreshold;
      final isLow = soldProduct.isMonitored && remaining <= minStock;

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

      widget.onDataChanged();
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        _errorText(error, 'Gagal mencatat penjualan:'),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recordStockIn() async {
    if (_busy) return;
    final repository = context.read<ProductRepository>();
    setState(() => _busy = true);
    try {
      final products = await _loadActiveProducts(repository);
      if (!mounted) return;
      if (products.isEmpty) {
        _showMessage(
          'Belum ada produk aktif. Tambahkan produk lebih dulu.',
          isError: true,
        );
        return;
      }

      final result = await showStockInSheet(
        context,
        products: [
          for (final product in products)
            StockInProduct(
              id: product.id,
              name: product.name,
              unit: product.unit,
              currentStock: product.currentStock,
            ),
        ],
      );
      if (result == null || !mounted) return;

      final productId = result.product.id;
      if (productId == null) {
        _showMessage(
          'Produk tidak dikenali. Muat ulang beranda.',
          isError: true,
        );
        return;
      }

      await repository.recordStockIn(
        productId: productId,
        quantity: result.quantity,
      );
      if (!mounted) return;

      _showMessage(
        'Stok masuk ${result.quantity} ${result.product.unit} '
        '${result.product.name} tersimpan.',
      );
      widget.onDataChanged();
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        _errorText(error, 'Gagal mencatat stok masuk:'),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimaryOf(context);
    final muted = AppColors.textSecondaryOf(context);

    return Row(
      children: [
        Expanded(
          child: _SoftCard(
            onTap: _busy ? null : _recordSale,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _busy
                      ? Icons.hourglass_top_rounded
                      : Icons.receipt_long_outlined,
                  size: 18,
                  color: _busy ? muted : textPrimary,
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
                      color: _busy ? muted : textPrimary,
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
            color: _busy
                ? AppColors.surfaceSecondaryOf(context)
                : AppColors.primary,
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              onTap: _busy ? null : _recordStockIn,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _busy
                          ? Icons.hourglass_top_rounded
                          : Icons.add_circle_outline_rounded,
                      size: 18,
                      color: _busy ? muted : Colors.white,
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
                          color: _busy ? muted : Colors.white,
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

// ---------- Judul seksi ----------
class _SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String action;
  final VoidCallback? onAction;

  const _SectionHeader({
    required this.title,
    this.subtitle,
    required this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final primary = AppColors.primaryOf(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 12,
                    color: textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (onAction != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
              child: Text(
                action,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: primary,
                ),
              ),
            ),
          )
        else
          Text(
            action,
            style: TextStyle(fontSize: 12, color: textMuted),
          ),
      ],
    );
  }
}

// ---------- Kartu produk perlu perhatian (beranda) ----------
class _ProductCard extends StatelessWidget {
  final ProductOverview product;
  final VoidCallback onTap;
  const _ProductCard({required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final style = _statusStyle(context, product.status);
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final accentColor = switch (product.status) {
      ProductStockStatus.outOfStock => AppColors.dangerOf(context),
      ProductStockStatus.restock => AppColors.warningOf(context),
      ProductStockStatus.monitor => AppColors.primaryOf(context),
      ProductStockStatus.safe => AppColors.successOf(context),
    };

    return _SoftCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 3.5, color: accentColor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Pill(text: style.label, bg: style.bg, fg: style.fg),
                          const SizedBox(height: 5),
                          Text(
                            product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Sisa ${product.currentStock} ${product.unit}  •  ${_etaText(product)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: product.status ==
                                      ProductStockStatus.outOfStock
                                  ? AppColors.dangerOf(context)
                                  : textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.chevron_right_rounded,
                        size: 20, color: textMuted),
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

// ---------- Kartu aktivitas ----------
class _ActivityCard extends StatelessWidget {
  final StockActivity activity;
  const _ActivityCard({required this.activity});

  @override
  Widget build(BuildContext context) {
    final isOut = activity.movementType == 'OUT';
    final isIn = activity.movementType == 'IN';
    final isOutOfStock = activity.stockAfter == 0;
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final fg = isOut
        ? AppColors.dangerOf(context)
        : isIn
            ? AppColors.successOf(context)
            : textMuted;
    final iconBg = isOut
        ? AppColors.dangerBgOf(context)
        : isIn
            ? AppColors.successBgOf(context)
            : AppColors.surfaceSecondaryOf(context);
    final sign = isOut ? '-' : (isIn ? '+' : '');

    return _SoftCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              _activityIcon(activity.movementType),
              color: fg,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        activity.productName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$sign${activity.quantity}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _formatActivityTime(activity.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: textMuted),
                      ),
                    ),
                    Text(
                      isOutOfStock
                          ? 'Habis'
                          : 'Sisa ${activity.stockAfter} ${activity.unit}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            isOutOfStock ? FontWeight.w600 : FontWeight.w400,
                        color: isOutOfStock
                            ? AppColors.dangerOf(context)
                            : textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Label kecil (badge radius 4px, selaras halaman lain) ----------
class _Pill extends StatelessWidget {
  final String text;
  final Color bg, fg;
  const _Pill({
    required this.text,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

// ---------- Kondisi kosong & galat ----------
class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          Icon(icon, size: 32, color: AppColors.textHintOf(context)),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondaryOf(context),
            ),
          ),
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              color: AppColors.dangerOf(context),
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              'Beranda belum dapat dimuat',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimaryOf(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondaryOf(context)),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Pemetaan status & prediksi ke tampilan ----------
class _StatusStyle {
  const _StatusStyle(this.label, this.bg, this.fg);

  final String label;
  final Color bg;
  final Color fg;
}

_StatusStyle _statusStyle(BuildContext context, ProductStockStatus status) {
  switch (status) {
    case ProductStockStatus.outOfStock:
      return _StatusStyle(
        'Stok habis',
        AppColors.dangerBgOf(context),
        AppColors.dangerOf(context),
      );
    case ProductStockStatus.restock:
      return _StatusStyle(
        'Segera restock',
        AppColors.warningBgOf(context),
        AppColors.warningOf(context),
      );
    case ProductStockStatus.monitor:
      return _StatusStyle(
        'Perlu dipantau',
        AppColors.surfaceSecondaryOf(context),
        AppColors.textSecondaryOf(context),
      );
    case ProductStockStatus.safe:
      return _StatusStyle(
        'Stok aman',
        AppColors.successBgOf(context),
        AppColors.successOf(context),
      );
  }
}

String _etaText(ProductOverview product) {
  final days = product.daysUntilStockout;
  if (days == null) return 'Prediksi belum tersedia';
  if (days <= 0) return 'Habis: Hari ini';
  return 'Habis dlm $days hari';
}

IconData _activityIcon(String movementType) {
  return switch (movementType) {
    'OUT' => Icons.north_east_rounded,
    'IN' => Icons.south_west_rounded,
    _ => Icons.sync_alt_rounded,
  };
}

String _formatActivityTime(DateTime time) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final date = DateTime(time.year, time.month, time.day);
  final clock = '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  final day = switch (today.difference(date).inDays) {
    0 => 'Hari ini',
    1 => 'Kemarin',
    _ => '${time.day} ${_months[time.month - 1]} ${time.year}',
  };

  return '$day, $clock WIB';
}
