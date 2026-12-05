import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:umkm_sight/core/storage/session_storage.dart';
import 'package:umkm_sight/features/auth/data/repositories/auth_repository.dart';
import 'package:umkm_sight/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:umkm_sight/features/products/data/models/product_overview.dart';
import 'package:umkm_sight/features/products/data/models/stock_movement.dart';
import 'package:umkm_sight/features/products/data/models/supplier_option.dart';
import 'package:umkm_sight/features/products/data/repositories/product_repository.dart';
import 'package:umkm_sight/presentasion/screens/transaction_screens.dart';

class _FakeProductRepository extends ProductRepository {
  _FakeProductRepository({required super.client});

  final products = const [
    ProductOverview(
      id: 'product-1',
      stockCode: 'TEST-1',
      name: 'Produk Uji',
      unit: 'pcs',
      unitPrice: 1000,
      currentStock: 8,
      reorderThreshold: 1,
      isMonitored: false,
      isActive: true,
      status: ProductStockStatus.safe,
    ),
  ];

  final movements = <StockMovement>[];
  String? recordedSaleProductId;
  int? recordedSaleQuantity;
  String? recordedStockInProductId;
  int? recordedStockInQuantity;
  String? recordedStockInSupplierId;
  String? recordedStockInNote;

  @override
  Future<List<ProductOverview>> fetchProducts() async => products;

  @override
  Future<List<SupplierOption>> fetchSuppliers() async => const [
        SupplierOption(id: 'supplier-1', name: 'Pemasok Uji'),
      ];

  @override
  Future<List<StockMovement>> fetchStockMovements() async =>
      List.unmodifiable(movements);

  @override
  Future<void> recordSale({
    required String productId,
    required int quantity,
    String? note,
    DateTime? transactionDate,
  }) async {
    recordedSaleProductId = productId;
    recordedSaleQuantity = quantity;
    movements.insert(
      0,
      StockMovement(
        id: 'movement-sale',
        type: StockMovementType.outgoing,
        productName: 'Produk Uji',
        unit: 'pcs',
        quantity: quantity,
        stockBefore: 8,
        stockAfter: 8 - quantity,
        createdAt: transactionDate ?? DateTime.now(),
        invoiceNo: 'INV-SALE',
      ),
    );
  }

  @override
  Future<void> recordStockIn({
    required String productId,
    required int quantity,
    String? note,
    String? supplierId,
    double? unitPrice,
  }) async {
    recordedStockInProductId = productId;
    recordedStockInQuantity = quantity;
    recordedStockInSupplierId = supplierId;
    recordedStockInNote = note;
    movements.insert(
      0,
      StockMovement(
        id: 'movement-stock-in',
        type: StockMovementType.incoming,
        productName: 'Produk Uji',
        unit: 'pcs',
        quantity: quantity,
        stockBefore: 8,
        stockAfter: 8 + quantity,
        createdAt: DateTime.now(),
        invoiceNo: 'INV-STOCK-IN',
      ),
    );
  }
}

class _TestHarness {
  const _TestHarness({required this.client, required this.authBloc});

  final SupabaseClient client;
  final AuthBloc authBloc;

  Widget app(ProductRepository repository) {
    return RepositoryProvider<ProductRepository>.value(
      value: repository,
      child: BlocProvider.value(
        value: authBloc,
        child: const MaterialApp(home: TransactionScreens()),
      ),
    );
  }
}

Future<_TestHarness> _createHarness() async {
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  final client = SupabaseClient(
    'https://example.supabase.co',
    'publishable-key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
  final authRepository = AuthRepository(
    client: client,
    sessionStorage: SessionStorage(preferences),
  );
  return _TestHarness(
    client: client,
    authBloc: AuthBloc(authRepository: authRepository),
  );
}

void main() {
  testWidgets('menampilkan riwayat yang dimuat dari repository',
      (tester) async {
    final harness = await _createHarness();
    addTearDown(harness.authBloc.close);
    final repository = _FakeProductRepository(client: harness.client)
      ..movements.add(
        StockMovement(
          id: 'movement-1',
          type: StockMovementType.outgoing,
          productName: 'Produk dari database',
          unit: 'pcs',
          quantity: 1,
          stockBefore: 8,
          stockAfter: 7,
          createdAt: DateTime.now(),
          invoiceNo: 'INV-0001',
        ),
      );

    await tester.pumpWidget(harness.app(repository));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();

    expect(find.text('Produk dari database'), findsOneWidget);
    expect(find.text('Minyak Goreng Sania 2L'), findsNothing);
  });

  testWidgets('penjualan memanggil repository dan memuat ulang riwayat',
      (tester) async {
    final harness = await _createHarness();
    addTearDown(harness.authBloc.close);
    final repository = _FakeProductRepository(client: harness.client);

    await tester.pumpWidget(harness.app(repository));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Catat Penjualan'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), '2');
    await tester.ensureVisible(find.text('Simpan & Catat Penjualan'));
    await tester.tap(find.text('Simpan & Catat Penjualan'));
    await tester.pumpAndSettle();

    expect(repository.recordedSaleProductId, 'product-1');
    expect(repository.recordedSaleQuantity, 2);
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('Produk Uji'), findsOneWidget);
  });

  testWidgets('stok masuk memanggil repository dan memuat ulang riwayat',
      (tester) async {
    final harness = await _createHarness();
    addTearDown(harness.authBloc.close);
    final repository = _FakeProductRepository(client: harness.client);

    await tester.pumpWidget(harness.app(repository));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stok Masuk'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('stock-in-quantity')),
      '3',
    );
    await tester.tap(find.text('Pilih pemasok'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pemasok Uji').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan').last);
    await tester.pumpAndSettle();

    expect(repository.recordedStockInProductId, 'product-1');
    expect(repository.recordedStockInQuantity, 3);
    expect(repository.recordedStockInSupplierId, 'supplier-1');
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('Produk Uji'), findsOneWidget);
  });
}
