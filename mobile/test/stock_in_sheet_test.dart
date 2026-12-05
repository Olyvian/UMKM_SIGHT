import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umkm_sight/features/products/data/models/supplier_option.dart';
import 'package:umkm_sight/presentasion/widgets/stock_in_sheet.dart';

void main() {
  const products = [
    StockInProduct(
      id: 'p-beras',
      name: 'Beras Premium 5 kg',
      unit: 'karung',
      suggested: 15,
      currentStock: 4,
    ),
  ];
  const suppliers = [
    SupplierOption(id: 'supplier-1', name: 'Pemasok Beras'),
  ];

  Future<void> openSheet(
    WidgetTester tester,
    void Function(StockInResult?) onResult,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                onResult(
                  await showStockInSheet(
                    context,
                    products: products,
                    suppliers: suppliers,
                    includePurchaseDetails: true,
                  ),
                );
              },
              child: const Text('Buka form'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka form'));
    await tester.pumpAndSettle();
  }

  testWidgets('mengembalikan produk beserta id-nya untuk disimpan',
      (tester) async {
    StockInResult? result;
    await openSheet(tester, (value) => result = value);

    // Nilai awal mengikuti saran prediksi (suggested).
    expect(find.text('15'), findsOneWidget);
    expect(find.text('Stok setelah masuk: 19 karung'), findsOneWidget);

    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(result?.product.id, 'p-beras');
    expect(result?.product.name, 'Beras Premium 5 kg');
    expect(result?.quantity, 15);
  });

  testWidgets('menolak jumlah nol', (tester) async {
    StockInResult? result;
    await openSheet(tester, (value) => result = value);

    await tester.enterText(
      find.byKey(const ValueKey('stock-in-quantity')),
      '0',
    );
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(find.text('Jumlah minimal 1'), findsOneWidget);
    expect(result, isNull);
  });

  testWidgets('mengembalikan pemasok dan catatan yang dipilih', (tester) async {
    StockInResult? result;
    await openSheet(tester, (value) => result = value);

    await tester.tap(find.text('Pilih pemasok'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pemasok Beras').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'Pembelian mingguan',
    );
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(result?.supplierId, 'supplier-1');
    expect(result?.note, 'Pembelian mingguan');
  });
}
