import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:umkm_sight/features/analytics/data/models/forecast_model.dart';
import 'package:umkm_sight/features/analytics/data/repositories/forecast_repository.dart';
import 'package:umkm_sight/features/products/data/models/product_overview.dart';
import 'package:umkm_sight/features/products/data/models/stock_movement_item.dart';
import 'package:umkm_sight/features/products/data/repositories/product_repository.dart';
import 'package:umkm_sight/presentasion/screens/product_detail_screens.dart';

class _FakeForecastRepository extends ForecastRepository {
  _FakeForecastRepository({required super.client});

  @override
  Future<Forecast?> fetchLatestForecast(
    String productId, {
    int? horizonDays,
  }) async =>
      null;

  @override
  Future<List<double>> fetchRecentDailySales(
    String productId, {
    int days = 7,
  }) async =>
      List<double>.filled(days, 0);
}

class _FakeProductRepository extends ProductRepository {
  _FakeProductRepository({required super.client});

  final products = const [
    ProductOverview(
      id: 'database-product-1',
      stockCode: 'BRS-5KG-04',
      name: 'Beras Supabase Uji',
      unit: 'karung',
      unitPrice: 10000,
      currentStock: 4,
      reorderThreshold: 1,
      isMonitored: false,
      isActive: true,
      status: ProductStockStatus.restock,
    ),
  ];

  String? recordedProductId;
  int? recordedQuantity;

  @override
  Future<List<ProductOverview>> fetchProducts() async => products;

  @override
  Future<List<StockMovementItem>> fetchProductMovements(
    String productId, {
    int limit = 20,
  }) async =>
      const [];

  @override
  Future<void> recordStockIn({
    required String productId,
    required int quantity,
    String? note,
    String? supplierId,
    double? unitPrice,
  }) async {
    recordedProductId = productId;
    recordedQuantity = quantity;
  }
}

void main() {
  testWidgets('rekomendasi restock menyimpan stok untuk produk database',
      (tester) async {
    final client = SupabaseClient(
      'https://example.supabase.co',
      'publishable-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final repository = _FakeProductRepository(client: client);
    final forecastRepository = _FakeForecastRepository(client: client);

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<ProductRepository>.value(value: repository),
          RepositoryProvider<ForecastRepository>.value(
            value: forecastRepository,
          ),
        ],
        child: const MaterialApp(
          home: ProductDetailScreens(sku: 'BRS-5KG-04'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Tambah Stok Masuk'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Tambah Stok Masuk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah Stok Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Beras Supabase Uji'), findsNWidgets(2));
    await tester.enterText(find.byType(TextField).last, '2');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(repository.recordedProductId, 'database-product-1');
    expect(repository.recordedQuantity, 2);
  });
}
