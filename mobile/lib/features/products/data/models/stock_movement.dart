enum StockMovementType { incoming, outgoing, adjustment }

class StockMovement {
  const StockMovement({
    required this.id,
    required this.type,
    required this.productName,
    required this.unit,
    required this.quantity,
    required this.stockBefore,
    required this.stockAfter,
    required this.createdAt,
    this.invoiceNo,
    this.note,
  });

  final String id;
  final StockMovementType type;
  final String productName;
  final String unit;
  final int quantity;
  final int stockBefore;
  final int stockAfter;
  final DateTime createdAt;
  final String? invoiceNo;
  final String? note;

  factory StockMovement.fromJson(Map<String, dynamic> json) {
    final product = json['products'];
    if (product is! Map<String, dynamic>) {
      throw const FormatException(
          'Relasi produk pada mutasi stok tidak valid.');
    }

    final transaction = json['transactions'];
    if (transaction != null && transaction is! Map<String, dynamic>) {
      throw const FormatException(
        'Relasi transaksi pada mutasi stok tidak valid.',
      );
    }

    return StockMovement(
      id: _stringValue(json['id'], 'id'),
      type: switch (json['movement_type']) {
        'IN' => StockMovementType.incoming,
        'OUT' => StockMovementType.outgoing,
        'ADJUSTMENT' => StockMovementType.adjustment,
        final value => throw FormatException(
            'Jenis mutasi stok tidak valid: $value',
          ),
      },
      productName: _stringValue(product['name'], 'products.name'),
      unit: _stringValue(product['unit'], 'products.unit'),
      quantity: _intValue(json['quantity'], 'quantity'),
      stockBefore: _intValue(json['stock_before'], 'stock_before'),
      stockAfter: _intValue(json['stock_after'], 'stock_after'),
      createdAt: DateTime.parse(_stringValue(json['created_at'], 'created_at'))
          .toLocal(),
      invoiceNo: transaction == null
          ? null
          : _stringValue(transaction['invoice_no'], 'transactions.invoice_no'),
      note: _nullableStringValue(json['note'], 'note'),
    );
  }
}

String _stringValue(Object? value, String field) {
  if (value is String) return value;
  throw FormatException('$field harus berupa teks');
}

String? _nullableStringValue(Object? value, String field) {
  if (value == null) return null;
  if (value is String) return value;
  throw FormatException('$field harus berupa teks atau null');
}

int _intValue(Object? value, String field) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    final parsed = int.tryParse(value);
    if (parsed != null) return parsed;
  }
  throw FormatException('$field harus berupa bilangan bulat');
}
