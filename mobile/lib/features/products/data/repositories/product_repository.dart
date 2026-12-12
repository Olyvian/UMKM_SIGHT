import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/category_option.dart';
import '../models/product_overview.dart';
import '../models/stock_movement.dart';
import '../models/stock_movement_item.dart';
import '../models/supplier_option.dart';

class ProductFailure implements Exception {
  const ProductFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class ProductRepository {
  ProductRepository({required SupabaseClient client}) : _client = client;

  final SupabaseClient _client;
  static const _imageBucket = 'product-images';
  static const _maxImageBytes = 5 * 1024 * 1024;

  Future<List<ProductOverview>> fetchProducts() async {
    try {
      final rows =
          await _client.from('product_overview').select().order('name');
      final products = rows.map(ProductOverview.fromJson).toList();
      return await Future.wait(products.map(_attachSignedImage));
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal memuat produk.');
    }
  }

  Future<List<StockMovement>> fetchStockMovements() async {
    const pageSize = 500;
    final movements = <StockMovement>[];
    var offset = 0;

    try {
      while (true) {
        final rows = await _client
            .from('stock_movements')
            .select(
              'id, movement_type, quantity, stock_before, stock_after, '
              'created_at, note, products(name, unit), transactions(invoice_no)',
            )
            .order('created_at', ascending: false)
            .range(offset, offset + pageSize - 1);
        movements.addAll(rows.map(StockMovement.fromJson));
        if (rows.length < pageSize) break;
        offset += pageSize;
      }
      return movements;
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal memuat riwayat transaksi.');
    } on FormatException catch (error) {
      throw ProductFailure(
          'Data riwayat transaksi tidak sesuai: ${error.message}');
    }
  }

  Future<List<SupplierOption>> fetchSuppliers() async {
    try {
      final rows =
          await _client.from('suppliers').select('id, name').order('name');
      return rows.map(SupplierOption.fromJson).toList();
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal memuat daftar pemasok.');
    } on FormatException catch (error) {
      throw ProductFailure('Data pemasok tidak sesuai: ${error.message}');
    }
  }

  Future<List<CategoryOption>> fetchCategories() async {
    try {
      final rows = await _client
          .from('categories')
          .select('id, name, description')
          .order('name');
      return rows.map(CategoryOption.fromJson).toList();
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal memuat kategori produk.');
    } on FormatException catch (error) {
      throw ProductFailure('Data kategori tidak sesuai: ${error.message}');
    }
  }

  Future<CategoryOption> createCategory({
    required String name,
    String? description,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const ProductFailure('Nama kategori wajib diisi.');
    }
    final trimmedDesc = description?.trim();

    try {
      final row = await _client
          .from('categories')
          .insert({
            'name': trimmedName,
            'description':
                trimmedDesc == null || trimmedDesc.isEmpty ? null : trimmedDesc,
          })
          .select('id, name, description')
          .single();
      return CategoryOption.fromJson(row);
    } on PostgrestException catch (error) {
      if (error.code == '23505') {
        throw const ProductFailure(
          'Nama kategori sudah digunakan. Gunakan nama yang berbeda.',
        );
      }
      throw _failure(error, 'Gagal menambahkan kategori.');
    }
  }

  Future<CategoryOption> updateCategory({
    required String id,
    required String name,
    String? description,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const ProductFailure('Nama kategori wajib diisi.');
    }
    final trimmedDesc = description?.trim();

    try {
      final row = await _client
          .from('categories')
          .update({
            'name': trimmedName,
            'description':
                trimmedDesc == null || trimmedDesc.isEmpty ? null : trimmedDesc,
          })
          .eq('id', id)
          .select('id, name, description')
          .maybeSingle();
      if (row == null) {
        throw const ProductFailure(
          'Kategori tidak ditemukan atau tidak dapat diakses.',
        );
      }
      return CategoryOption.fromJson(row);
    } on PostgrestException catch (error) {
      if (error.code == '23505') {
        throw const ProductFailure(
          'Nama kategori sudah digunakan. Gunakan nama yang berbeda.',
        );
      }
      throw _failure(error, 'Gagal memperbarui kategori.');
    }
  }

  Future<void> deleteCategory(String id) async {
    try {
      final row = await _client
          .from('categories')
          .delete()
          .eq('id', id)
          .select('id')
          .maybeSingle();
      if (row == null) {
        throw const ProductFailure(
          'Kategori tidak ditemukan atau tidak dapat diakses.',
        );
      }
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal menghapus kategori.');
    }
  }

  Future<String> createProduct({
    required String stockCode,
    required String name,
    required String unit,
    required double unitPrice,
    required int reorderThreshold,
    required bool isMonitored,
    required String categoryName,
  }) async {
    try {
      final categoryId = await _findOrCreateCategory(categoryName);
      final row = await _client
          .from('products')
          .insert({
            'stock_code': stockCode,
            'name': name,
            'unit': unit,
            'unit_price': unitPrice,
            'reorder_threshold': reorderThreshold,
            'is_monitored': isMonitored,
            'category_id': categoryId,
          })
          .select('id')
          .single();
      return row['id'] as String;
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal menambahkan produk.');
    }
  }

  Future<String> _findOrCreateCategory(String name) async {
    try {
      final existing = await _client
          .from('categories')
          .select('id')
          .eq('name', name)
          .maybeSingle();
      if (existing != null) return existing['id'] as String;

      final created = await _client
          .from('categories')
          .insert({'name': name})
          .select('id')
          .single();
      return created['id'] as String;
    } on PostgrestException catch (error) {
      if (error.code == '23505') {
        final existing = await _client
            .from('categories')
            .select('id')
            .eq('name', name)
            .maybeSingle();
        if (existing != null) return existing['id'] as String;
      }
      throw _failure(error, 'Gagal menyimpan kategori produk.');
    }
  }

  Future<void> updateProduct({
    required String id,
    required String stockCode,
    required String name,
    required String unit,
    required double unitPrice,
    required int reorderThreshold,
    required bool isMonitored,
    String? categoryName,
  }) async {
    try {
      final payload = <String, dynamic>{
        'stock_code': stockCode,
        'name': name,
        'unit': unit,
        'unit_price': unitPrice,
        'reorder_threshold': reorderThreshold,
        'is_monitored': isMonitored,
      };
      if (categoryName != null) {
        final trimmedCategory = categoryName.trim();
        payload['category_id'] = trimmedCategory.isEmpty
            ? null
            : await _findOrCreateCategory(trimmedCategory);
      }

      final row = await _client
          .from('products')
          .update(payload)
          .eq('id', id)
          .select('id')
          .maybeSingle();
      if (row == null) {
        throw const ProductFailure(
          'Produk tidak ditemukan atau tidak dapat diakses.',
        );
      }
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal memperbarui produk.');
    }
  }

  Future<void> archiveProduct(String id) async {
    try {
      final row = await _client
          .from('products')
          .update({'is_active': false})
          .eq('id', id)
          .select('id')
          .maybeSingle();
      if (row == null) {
        throw const ProductFailure(
          'Produk tidak ditemukan atau tidak dapat diakses.',
        );
      }
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal mengarsipkan produk.');
    }
  }

  Future<void> restoreProduct(String id) async {
    try {
      final row = await _client
          .from('products')
          .update({'is_active': true})
          .eq('id', id)
          .select('id')
          .maybeSingle();
      if (row == null) {
        throw const ProductFailure(
          'Produk tidak ditemukan atau tidak dapat diakses.',
        );
      }
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal memulihkan produk.');
    }
  }

  Future<void> uploadProductImage({
    required String productId,
    required XFile image,
    String? previousPath,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const ProductFailure('Sesi login berakhir. Silakan masuk kembali.');
    }

    final extension = image.name.split('.').last.toLowerCase();
    final contentType = switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => throw const ProductFailure(
          'Format gambar harus JPG, PNG, atau WEBP.',
        ),
    };
    final size = await image.length();
    if (size == 0) {
      throw const ProductFailure('File gambar kosong.');
    }
    if (size > _maxImageBytes) {
      throw const ProductFailure('Ukuran gambar maksimal 5 MB.');
    }
    final bytes = await image.readAsBytes();

    final path = '$userId/$productId/image';
    try {
      await _client.storage.from(_imageBucket).uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              contentType: contentType,
              upsert: true,
            ),
          );
    } on StorageException catch (error) {
      throw ProductFailure('Gagal mengunggah gambar: ${error.message}');
    }

    try {
      final row = await _client
          .from('products')
          .update({'image_path': path})
          .eq('id', productId)
          .select('id')
          .maybeSingle();
      if (row == null) {
        if (previousPath != path) await _removeUnreferencedImage(path);
        throw const ProductFailure(
          'Produk tidak ditemukan atau tidak dapat diakses.',
        );
      }
    } on PostgrestException catch (error) {
      if (previousPath != path) {
        await _removeUnreferencedImage(path);
      }
      throw _failure(error, 'Gagal menyimpan path gambar.');
    }

    if (previousPath != null && previousPath != path) {
      try {
        await _client.storage.from(_imageBucket).remove([previousPath]);
      } on StorageException catch (error) {
        throw ProductFailure(
          'Gambar baru tersimpan, tetapi gambar lama gagal dihapus: '
          '${error.message}',
        );
      }
    }
  }

  Future<void> _removeUnreferencedImage(String path) async {
    try {
      await _client.storage.from(_imageBucket).remove([path]);
    } on StorageException catch (error) {
      throw ProductFailure(
        'Path gambar gagal disimpan dan file sementara tidak dapat '
        'dibersihkan: ${error.message}',
      );
    }
  }

  Future<ProductOverview> _attachSignedImage(ProductOverview product) async {
    final path = product.imagePath;
    if (path == null || path.isEmpty) return product;

    try {
      final url =
          await _client.storage.from(_imageBucket).createSignedUrl(path, 3600);
      return product.copyWith(imageUrl: url);
    } on StorageException catch (error) {
      return product.copyWith(
        imageError: 'Gambar gagal dimuat: ${error.message}',
      );
    }
  }

  /// Mencatat satu penjualan lewat RPC `record_sale` (atomik: stok
  /// dikurangi, transaksi, item, dan mutasi stok dibuat dalam satu
  /// transaksi database).
  ///
  /// [transactionDate] opsional; bila diisi, transaksi dicatat pada waktu
  /// tersebut (bukan `now()`). Fitur ini memerlukan
  /// `supabase/migration_record_sale_date.sql` sudah dijalankan.
  Future<void> recordSale({
    required String productId,
    required int quantity,
    String? note,
    DateTime? transactionDate,
  }) async {
    try {
      await _client.rpc(
        'record_sale',
        params: {
          'p_items': [
            {'product_id': productId, 'quantity': quantity},
          ],
          'p_note': note,
          if (transactionDate != null)
            'p_transaction_date': transactionDate.toUtc().toIso8601String(),
        },
      );
    } on PostgrestException catch (error) {
      throw _saleFailure(error);
    }
  }

  Future<void> recordStockIn({
    required String productId,
    required int quantity,
    String? note,
    String? supplierId,
    double? unitPrice,
  }) async {
    try {
      await _client.rpc(
        'record_stock_in',
        params: {
          'p_product_id': productId,
          'p_quantity': quantity,
          'p_note': note,
          'p_supplier_id': supplierId,
          'p_unit_price': unitPrice,
        },
      );
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal mencatat stok masuk.');
    }
  }

  Future<void> adjustStock({
    required String productId,
    required int newStock,
    String? note,
  }) async {
    try {
      await _client.rpc(
        'adjust_stock',
        params: {
          'p_product_id': productId,
          'p_new_stock': newStock,
          'p_note': note,
        },
      );
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal mengoreksi stok.');
    }
  }

  Future<List<StockMovementItem>> fetchProductMovements(
    String productId, {
    int limit = 20,
  }) async {
    try {
      final rows = await _client
          .from('stock_movements')
          .select(
            'id, movement_type, quantity, stock_before, stock_after, note, '
            'created_at, products(name, unit), transactions(invoice_no)',
          )
          .eq('product_id', productId)
          .order('created_at', ascending: false)
          .limit(limit);

      return rows.map(StockMovementItem.fromJson).toList();
    } on PostgrestException catch (error) {
      throw _failure(error, 'Gagal memuat riwayat mutasi produk.');
    } on FormatException catch (error) {
      throw ProductFailure('Data mutasi produk tidak sesuai: ${error.message}');
    }
  }

  ProductFailure _saleFailure(PostgrestException error) {
    final message = error.message;

    if (message.contains('INSUFFICIENT_STOCK')) {
      return ProductFailure(
        error.details == null
            ? 'Stok tidak mencukupi untuk penjualan ini.'
            : 'Stok tidak mencukupi (${error.details}).',
      );
    }
    if (message.contains('PRODUCT_NOT_FOUND')) {
      return const ProductFailure(
        'Produk tidak ditemukan atau sudah diarsipkan.',
      );
    }
    if (message.contains('INVALID_QUANTITY')) {
      return const ProductFailure('Jumlah penjualan harus lebih dari 0.');
    }
    if (message.contains('EMPTY_ITEMS')) {
      return const ProductFailure('Tidak ada produk yang dipilih.');
    }
    if (message.contains('INVALID_DATE')) {
      return const ProductFailure(
        'Tanggal transaksi tidak boleh melewati waktu sekarang.',
      );
    }
    if (message.contains('NO_STORE')) {
      return const ProductFailure(
        'Akun ini belum memiliki toko. Hubungi admin atau daftar ulang.',
      );
    }
    // RPC versi lama belum menerima p_transaction_date.
    if (error.code == 'PGRST202') {
      return const ProductFailure(
        'Fungsi record_sale belum diperbarui. Jalankan '
        'supabase/migration_record_sale_date.sql di Supabase SQL Editor.',
      );
    }
    return _failure(error, 'Gagal mencatat penjualan.');
  }

  ProductFailure _failure(PostgrestException error, String fallback) {
    if (error.code == '23505') {
      return const ProductFailure(
        'Kode SKU sudah digunakan. Gunakan SKU yang berbeda.',
      );
    }
    if (error.code == '42501') {
      return const ProductFailure(
        'Akses ditolak. Pastikan akun memiliki toko dan policy RLS sudah aktif.',
      );
    }
    if (const {'42P01', '42883', 'PGRST202', 'PGRST205'}.contains(error.code)) {
      return const ProductFailure(
        'Skema inventaris belum tersedia. Jalankan schema.sql di Supabase '
        'SQL Editor.',
      );
    }
    return ProductFailure('$fallback ${error.message}');
  }
}
