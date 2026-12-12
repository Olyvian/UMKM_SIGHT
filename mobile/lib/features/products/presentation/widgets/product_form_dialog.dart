import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/models/category_option.dart';
import '../../data/models/product_overview.dart';

class ProductFormData {
  const ProductFormData({
    required this.stockCode,
    required this.name,
    required this.unit,
    required this.unitPrice,
    required this.reorderThreshold,
    required this.isMonitored,
    required this.initialStock,
    required this.categoryName,
    this.image,
  });

  final String stockCode;
  final String name;
  final String unit;
  final double unitPrice;
  final int reorderThreshold;
  final bool isMonitored;
  final int initialStock;
  final String categoryName;
  final XFile? image;
}

Future<ProductFormData?> showProductFormDialog(
  BuildContext context, {
  ProductOverview? product,
  List<CategoryOption> categories = const [],
}) {
  return showDialog<ProductFormData>(
    context: context,
    builder: (_) =>
        _ProductFormDialog(product: product, categories: categories),
  );
}

class _ProductFormDialog extends StatefulWidget {
  const _ProductFormDialog({this.product, required this.categories});

  final ProductOverview? product;
  final List<CategoryOption> categories;

  @override
  State<_ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<_ProductFormDialog> {
  static const _maxImageBytes = 5 * 1024 * 1024;

  static const _defaultCategories = [
    CategoryOption(name: 'Makanan & Minuman'),
    CategoryOption(name: 'Sembako'),
    CategoryOption(name: 'Fashion'),
    CategoryOption(name: 'Kerajinan'),
    CategoryOption(name: 'Kecantikan'),
    CategoryOption(name: 'Lainnya'),
  ];

  static const _units = [
    'pcs',
    'kg',
    'gram',
    'liter',
    'ml',
    'botol',
    'pack',
    'dus',
    'karung',
    'ikat',
    'lembar',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _stockCodeController;
  late final TextEditingController _nameController;
  late final TextEditingController _unitController;
  late final TextEditingController _priceController;
  late final TextEditingController _thresholdController;
  late final TextEditingController _initialStockController;
  late bool _isMonitored;
  String? _categoryName;
  String? _selectedUnit = 'pcs';
  XFile? _selectedImage;
  Uint8List? _selectedImageBytes;

  List<CategoryOption> get _categoryOptions {
    final base =
        widget.categories.isEmpty ? _defaultCategories : widget.categories;
    final current = _categoryName?.trim();
    if (current == null || current.isEmpty) return base;
    if (base.any((c) => c.name == current)) return base;
    return [CategoryOption(name: current), ...base];
  }

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _stockCodeController = TextEditingController(text: product?.stockCode);
    _nameController = TextEditingController(text: product?.name);
    _unitController = TextEditingController(text: product?.unit);
    _priceController =
        TextEditingController(text: product?.unitPrice.toString() ?? '0');
    _thresholdController = TextEditingController(
      text: product?.reorderThreshold.toString() ?? '5',
    );
    _initialStockController = TextEditingController(text: '0');
    _isMonitored = product?.isMonitored ?? true;
    final existingCategory = product?.category?.trim();
    _categoryName =
        (existingCategory != null && existingCategory.isNotEmpty)
            ? existingCategory
            : null;
  }

  @override
  void dispose() {
    _stockCodeController.dispose();
    _nameController.dispose();
    _unitController.dispose();
    _priceController.dispose();
    _thresholdController.dispose();
    _initialStockController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final isEditing = widget.product != null;

    Navigator.of(context).pop(
      ProductFormData(
        stockCode: _stockCodeController.text.trim().toUpperCase(),
        name: _nameController.text.trim(),
        unit: isEditing ? _unitController.text.trim() : _selectedUnit ?? 'pcs',
        unitPrice: isEditing ? double.parse(_priceController.text.trim()) : 0,
        reorderThreshold: int.parse(_thresholdController.text.trim()),
        isMonitored: isEditing ? _isMonitored : true,
        initialStock:
            isEditing ? 0 : int.parse(_initialStockController.text.trim()),
        categoryName: _categoryName ?? '',
        image: _selectedImage,
      ),
    );
  }

  Future<void> _pickImage() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (image != null && mounted) {
        final extension = image.name.split('.').last.toLowerCase();
        if (!const {'jpg', 'jpeg', 'png', 'webp'}.contains(extension)) {
          _showImageError('Format foto harus JPG, PNG, atau WEBP.');
          return;
        }
        final size = await image.length();
        if (size == 0) {
          _showImageError('File foto kosong.');
          return;
        }
        if (size > _maxImageBytes) {
          _showImageError('Ukuran foto maksimal 5 MB.');
          return;
        }
        final bytes = await image.readAsBytes();
        if (!mounted) return;
        setState(() {
          _selectedImage = image;
          _selectedImageBytes = bytes;
        });
      }
    } on PlatformException catch (error) {
      _showImageError(
        'Galeri tidak dapat dibuka: ${error.message ?? error.code}',
      );
    } catch (error) {
      _showImageError('Gambar tidak dapat dibaca: $error');
    }
  }

  void _showImageError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String? _required(String? value, String label) {
    if (value == null || value.trim().isEmpty) return '$label wajib diisi.';
    return null;
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontSize: 13,
        color: Theme.of(context).hintColor,
      ),
      isDense: true,
      filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFFD8E0EA)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFFD8E0EA)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFF174EA6), width: 1.3),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFFB3261E)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: const BorderSide(color: Color(0xFFB3261E), width: 1.3),
      ),
    );
  }

  Widget _fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFF16233A),
        ),
      ),
    );
  }

  List<Widget> _buildCreateFields() {
    return [
      _fieldLabel('Nama produk *'),
      TextFormField(
        key: const ValueKey('product-name'),
        controller: _nameController,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: _inputDecoration('Contoh: Kopi Bubuk 200g'),
        validator: (value) => _required(value, 'Nama produk'),
      ),
      const SizedBox(height: 10),
      _fieldLabel('Kode produk / SKU *'),
      TextFormField(
        key: const ValueKey('product-sku'),
        controller: _stockCodeController,
        textCapitalization: TextCapitalization.characters,
        decoration: _inputDecoration('Contoh: KOP-001'),
        validator: (value) => _required(value, 'Kode SKU'),
      ),
      const SizedBox(height: 10),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _fieldLabel('Kategori *'),
                DropdownButtonFormField<String>(
                  key: const ValueKey('product-category'),
                  initialValue: _categoryName,
                  isExpanded: true,
                  decoration: _inputDecoration('Pilih kategori'),
                  items: [
                    for (final category in _categoryOptions)
                      DropdownMenuItem(
                        value: category.name,
                        child: Text(
                          category.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _categoryName = value),
                  validator: (value) =>
                      value == null ? 'Pilih kategori.' : null,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _fieldLabel('Satuan *'),
                DropdownButtonFormField<String>(
                  key: const ValueKey('product-unit'),
                  initialValue: _selectedUnit,
                  isExpanded: true,
                  decoration: _inputDecoration('Pilih satuan'),
                  items: [
                    for (final unit in _units)
                      DropdownMenuItem(
                        value: unit,
                        child: Text(unit, style: const TextStyle(fontSize: 13)),
                      ),
                  ],
                  onChanged: (value) => setState(() => _selectedUnit = value),
                  validator: (value) => value == null ? 'Pilih satuan.' : null,
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _fieldLabel('Stok awal *'),
                TextFormField(
                  key: const ValueKey('product-initial-stock'),
                  controller: _initialStockController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: _inputDecoration('0'),
                  validator: (value) {
                    if (int.tryParse(value?.trim() ?? '') == null) {
                      return 'Masukkan stok awal.';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _fieldLabel('Stok minimum *'),
                TextFormField(
                  key: const ValueKey('product-minimum-stock'),
                  controller: _thresholdController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: _inputDecoration('5'),
                  validator: (value) {
                    if (int.tryParse(value?.trim() ?? '') == null) {
                      return 'Masukkan stok minimum.';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 5),
      const Text(
        'Pengingat restock muncul saat stok mencapai batas minimum.',
        style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
      ),
      const SizedBox(height: 10),
      _fieldLabel('Foto produk (opsional)'),
      Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              key: const ValueKey('product-image-preview'),
              width: 52,
              height: 52,
              child: _selectedImageBytes != null
                  ? Image.memory(
                      _selectedImageBytes!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const _ImagePlaceholder(),
                    )
                  : const _ImagePlaceholder(),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              key: const ValueKey('product-image-picker'),
              onPressed: _pickImage,
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: Text(
                _selectedImage == null
                    ? 'Pilih foto dari galeri'
                    : 'Ganti foto',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF174EA6),
                side: const BorderSide(color: Color(0xFFD8E0EA)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
        ],
      ),
      const Padding(
        padding: EdgeInsets.only(top: 4),
        child: Text(
          'JPG, PNG, atau WEBP · Maks. 5 MB',
          style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
        ),
      ),
    ];
  }

  List<Widget> _buildEditFields(Uint8List? selectedImageBytes) {
    return [
      _fieldLabel('Nama produk'),
      TextFormField(
        controller: _nameController,
        textCapitalization: TextCapitalization.words,
        decoration: _inputDecoration('Nama produk'),
        validator: (value) => _required(value, 'Nama produk'),
      ),
      const SizedBox(height: 10),
      _fieldLabel('Kode SKU'),
      TextFormField(
        controller: _stockCodeController,
        textCapitalization: TextCapitalization.characters,
        decoration: _inputDecoration('Kode SKU'),
        validator: (value) => _required(value, 'Kode SKU'),
      ),
      const SizedBox(height: 10),
      _fieldLabel('Kategori'),
      DropdownButtonFormField<String?>(
        key: const ValueKey('product-edit-category'),
        initialValue: _categoryName,
        isExpanded: true,
        decoration: _inputDecoration('Pilih kategori'),
        items: [
          const DropdownMenuItem<String?>(
            value: null,
            child: Text(
              'Tanpa kategori',
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
          ),
          for (final category in _categoryOptions)
            DropdownMenuItem<String?>(
              value: category.name,
              child: Text(
                category.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ),
        ],
        onChanged: (value) => setState(() => _categoryName = value),
      ),
      const SizedBox(height: 10),
      _fieldLabel('Satuan'),
      TextFormField(
        controller: _unitController,
        decoration: _inputDecoration('Satuan'),
        validator: (value) => _required(value, 'Satuan'),
      ),
      const SizedBox(height: 10),
      _fieldLabel('Harga satuan'),
      TextFormField(
        controller: _priceController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
        ],
        decoration: _inputDecoration('0').copyWith(prefixText: 'Rp '),
        validator: (value) {
          final price = double.tryParse(value?.trim() ?? '');
          if (price == null || price < 0) {
            return 'Masukkan harga yang valid.';
          }
          return null;
        },
      ),
      const SizedBox(height: 10),
      _fieldLabel('Batas minimum stok'),
      TextFormField(
        controller: _thresholdController,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: _inputDecoration('Batas minimum stok'),
        validator: (value) {
          if (int.tryParse(value?.trim() ?? '') == null) {
            return 'Masukkan batas stok yang valid.';
          }
          return null;
        },
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Pantau stok produk'),
        value: _isMonitored,
        onChanged: (value) => setState(() => _isMonitored = value),
      ),
      _fieldLabel('Gambar produk (maks. 5 MB)'),
      Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              width: 64,
              height: 64,
              child: selectedImageBytes != null
                  ? Image.memory(
                      selectedImageBytes,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const _ImagePlaceholder(),
                    )
                  : widget.product?.imageUrl != null
                      ? Image.network(
                          widget.product!.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const _ImagePlaceholder(),
                        )
                      : const _ImagePlaceholder(),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextButton.icon(
              onPressed: _pickImage,
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(
                _selectedImage == null ? 'Pilih dari galeri' : 'Ganti gambar',
              ),
            ),
          ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.product != null;
    final selectedImageBytes = _selectedImageBytes;
    final title = isEditing ? 'Edit Produk' : 'Tambah Produk';

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF16233A),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
                Text(
                  isEditing
                      ? 'Perbarui detail produk.'
                      : 'Lengkapi detail produk baru untuk tokomu.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 14),
                ...isEditing
                    ? _buildEditFields(selectedImageBytes)
                    : _buildCreateFields(),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            backgroundColor: const Color(0xFFF3F5F8),
                            foregroundColor: const Color(0xFF334155),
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
                        height: 42,
                        child: FilledButton(
                          onPressed: _save,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF174EA6),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          child: Text(
                            isEditing ? 'Simpan Perubahan' : 'Simpan Produk',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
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
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFFE2E8F0),
      child: Icon(Icons.image_outlined, color: Color(0xFF64748B)),
    );
  }
}
