import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../features/products/data/models/category_option.dart';
import '../../features/products/data/models/product_overview.dart';
import '../../features/products/data/repositories/product_repository.dart';
import '../../features/products/presentation/widgets/category_manager_sheet.dart';
import '../../features/products/presentation/widgets/product_detail_popup.dart';
import '../../features/products/presentation/widgets/product_form_dialog.dart';
import '../../features/products/presentation/widgets/stock_adjustment_dialog.dart';
import '../../features/products/presentation/widgets/stock_in_dialog.dart';
import '../widgets/app_shell.dart';
import 'product_detail_screens.dart';

// =====================================================================
class ProductScreens extends StatefulWidget {
  const ProductScreens({super.key});

  @override
  State<ProductScreens> createState() => _ProductScreensState();
}

class _ProductScreensState extends State<ProductScreens> {
  final _searchCtrl = TextEditingController();
  String _filter = 'Semua';
  String? _selectedCategory;
  late final ProductRepository _productRepository;
  late Future<List<ProductOverview>> _productsFuture;
  bool _isWorking = false;

  static const _filters = ['Semua', 'Stok aman', 'Perlu restock', 'Stok habis'];

  @override
  void initState() {
    super.initState();
    _productRepository = context.read<ProductRepository>();
    _productsFuture = _productRepository.fetchProducts();
  }

  void _refreshProducts() {
    setState(() {
      _productsFuture = _productRepository.fetchProducts();
    });
  }

  bool _matchFilter(ProductOverview product) {
    switch (_filter) {
      case 'Stok aman':
        return product.status == ProductStockStatus.safe;
      case 'Perlu restock':
        return product.status == ProductStockStatus.restock ||
            product.status == ProductStockStatus.monitor;
      case 'Stok habis':
        return product.status == ProductStockStatus.outOfStock;
      default:
        return true;
    }
  }

  Future<void> _mutate({
    required Future<void> Function() operation,
    required String successMessage,
  }) async {
    if (_isWorking) return;
    setState(() => _isWorking = true);
    try {
      await operation();
      if (!mounted) return;
      _refreshProducts();
      _showMessage(successMessage);
    } catch (error) {
      if (!mounted) return;
      final message = error is ProductFailure
          ? error.message
          : 'Operasi produk gagal: $error';
      _showMessage(message, isError: true);
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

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

  Future<void> _editProduct([ProductOverview? product]) async {
    if (_isWorking) return;
    var categories = const <CategoryOption>[];
    try {
      categories = await _productRepository.fetchCategories();
    } catch (error) {
      if (!mounted) return;
      final message = error is ProductFailure
          ? error.message
          : 'Gagal memuat kategori produk: $error';
      _showMessage(message, isError: true);
      return;
    }
    if (!mounted) return;
    final form = await showProductFormDialog(
      context,
      product: product,
      categories: categories,
    );
    if (form == null) return;

    await _mutate(
      operation: () => _saveProduct(product, form),
      successMessage: product == null
          ? 'Produk berhasil ditambahkan.'
          : 'Produk diperbarui.',
    );
  }

  Future<void> _openProductDetail(ProductOverview product) async {
    final action = await showProductDetailPopup(
      context,
      product: product,
      showEdit: true,
      showStockIn: true,
    );
    if (!mounted || action == null) return;

    switch (action) {
      case ProductPopupAction.edit:
        await _editProduct(product);
      case ProductPopupAction.stockIn:
        await _recordStockIn(product);
      case ProductPopupAction.fullDetail:
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailScreens(sku: product.stockCode),
          ),
        );
        if (mounted) _refreshProducts();
    }
  }

  Future<void> _openCategoryManager() async {
    if (_isWorking) return;
    await showCategoryManagerSheet(
      context,
      repository: _productRepository,
      onChanged: () {
        if (mounted) _refreshProducts();
      },
    );
  }

