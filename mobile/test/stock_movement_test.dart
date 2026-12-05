import 'package:flutter_test/flutter_test.dart';
import 'package:umkm_sight/features/products/data/models/stock_movement.dart';

void main() {
  test('memetakan mutasi stok dan relasi transaksi dari Supabase', () {
    final movement = StockMovement.fromJson({
      'id': 'movement-1',
      'movement_type': 'OUT',
      'quantity': 2,
      'stock_before': 8,
      'stock_after': 6,
      'created_at': '2026-11-25T08:30:00Z',
      'note': 'Penjualan',
      'products': {'name': 'Beras Uji', 'unit': 'karung'},
      'transactions': {'invoice_no': 'INV-0001'},
    });

    expect(movement.type, StockMovementType.outgoing);
    expect(movement.productName, 'Beras Uji');
    expect(movement.unit, 'karung');
    expect(movement.quantity, 2);
    expect(movement.stockBefore, 8);
    expect(movement.stockAfter, 6);
    expect(movement.invoiceNo, 'INV-0001');
    expect(movement.note, 'Penjualan');
  });

  test('menolak jenis mutasi yang tidak dikenal', () {
    expect(
      () => StockMovement.fromJson({
        'id': 'movement-1',
        'movement_type': 'UNKNOWN',
        'quantity': 1,
        'stock_before': 1,
        'stock_after': 2,
        'created_at': '2026-11-25T08:30:00Z',
        'products': {'name': 'Beras Uji', 'unit': 'karung'},
        'transactions': null,
      }),
      throwsFormatException,
    );
  });
}
