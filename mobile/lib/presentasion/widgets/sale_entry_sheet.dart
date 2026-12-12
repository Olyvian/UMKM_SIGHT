import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import 'product_picker_sheet.dart';

class SaleEntryProduct {
  const SaleEntryProduct({
    this.id,
    required this.name,
    required this.unit,
    required this.availableStock,
  });

  /// Id produk di tabel `products`. Wajib diisi bila hasil form akan
  /// disimpan ke Supabase.
  final String? id;
  final String name;
  final String unit;
  final int availableStock;
}

class SaleEntryResult {
  const SaleEntryResult({
    required this.product,
    required this.quantity,
    required this.dateTime,
  });

  final SaleEntryProduct product;
  final int quantity;
  final DateTime dateTime;
}

Future<SaleEntryResult?> showSaleEntrySheet(
  BuildContext context, {
  required List<SaleEntryProduct> products,
}) {
  return showModalBottomSheet<SaleEntryResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceOf(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => _SaleEntrySheet(products: products),
  );
}

class _SaleEntrySheet extends StatefulWidget {
  const _SaleEntrySheet({required this.products});

  final List<SaleEntryProduct> products;

  @override
  State<_SaleEntrySheet> createState() => _SaleEntrySheetState();
}

class _SaleEntrySheetState extends State<_SaleEntrySheet> {
  static const _months = [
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

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _quantityController;
  late int _productIndex;
  late DateTime _dateTime;

  SaleEntryProduct get _product => widget.products[_productIndex];

  @override
  void initState() {
    super.initState();
    _productIndex =
        widget.products.indexWhere((product) => product.availableStock > 0);
    if (_productIndex < 0) _productIndex = 0;
    _dateTime = DateTime.now();
    _quantityController = TextEditingController(text: '1');
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) =>
      '${date.day} ${_months[date.month - 1]} ${date.year}';

  String _formatTime(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateTime,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dateTime = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _dateTime.hour,
        _dateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dateTime),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dateTime = DateTime(
        _dateTime.year,
        _dateTime.month,
        _dateTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _pickProduct() async {
    if (widget.products.length <= 1) return;
    final picked = await showProductPickerSheet(
      context,
      selectedIndex: _productIndex,
      items: [
        for (final p in widget.products)
          ProductPickerItem(
            name: p.name,
            subtitle: 'Stok tersedia: ${p.availableStock} ${p.unit}',
            stockLabel: '${p.availableStock} ${p.unit}',
            isOut: p.availableStock <= 0,
            isLow: p.availableStock > 0 && p.availableStock <= 5,
          ),
      ],
    );
    if (picked != null && mounted) {
      setState(() => _productIndex = picked);
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      SaleEntryResult(
        product: _product,
        quantity: int.parse(_quantityController.text),
        dateTime: _dateTime,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final textPrimary = AppColors.textPrimaryOf(context);
    final textSecondary = AppColors.textSecondaryOf(context);

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 20 + bottomInset),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderOf(context),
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
                        Text(
                          'Catat Penjualan',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Pilih produk, jumlah terjual, dan waktu transaksi.',
                          style: TextStyle(fontSize: 13, color: textSecondary),
                        ),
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
              const _FieldLabel('Tanggal dan waktu'),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _PickerTile(
                      icon: Icons.calendar_today_outlined,
                      label: _formatDate(_dateTime),
                      onTap: _pickDate,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _PickerTile(
                      icon: Icons.access_time_rounded,
                      label: _formatTime(_dateTime),
                      onTap: _pickTime,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const _FieldLabel('Produk'),
              const SizedBox(height: 6),
              ProductPickerField(
                title: _product.name,
                subtitle: 'Stok tersedia: ${_product.availableStock} ${_product.unit}',
                showChevron: widget.products.length > 1,
                onTap: widget.products.length > 1 ? _pickProduct : null,
              ),
              const SizedBox(height: 14),
              const _FieldLabel('Jumlah terjual'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _quantityController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textAlign: TextAlign.center,
                textAlignVertical: TextAlignVertical.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
                decoration: _fieldDecoration(
                  context,
                  suffixText: _product.unit,
                  prefix: IconButton(
                    tooltip: 'Kurangi jumlah',
                    onPressed: () {
                      final current =
                          int.tryParse(_quantityController.text) ?? 0;
                      if (current > 0) {
                        _quantityController.text = '${current - 1}';
                      }
                    },
                    icon: Icon(Icons.remove_circle_outline_rounded,
                        size: 20, color: textSecondary),
                  ),
                  suffix: IconButton(
                    tooltip: 'Tambah jumlah',
                    onPressed: () {
                      final current =
                          int.tryParse(_quantityController.text) ?? 0;
                      _quantityController.text = '${current + 1}';
                    },
                    icon: Icon(Icons.add_circle_outline_rounded,
                        size: 20, color: AppColors.primaryOf(context)),
                  ),
                ),
                validator: (value) {
                  final quantity = int.tryParse(value ?? '');
                  if (quantity == null || quantity < 1) {
                    return 'Jumlah harus minimal 1 ${_product.unit}.';
                  }
                  if (quantity > _product.availableStock) {
                    return 'Stok tersedia hanya ${_product.availableStock} ${_product.unit}.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Text(
                'Stok tersedia: ${_product.availableStock} ${_product.unit}',
                style: TextStyle(
                  fontSize: 12,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton(
                  onPressed: _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  child: const Text(
                    'Simpan & Catat Penjualan',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(
    BuildContext context, {
    String? suffixText,
    Widget? prefix,
    Widget? suffix,
  }) {
    final borderColor = AppColors.borderOf(context);
    return InputDecoration(
      filled: true,
      fillColor: AppColors.surfaceSecondaryOf(context),
      suffixText: suffixText,
      suffixStyle:
          TextStyle(fontSize: 13, color: AppColors.textSecondaryOf(context)),
      prefixIcon: prefix,
      suffixIcon: suffix,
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
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: AppColors.dangerOf(context)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: AppColors.dangerOf(context), width: 1.3),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondaryOf(context),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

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
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 16, color: AppColors.primaryOf(context)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimaryOf(context),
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