  Future<void> _saveProduct(
    ProductOverview? product,
    ProductFormData form,
  ) async {
    if (product == null) {
      final id = await _productRepository.createProduct(
        stockCode: form.stockCode,
        name: form.name,
        unit: form.unit,
        unitPrice: form.unitPrice,
        reorderThreshold: form.reorderThreshold,
        isMonitored: form.isMonitored,
        categoryName: form.categoryName,
      );
      if (form.initialStock > 0) {
        try {
          await _productRepository.adjustStock(
            productId: id,
            newStock: form.initialStock,
            note: 'Stok awal',
          );
        } catch (error) {
          if (mounted) _refreshProducts();
          final detail =
              error is ProductFailure ? error.message : error.toString();
          throw ProductFailure(
            'Produk berhasil dibuat, tetapi stok awal gagal disimpan: $detail',
          );
        }
      }
      if (form.image != null) {
        if (mounted) _refreshProducts();
        await _productRepository.uploadProductImage(
          productId: id,
          image: form.image!,
        );
      }
      return;
    }

    await _productRepository.updateProduct(
      id: product.id,
      stockCode: form.stockCode,
      name: form.name,
      unit: form.unit,
      unitPrice: form.unitPrice,
      reorderThreshold: form.reorderThreshold,
      isMonitored: form.isMonitored,
      categoryName: form.categoryName,
    );
    if (form.image != null) {
      if (mounted) _refreshProducts();
      await _productRepository.uploadProductImage(
        productId: product.id,
        image: form.image!,
        previousPath: product.imagePath,
      );
    }
  }

  Future<void> _recordStockIn(ProductOverview product) async {
    if (_isWorking) return;
    final form = await showStockInDialog(context, product: product);
    if (form == null) return;

    await _mutate(
      operation: () => _productRepository.recordStockIn(
        productId: product.id,
        quantity: form.quantity,
        note: form.note,
      ),
      successMessage: 'Stok masuk berhasil dicatat.',
    );
  }

  Future<void> _adjustStock(ProductOverview product) async {
    if (_isWorking) return;
    final form = await showStockAdjustmentDialog(context, product: product);
    if (form == null) return;

    await _mutate(
      operation: () => _productRepository.adjustStock(
        productId: product.id,
        newStock: form.newStock,
        note: form.note,
      ),
      successMessage: 'Stok berhasil dikoreksi.',
    );
  }

