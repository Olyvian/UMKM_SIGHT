import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_colors.dart';
import '../../features/products/data/models/supplier_option.dart';
import 'product_picker_sheet.dart';

// =====================================================================
// Form "Catat Stok Masuk" dalam bentuk bottom sheet.
// Simpan di: lib/presentasion/widgets/stock_in_sheet.dart
//
// Sheet ini hanya mengumpulkan input; penyimpanan ke Supabase dilakukan
// pemanggil (lihat ProductRepository.recordStockIn).
//
// Contoh pemakaian:
//   final result = await showStockInSheet(context, products: [
//     StockInProduct(
//       id: product.id,
//       name: product.name,
//       unit: product.unit,
//       suggested: 15,
//     ),
//   ]);
//   if (result == null) return;
//   await repository.recordStockIn(
//     productId: result.product.id!,
//     quantity: result.quantity,
//   );
// =====================================================================

class StockInProduct {
  /// Id produk di tabel `products`. Wajib diisi bila hasil form akan
  /// disimpan ke Supabase.
  final String? id;
  final String name, unit;
  final int? suggested; // jumlah saran dari prediksi (opsional)
  final int? currentStock;

  const StockInProduct({
    this.id,
    required this.name,
    required this.unit,
    this.suggested,
    this.currentStock,
  });
}

/// Isi form stok masuk yang sudah divalidasi.
class StockInResult {
  const StockInResult({
    required this.product,
    required this.quantity,
    this.supplierId,
    this.note,
  });

  final StockInProduct product;
  final int quantity;
  final String? supplierId;
  final String? note;
}

/// Menampilkan form stok masuk. Jika [products] berisi lebih dari satu,
/// pengguna bisa memilih produknya lebih dulu.
///
/// Mengembalikan `null` bila pengguna menutup sheet tanpa menyimpan.
Future<StockInResult?> showStockInSheet(
  BuildContext context, {
  required List<StockInProduct> products,
  List<SupplierOption> suppliers = const [],
  bool includePurchaseDetails = false,
  int initialIndex = 0,
}) {
  return showModalBottomSheet<StockInResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceOf(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => _StockInSheet(
      products: products,
      suppliers: suppliers,
      includePurchaseDetails: includePurchaseDetails,
      initialIndex: initialIndex,
    ),
  );
}

class _StockInSheet extends StatefulWidget {
  final List<StockInProduct> products;
  final List<SupplierOption> suppliers;
  final bool includePurchaseDetails;
  final int initialIndex;
  const _StockInSheet({
    required this.products,
    required this.suppliers,
    required this.includePurchaseDetails,
    required this.initialIndex,
  });

  @override
  State<_StockInSheet> createState() => _StockInSheetState();
}

class _StockInSheetState extends State<_StockInSheet> {
  late int _index = widget.initialIndex;
  late final TextEditingController _ctrl;
  late final TextEditingController _noteCtrl;
  String? _supplierId;
  int _qty = 1;
  bool _showError = false;

  StockInProduct get _product => widget.products[_index];

