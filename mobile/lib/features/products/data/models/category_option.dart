class CategoryOption {
  const CategoryOption({this.id, required this.name});

  final String? id;
  final String name;

  factory CategoryOption.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    if (id is! String || name is! String) {
      throw const FormatException('Data kategori tidak valid.');
    }
    return CategoryOption(id: id, name: name);
  }
}