  Future<void> _archiveProduct(ProductOverview product) async {
    if (_isWorking) return;
    final shouldArchive = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        backgroundColor: AppColors.surfaceOf(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Arsipkan produk?',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimaryOf(ctx),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.pop(ctx, false),
                      icon: Icon(Icons.close_rounded,
                          size: 18, color: AppColors.textSecondaryOf(ctx)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '"${product.name}" tidak akan tampil lagi di daftar produk aktif, '
                  'namun dapat dipulihkan kapan saja.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: AppColors.textSecondaryOf(ctx),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 40,
                        child: TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          style: TextButton.styleFrom(
                            backgroundColor: AppColors.surfaceSecondaryOf(ctx),
                            foregroundColor: AppColors.textSecondaryOf(ctx),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          child: const Text('Batal'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 40,
                        child: FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.dangerOf(ctx),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          child: const Text('Arsipkan'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (shouldArchive != true) return;

    await _mutate(
      operation: () => _productRepository.archiveProduct(product.id),
      successMessage: 'Produk berhasil diarsipkan.',
    );
  }

  Future<void> _restoreProduct(ProductOverview product) async {
    await _mutate(
      operation: () => _productRepository.restoreProduct(product.id),
      successMessage: 'Produk berhasil dipulihkan.',
    );
  }

  Future<void> _openAuditSheet(List<ProductOverview> activeProducts) async {
    if (_isWorking) return;
    if (activeProducts.isEmpty) {
      _showMessage('Belum ada produk aktif untuk diaudit.');
      return;
    }

    final result = await showModalBottomSheet<
        ({ProductOverview? product, _ProductAction? action, String? filter})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _AuditSheet(products: activeProducts),
    );
    if (result == null || !mounted) return;

    if (result.filter != null) {
      setState(() => _filter = result.filter!);
      return;
    }

    final product = result.product;
    final action = result.action;
    if (product == null || action == null) return;

    switch (action) {
      case _ProductAction.edit:
        await _editProduct(product);
      case _ProductAction.adjustStock:
        await _adjustStock(product);
      case _ProductAction.stockIn:
        await _recordStockIn(product);
      case _ProductAction.archive:
        await _archiveProduct(product);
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
              child: FutureBuilder<List<ProductOverview>>(
                future: _productsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return _LoadError(
                      message: snapshot.error.toString(),
                      onRetry: _refreshProducts,
                    );
                  }

                  final products = snapshot.data ?? const <ProductOverview>[];
                  final activeProducts =
                      products.where((product) => product.isActive).toList();
                  final archivedProducts =
                      products.where((product) => !product.isActive).toList();
                  final query = _searchCtrl.text.trim().toLowerCase();
                  final categoryNames = activeProducts
                      .map((p) => p.category?.trim())
                      .where((c) => c != null && c.isNotEmpty)
                      .cast<String>()
                      .toSet()
                      .toList()
                    ..sort();
                  final activeCategoryFilter =
                      categoryNames.contains(_selectedCategory)
                          ? _selectedCategory
                          : null;
                  final list = activeProducts
                      .where(
                        (product) =>
                            _matchFilter(product) &&
                            (activeCategoryFilter == null ||
                                product.category?.trim() ==
                                    activeCategoryFilter) &&
                            (product.name.toLowerCase().contains(query) ||
                                (product.category
                                        ?.toLowerCase()
                                        .contains(query) ??
                                    false)),
                      )
                      .toList();
                  final archivedList = archivedProducts
                      .where(
                        (product) =>
                            product.name.toLowerCase().contains(query) ||
                            (product.category
                                    ?.toLowerCase()
                                    .contains(query) ??
                                false),
                      )
                      .toList();
                  final needAction = activeProducts
                      .where(
                        (product) =>
                            product.status == ProductStockStatus.outOfStock ||
                            product.status == ProductStockStatus.restock,
                      )
                      .length;

                  return RefreshIndicator(
                    onRefresh: () async {
                      final future = _productRepository.fetchProducts();
                      setState(() => _productsFuture = future);
                      try {
                        await future;
                      } catch (_) {}
                    },
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      children: [
                        _Header(
                          onAdd: _isWorking ? null : () => _editProduct(),
                          onManageCategories:
                              _isWorking ? null : _openCategoryManager,
                        ),
                        const SizedBox(height: 12),
                        _SearchField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 10),
                        _FilterChips(
                          filters: _filters,
                          selected: _filter,
                          totalCount: activeProducts.length,
                          onSelect: (filter) =>
                              setState(() => _filter = filter),
                        ),
                        if (categoryNames.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _CategoryFilterChips(
                            categories: categoryNames,
                            selected: activeCategoryFilter,
                            onSelect: (category) =>
                                setState(() => _selectedCategory = category),
                          ),
                        ],
                        const SizedBox(height: 12),
                        _SummaryCard(
                          count: needAction,
                          safeCount: activeProducts
                              .where((p) => p.status == ProductStockStatus.safe)
                              .length,
                          restockCount: activeProducts
                              .where((p) =>
                                  p.status == ProductStockStatus.restock ||
                                  p.status == ProductStockStatus.monitor)
                              .length,
                          outCount: activeProducts
                              .where((p) =>
                                  p.status == ProductStockStatus.outOfStock)
                              .length,
                          onAudit: () => _openAuditSheet(activeProducts),
                        ),
                        const SizedBox(height: 12),
                        if (list.isEmpty && archivedList.isEmpty)
                          _EmptyState(
                            isNoProducts: activeProducts.isEmpty &&
                                archivedProducts.isEmpty,
                          ),
                        for (final product in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _ProductTile(
                              product: product,
                              onTap: () => _openProductDetail(product),
                              onEdit: () => _editProduct(product),
                              onStockIn: () => _recordStockIn(product),
                              onAdjustStock: () => _adjustStock(product),
                              onArchive: () => _archiveProduct(product),
                            ),
                          ),
                        if (archivedList.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _ArchivedSectionHeader(count: archivedList.length),
                          const SizedBox(height: 10),
                          for (final product in archivedList)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _ArchivedProductTile(
                                product: product,
                                onRestore: () => _restoreProduct(product),
                              ),
                            ),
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
      bottomNavigationBar: const AppBottomNav(current: 1),
    );
  }
}

// ---------- Kartu dasar (adaptif Light & Dark Mode) ----------
class _SoftCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final EdgeInsetsGeometry padding;

  const _SoftCard({
    required this.child,
    this.onTap,
    this.backgroundColor,
    this.padding = const EdgeInsets.all(12),
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onTap,
      backgroundColor: backgroundColor,
      padding: padding,
      child: child,
    );
  }
}

// ---------- Header + tombol kategori & tambah ----------
class _Header extends StatelessWidget {
  final VoidCallback? onAdd;
  final VoidCallback? onManageCategories;
  const _Header({required this.onAdd, required this.onManageCategories});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Produk',
                style: TextStyle(
                  fontSize: 20,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Kelola persediaan tokomu',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: onManageCategories,
          icon: const Icon(Icons.category_outlined, size: 16),
          label: const Text('Kategori'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.textPrimaryOf(context),
            side: BorderSide(color: AppColors.borderOf(context)),
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: onAdd,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            minimumSize: const Size(88, 40),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          child: const Text('+ Tambah'),
        ),
      ],
    );
  }
}

class _CategoryFilterChips extends StatelessWidget {
  final List<String> categories;
  final String? selected;
  final ValueChanged<String?> onSelect;

  const _CategoryFilterChips({
    required this.categories,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      clipBehavior: Clip.none,
      child: Row(
        children: [
          _chip(context, 'Semua kategori', selected == null, () {
            onSelect(null);
          }),
          const SizedBox(width: 6),
          for (final category in categories) ...[
            _chip(context, category, selected == category, () {
              onSelect(selected == category ? null : category);
            }),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    String label,
    bool active,
    VoidCallback onTap,
  ) {
    final bg = active
        ? AppColors.primaryTintOf(context)
        : AppColors.surfaceOf(context);
    final fg = active
        ? AppColors.primaryOf(context)
        : AppColors.textSecondaryOf(context);
    final borderColor =
        active ? AppColors.primaryOf(context) : AppColors.borderOf(context);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: fg,
          ),
        ),
      ),
    );
  }
}

// ---------- Kolom pencarian ----------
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
        style: TextStyle(
          fontSize: 14,
          color: AppColors.textPrimaryOf(context),
        ),
        decoration: InputDecoration(
          hintText: 'Cari nama produk atau kategori...',
          hintStyle: TextStyle(
            fontSize: 14,
            color: AppColors.textHintOf(context),
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: AppColors.textSecondaryOf(context),
            size: 18,
          ),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 38, minHeight: 40),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    color: AppColors.textSecondaryOf(context),
                    size: 18,
                  ),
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

// ---------- Filter chips ----------
class _FilterChips extends StatelessWidget {
  final List<String> filters;
  final String selected;
  final int totalCount;
  final ValueChanged<String> onSelect;