  @override
  void initState() {
    super.initState();
    _qty = _product.suggested ?? 1;
    _ctrl = TextEditingController(text: '$_qty');
    _noteCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _setQty(int value) {
    final v = value.clamp(0, 99999);
    setState(() {
      _qty = v;
      _showError = false;
      _ctrl.value = TextEditingValue(
        text: '$v',
        selection: TextSelection.collapsed(offset: '$v'.length),
      );
    });
  }

  Future<void> _pickProduct() async {
    if (widget.products.length <= 1) return;
    final picked = await showProductPickerSheet(
      context,
      selectedIndex: _index,
      items: [
        for (final p in widget.products)
          ProductPickerItem(
            name: p.name,
            subtitle: p.currentStock != null
                ? 'Stok saat ini: ${p.currentStock} ${p.unit}'
                : 'Satuan: ${p.unit}',
            stockLabel: p.currentStock != null
                ? '${p.currentStock} ${p.unit}'
                : null,
            isOut: (p.currentStock ?? 1) <= 0,
            isLow: (p.currentStock ?? 99) > 0 && (p.currentStock ?? 99) <= 5,
          ),
      ],
    );
    if (picked != null && mounted) {
      setState(() => _index = picked);
      _setQty(_product.suggested ?? 1);
    }
  }

  void _save() {
    if (_qty < 1) {
      setState(() => _showError = true);
      return;
    }
    Navigator.pop(
      context,
      StockInResult(
        product: _product,
        quantity: _qty,
        supplierId: _supplierId,
        note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final suggested = _product.suggested;
    final textPrimary = AppColors.textPrimaryOf(context);
    final textSecondary = AppColors.textSecondaryOf(context);
    final surfaceSecondary = AppColors.surfaceSecondaryOf(context);
    final borderColor = AppColors.borderOf(context);
    final primaryColor = AppColors.primaryOf(context);

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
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
                    color: borderColor,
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
                        Text('Catat Stok Masuk',
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: textPrimary)),
                        const SizedBox(height: 2),
                        Text('Tambahkan jumlah barang yang baru diterima.',
                            style:
                                TextStyle(fontSize: 13, color: textSecondary)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded,
                        size: 18, color: textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (widget.includePurchaseDetails) ...[
                Text('Tanggal pencatatan',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textSecondary)),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: BoxDecoration(
                    color: surfaceSecondary,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: borderColor, width: 1),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.schedule_rounded,
                          size: 16, color: primaryColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Otomatis saat stok disimpan',
                          style: TextStyle(fontSize: 13, color: textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // ----- Produk -----
              Text('Produk',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textSecondary)),
              const SizedBox(height: 6),
              ProductPickerField(
                title: _product.name,
                subtitle: _product.currentStock != null
                    ? 'Stok saat ini: ${_product.currentStock} ${_product.unit}'
                    : 'Satuan: ${_product.unit}',
                showChevron: widget.products.length > 1,
                onTap: widget.products.length > 1 ? _pickProduct : null,
              ),
              const SizedBox(height: 14),

              if (widget.includePurchaseDetails) ...[
                Text('Pemasok (opsional)',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textSecondary)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String?>(
                  initialValue: _supplierId,
                  isExpanded: true,
                  dropdownColor: AppColors.surfaceOf(context),
                  style: TextStyle(fontSize: 14, color: textPrimary),
                  decoration: _fieldDecoration(context),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Pilih pemasok',
                          style: TextStyle(color: textSecondary)),
                    ),
                    for (final supplier in widget.suppliers)
                      DropdownMenuItem<String?>(
                        value: supplier.id,
                        child: Text(
                          supplier.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _supplierId = value),
                ),
                if (widget.suppliers.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Belum ada pemasok terdaftar; stok tetap bisa dicatat.',
                      style: TextStyle(fontSize: 12, color: textSecondary),
                    ),
                  ),
                const SizedBox(height: 14),
              ],

              // ----- Jumlah -----
              Text('Jumlah masuk',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textSecondary)),
              const SizedBox(height: 6),
              Row(
                children: [
                  _RoundButton(
                    icon: Icons.remove_rounded,
                    onTap: () => _setQty(_qty - 1),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('stock-in-quantity'),
                      controller: _ctrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      textAlign: TextAlign.center,
                      cursorColor: primaryColor,
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: textPrimary),
                      onChanged: (t) => setState(() {
                        _qty = int.tryParse(t) ?? 0;
                        _showError = false;
                      }),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: surfaceSecondary,
                        suffixText: _product.unit,
                        suffixStyle:
                            TextStyle(fontSize: 13, color: textSecondary),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide:
                              BorderSide(color: primaryColor, width: 1.3),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _RoundButton(
                    icon: Icons.add_rounded,
                    onTap: () => _setQty(_qty + 1),
                  ),
                ],
              ),
              if (_showError)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Jumlah minimal 1',
                      style: TextStyle(
                          fontSize: 12, color: AppColors.dangerOf(context))),
                ),
              if (suggested != null) ...[
                const SizedBox(height: 10),
                InkWell(
                  onTap: () => _setQty(suggested),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.primaryTintOf(context),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.auto_graph_rounded,
                            size: 15, color: primaryColor),
                        const SizedBox(width: 6),
                        Text('Saran prediksi: $suggested ${_product.unit}',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: primaryColor)),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (_product.currentStock != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: surfaceSecondary,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: borderColor, width: 1),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Stok saat ini: ${_product.currentStock} ${_product.unit}',
                        style: TextStyle(fontSize: 12, color: textSecondary),
                      ),
                      Text(
                        'Stok setelah masuk: ${_product.currentStock! + _qty} ${_product.unit}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (widget.includePurchaseDetails) ...[
                Text('Catatan (opsional)',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textSecondary)),
                const SizedBox(height: 6),
                TextField(
                  controller: _noteCtrl,
                  maxLines: 2,
                  style: TextStyle(fontSize: 14, color: textPrimary),
                  decoration: _fieldDecoration(
                    context,
                    hintText: 'Tambahkan catatan penerimaan barang',
                  ),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(46),
                  textStyle: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6)),
                ),
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(BuildContext context, {String? hintText}) {
    final borderColor = AppColors.borderOf(context);
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(fontSize: 13, color: AppColors.textHintOf(context)),
      filled: true,
      fillColor: AppColors.surfaceSecondaryOf(context),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: AppColors.primaryOf(context), width: 1.3),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoundButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceSecondaryOf(context),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.borderOf(context), width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 46,
            height: 46,
            child: Icon(icon, size: 20, color: AppColors.textPrimaryOf(context)),
          ),
        ),
      ),
    );
  }
}
