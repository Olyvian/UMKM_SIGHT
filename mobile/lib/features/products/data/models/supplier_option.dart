class SupplierOption {
  const SupplierOption({required this.id, required this.name});

  final String id;
  final String name;

  factory SupplierOption.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    if (id is! String || name is! String) {
      throw const FormatException('Data pemasok tidak valid.');
    }
    return SupplierOption(id: id, name: name);
  }
}