  const _FilterChips({
    required this.filters,
    required this.selected,
    required this.totalCount,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final f in filters) ...[
            _chip(context, f, f == selected),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, String label, bool active) {
    final bg = active
        ? AppColors.primaryTintOf(context)
        : AppColors.surfaceSecondaryOf(context);
    final fg = active
        ? AppColors.primaryOf(context)
        : AppColors.textSecondaryOf(context);

    return GestureDetector(
      onTap: () => onSelect(label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.2,
                color: fg,
              ),
            ),
            if (active && label == 'Semua') ...[
              const SizedBox(width: 6),
              Text(
                '($totalCount)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------- Ringkasan gudang ----------
class _SummaryCard extends StatelessWidget {
  final int count;
  final int safeCount;
  final int restockCount;
  final int outCount;
  final VoidCallback onAudit;

  const _SummaryCard({
    required this.count,
    required this.safeCount,
    required this.restockCount,
    required this.outCount,
    required this.onAudit,
  });

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final primary = AppColors.primaryOf(context);
    final total = safeCount + restockCount + outCount;
    final hasUrgent = count > 0;

    return _SoftCard(
      onTap: onAudit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: hasUrgent
                      ? AppColors.warningBgOf(context)
                      : AppColors.successBgOf(context),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(
                  Icons.fact_check_outlined,
                  color: hasUrgent
                      ? AppColors.warningOf(context)
                      : AppColors.successOf(context),
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ringkasan Gudang',
                      style: TextStyle(fontSize: 12, color: textMuted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      count == 0
                          ? 'Semua stok dalam kondisi aman'
                          : '$count produk perlu tindakan',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.primaryTintOf(context),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Audit',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: primary,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(Icons.arrow_forward_rounded, size: 14, color: primary),
                  ],
                ),
              ),
            ],
          ),
          if (total > 0) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 6,
                child: Row(
                  children: [
                    if (safeCount > 0)
                      Expanded(
                        flex: safeCount,
                        child: ColoredBox(color: AppColors.successOf(context)),
                      ),
                    if (restockCount > 0)
                      Expanded(
                        flex: restockCount,
                        child: ColoredBox(color: AppColors.warningOf(context)),
                      ),
                    if (outCount > 0)
                      Expanded(
                        flex: outCount,
                        child: ColoredBox(color: AppColors.dangerOf(context)),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------- Item produk (Figma 02 Produk: Icon box + Name/Meta + Pill + Arrow) ----------
class _ProductTile extends StatelessWidget {
  final ProductOverview product;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onStockIn;
  final VoidCallback onAdjustStock;
  final VoidCallback onArchive;

  const _ProductTile({
    required this.product,
    required this.onTap,
    required this.onEdit,
    required this.onStockIn,
    required this.onAdjustStock,
    required this.onArchive,
  });

  @override
  Widget build(BuildContext context) {
    final s = _statusStyle(context, product.status);
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final iconBg = AppColors.surfaceSecondaryOf(context);

    final accentStrip = switch (product.status) {
      ProductStockStatus.outOfStock => AppColors.dangerOf(context),
      ProductStockStatus.restock => AppColors.warningOf(context),
      _ => null,
    };

    return _SoftCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (accentStrip != null)
              Container(width: 3.5, color: accentStrip),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: _ProductThumbnail(product: product),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _StatusBadge(style: s),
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
                          Text.rich(
                            TextSpan(
                              style: TextStyle(
                                fontSize: 12,
                                color: textMuted,
                              ),
                              children: [
                                TextSpan(
                                  text:
                                      '${product.currentStock} ${product.unit}',
                                  style: TextStyle(
                                    fontWeight: s.stockBold
                                        ? FontWeight.w500
                                        : FontWeight.w600,
                                    color: s.stockColor,
                                  ),
                                ),
                                if (product.category != null &&
                                    product.category!.trim().isNotEmpty)
                                  TextSpan(
                                      text:
                                          '  •  ${product.category!.trim()}'),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    PopupMenuButton<_ProductAction>(
                      tooltip: 'Aksi produk',
                      padding: EdgeInsets.zero,
                      color: AppColors.surfaceOf(context),
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(
                            color: AppColors.borderOf(context), width: 1),
                      ),
                      icon: Icon(
                        Icons.more_vert_rounded,
                        size: 18,
                        color: textMuted,
                      ),
                      onSelected: (action) {
                        switch (action) {
                          case _ProductAction.edit:
                            onEdit();
                          case _ProductAction.stockIn:
                            onStockIn();
                          case _ProductAction.adjustStock:
                            onAdjustStock();
                          case _ProductAction.archive:
                            onArchive();
                        }
                      },
                      itemBuilder: (ctx) => [
                        PopupMenuItem(
                          value: _ProductAction.edit,
                          height: 42,
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined,
                                  size: 17,
                                  color: AppColors.textSecondaryOf(ctx)),
                              const SizedBox(width: 10),
                              Text('Edit produk',
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textPrimaryOf(ctx))),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: _ProductAction.stockIn,
                          height: 42,
                          child: Row(
                            children: [
                              Icon(Icons.add_circle_outline_rounded,
                                  size: 17, color: AppColors.primaryOf(ctx)),
                              const SizedBox(width: 10),
                              Text('Catat stok masuk',
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textPrimaryOf(ctx))),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: _ProductAction.adjustStock,
                          height: 42,
                          child: Row(
                            children: [
                              Icon(Icons.tune_rounded,
                                  size: 17,
                                  color: AppColors.textSecondaryOf(ctx)),
                              const SizedBox(width: 10),
                              Text('Koreksi stok',
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textPrimaryOf(ctx))),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: _ProductAction.archive,
                          height: 42,
                          child: Row(
                            children: [
                              Icon(Icons.archive_outlined,
                                  size: 17, color: AppColors.dangerOf(ctx)),
                              const SizedBox(width: 10),
                              Text('Arsipkan produk',
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.dangerOf(ctx))),
                            ],
                          ),
                        ),
                      ],
                    ),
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

class _ArchivedSectionHeader extends StatelessWidget {
  const _ArchivedSectionHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textSecondaryOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          Icon(Icons.archive_outlined, color: muted, size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'DIARSIPKAN',
              style: TextStyle(
                color: muted,
                fontSize: 12,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            '$count produk',
            style: TextStyle(fontSize: 12, color: muted),
          ),
        ],
      ),
    );
  }
}

class _ArchivedProductTile extends StatelessWidget {
  const _ArchivedProductTile({
    required this.product,
    required this.onRestore,
  });

  final ProductOverview product;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textSecondaryOf(context);

    return _SoftCard(
      backgroundColor: AppColors.surfaceSecondaryOf(context),
      child: Row(
        children: [
          Opacity(
            opacity: 0.65,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.borderOf(context),
                borderRadius: BorderRadius.circular(6),
              ),
              child: _ProductThumbnail(product: product),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: muted,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${product.currentStock} ${product.unit}'
                  '${product.category != null && product.category!.trim().isNotEmpty ? '  •  ${product.category!.trim()}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Pulihkan produk',
            visualDensity: VisualDensity.compact,
            onPressed: onRestore,
            icon: Icon(Icons.unarchive_outlined, size: 18, color: muted),
          ),
        ],
      ),
    );
  }
}

class _ProductThumbnail extends StatelessWidget {
  const _ProductThumbnail({required this.product});

  final ProductOverview product;

  @override
  Widget build(BuildContext context) {
    final hint = AppColors.textHintOf(context);
    final path = product.imagePath;
    if (path == null || path.isEmpty) {
      return Icon(
        Icons.shopping_bag_outlined,
        size: 18,
        color: hint,
      );
    }

    final error = product.imageError ?? 'Gambar produk gagal dimuat.';
    final url = product.imageUrl;
    if (url == null) {
      return Tooltip(
        message: error,
        child: Icon(Icons.broken_image_outlined, size: 18, color: hint),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (context, exception, stackTrace) => Tooltip(
          message: error,
          child: Icon(Icons.broken_image_outlined, size: 18, color: hint),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final _Style style;
  const _StatusBadge({required this.style});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: style.badgeBg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        style.label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: style.badgeFg,
        ),
      ),
    );
  }
}

class _Style {
  final String label;
  final Color badgeBg, badgeFg, stockColor;
  final bool stockBold;
  const _Style(
    this.label,
    this.badgeBg,
    this.badgeFg,
    this.stockColor, {
    this.stockBold = true,
  });
}

enum _ProductAction { edit, stockIn, adjustStock, archive }

_Style _statusStyle(BuildContext context, ProductStockStatus s) {
  switch (s) {
    case ProductStockStatus.outOfStock:
      return _Style(
        'Stok habis',
        AppColors.dangerBgOf(context),
        AppColors.dangerOf(context),
        AppColors.dangerOf(context),
        stockBold: false,
      );
    case ProductStockStatus.restock:
      return _Style(
        'Segera restock',
        AppColors.warningBgOf(context),
        AppColors.warningOf(context),
        AppColors.warningOf(context),
        stockBold: false,
      );
    case ProductStockStatus.monitor:
      return _Style(
        'Perlu dipantau',
        AppColors.surfaceSecondaryOf(context),
        AppColors.textSecondaryOf(context),
        AppColors.textPrimaryOf(context),
      );
    case ProductStockStatus.safe:
      return _Style(
        'Stok aman',
        AppColors.successBgOf(context),
        AppColors.successOf(context),
        AppColors.textPrimaryOf(context),
      );
  }
}

// ---------- Kondisi kosong ----------
class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.isNoProducts});

  final bool isNoProducts;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textSecondaryOf(context);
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
            child: Icon(
              isNoProducts
                  ? Icons.inventory_2_outlined
                  : Icons.search_off_rounded,
              size: 26,
              color: muted,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isNoProducts ? 'Belum ada produk' : 'Produk tidak ditemukan',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: muted,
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
            Icon(Icons.cloud_off_outlined,
                color: AppColors.dangerOf(context), size: 40),
            const SizedBox(height: 10),
            Text(
              'Produk belum dapat dimuat',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimaryOf(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondaryOf(context),
              ),
            ),
            const SizedBox(height: 14),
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

// ---------- Sheet Audit Gudang ----------
class _AuditSheet extends StatefulWidget {
  const _AuditSheet({required this.products});

  final List<ProductOverview> products;

  @override
  State<_AuditSheet> createState() => _AuditSheetState();
}

class _AuditSheetState extends State<_AuditSheet> {
  bool _onlyNeedAction = true;

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final secondaryBg = AppColors.surfaceSecondaryOf(context);
    final border = AppColors.borderOf(context);

    final outCount = widget.products
        .where((p) => p.status == ProductStockStatus.outOfStock)
        .length;
    final restockCount = widget.products
        .where((p) => p.status == ProductStockStatus.restock)
        .length;
    final monitorCount = widget.products
        .where((p) => p.status == ProductStockStatus.monitor)
        .length;

    final sorted = [...widget.products]
      ..sort((a, b) => a.status.index.compareTo(b.status.index));

    final needActionList = sorted
        .where((p) => p.status != ProductStockStatus.safe)
        .toList();
    final visibleList = _onlyNeedAction ? needActionList : sorted;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Audit Stok Gudang',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Koreksi stok fisik atau catat restock dengan cepat',
                          style: TextStyle(fontSize: 12, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _AuditStatChip(
                      label: 'Habis',
                      count: outCount,
                      bg: AppColors.dangerBgOf(context),
                      fg: AppColors.dangerOf(context),
                      onTap: () => Navigator.pop(
                        context,
                        (product: null, action: null, filter: 'Stok habis'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _AuditStatChip(
                      label: 'Restock',
                      count: restockCount,
                      bg: AppColors.warningBgOf(context),
                      fg: AppColors.warningOf(context),
                      onTap: () => Navigator.pop(
                        context,
                        (product: null, action: null, filter: 'Perlu restock'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _AuditStatChip(
                      label: 'Pantau',
                      count: monitorCount,
                      bg: secondaryBg,
                      fg: textPrimary,
                      onTap: () => Navigator.pop(
                        context,
                        (product: null, action: null, filter: 'Perlu restock'),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _AuditModeChip(
                    label: 'Perlu tindakan (${needActionList.length})',
                    active: _onlyNeedAction,
                    onTap: () => setState(() => _onlyNeedAction = true),
                  ),
                  const SizedBox(width: 8),
                  _AuditModeChip(
                    label: 'Semua produk (${sorted.length})',
                    active: !_onlyNeedAction,
                    onTap: () => setState(() => _onlyNeedAction = false),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (visibleList.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: secondaryBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.verified_outlined,
                        color: AppColors.successOf(context),
                        size: 32,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Semua stok dalam kondisi aman',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pilih "Semua produk" di atas bila ingin tetap melakukan koreksi stok.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: textMuted),
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: visibleList.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final p = visibleList[index];
                      final st = _statusStyle(context, p.status);
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceOf(context),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    p.name,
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
                                _StatusBadge(style: st),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Stok: ${p.currentStock} ${p.unit}'
                              '${p.reorderThreshold > 0 ? '  •  Min: ${p.reorderThreshold}' : ''}',
                              style: TextStyle(fontSize: 12, color: textMuted),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => Navigator.pop(
                                      context,
                                      (
                                        product: p,
                                        action: _ProductAction.adjustStock,
                                        filter: null,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.tune_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Koreksi Stok'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: textPrimary,
                                      side: BorderSide(color: border),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 8),
                                      textStyle: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () => Navigator.pop(
                                      context,
                                      (
                                        product: p,
                                        action: _ProductAction.stockIn,
                                        filter: null,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.add_box_outlined,
                                      size: 16,
                                    ),
                                    label: const Text('Stok Masuk'),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 8),
                                      textStyle: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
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
      ),
    );
  }
}

class _AuditStatChip extends StatelessWidget {
  const _AuditStatChip({
    required this.label,
    required this.count,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuditModeChip extends StatelessWidget {
  const _AuditModeChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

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
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: fg,
          ),
        ),
      ),
    );
  }
}
