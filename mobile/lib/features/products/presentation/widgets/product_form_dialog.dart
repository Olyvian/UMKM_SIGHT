import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/app_colors.dart';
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
    _thresholdController.dispose();
    _initialStockController.dispose();
    super.dispose();
  }

  String _generateSku(String name) {
    final letters = name
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final prefix = letters.isEmpty
        ? 'PRD'
        : (letters.length > 8 ? letters.substring(0, 8) : letters);
    final suffix = (DateTime.now().millisecondsSinceEpoch % 10000)
        .toString()
        .padLeft(4, '0');
    return '$prefix-$suffix';
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final isEditing = widget.product != null;
    final rawSku = _stockCodeController.text.trim().toUpperCase();
    final stockCode = isEditing
        ? widget.product!.stockCode
        : (rawSku.isEmpty ? _generateSku(_nameController.text.trim()) : rawSku);

    Navigator.of(context).pop(
      ProductFormData(
        stockCode: stockCode,
        name: _nameController.text.trim(),
        unit: isEditing ? _unitController.text.trim() : _selectedUnit ?? 'pcs',
        unitPrice: isEditing ? widget.product!.unitPrice : 0,
        reorderThreshold: int.parse(_thresholdController.text.trim()),
        isMonitored: isEditing ? _isMonitored : true,
        initialStock:
            isEditing ? 0 : int.parse(_initialStockController.text.trim()),
        categoryName: _categoryName ?? '',
        image: _selectedImage,
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    final sourceLabel = source == ImageSource.camera ? 'Kamera' : 'Galeri';
    try {
      final image = await ImagePicker().pickImage(
        source: source,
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
        '$sourceLabel tidak dapat dibuka: ${error.message ?? error.code}',
      );
    } catch (error) {
      _showImageError('Gambar tidak dapat dibaca: $error');
    }
  }

  Widget _buildImageActionButtons() {
    final primary = AppColors.primaryOf(context);
    final border = AppColors.borderOf(context);
    final style = OutlinedButton.styleFrom(
      foregroundColor: primary,
      side: BorderSide(color: border),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
      ),
      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    );

    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _pickImage(ImageSource.camera),
            icon: const Icon(Icons.camera_alt_outlined, size: 16),
            label: const Text('Kamera', maxLines: 1, overflow: TextOverflow.ellipsis),
            style: style,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: OutlinedButton.icon(
            key: const ValueKey('product-image-picker'),
            onPressed: () => _pickImage(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_outlined, size: 16),
            label: const Text('Galeri', maxLines: 1, overflow: TextOverflow.ellipsis),
            style: style,
          ),
        ),
      ],
    );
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
    final borderColor = AppColors.borderOf(context);
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontSize: 13,
        color: AppColors.textHintOf(context),
      ),
      isDense: true,
      filled: true,
      fillColor: AppColors.surfaceSecondaryOf(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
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

  Widget _fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondaryOf(context),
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
          Expanded(child: _buildImageActionButtons()),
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
          Expanded(child: _buildImageActionButtons()),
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
      backgroundColor: AppColors.surfaceOf(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close_rounded,
                          size: 18, color: AppColors.textSecondaryOf(context)),
                    ),
                  ],
                ),
                Text(
                  isEditing
                      ? 'Perbarui detail produk.'
                      : 'Lengkapi detail produk baru untuk tokomu.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondaryOf(context),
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
                            backgroundColor:
                                AppColors.surfaceSecondaryOf(context),
                            foregroundColor:
                                AppColors.textSecondaryOf(context),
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
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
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
    return ColoredBox(
      color: AppColors.surfaceSecondaryOf(context),
      child: Icon(Icons.image_outlined,
          color: AppColors.textHintOf(context), size: 20),
    );
  }
}
