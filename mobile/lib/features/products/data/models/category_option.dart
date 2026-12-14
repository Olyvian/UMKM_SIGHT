class CategoryOption {
  const CategoryOption({
    this.id,
    required this.name,
    this.description,
  });

  final String? id;
  final String name;
  final String? description;

  factory CategoryOption.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final description = json['description'];
    if (id is! String || name is! String) {
      throw const FormatException('Data kategori tidak valid.');
    }
    if (description != null && description is! String) {
      throw const FormatException('Deskripsi kategori tidak valid.');
    }
    return CategoryOption(
      id: id,
      name: name,
      description: description as String?,
    );
  }
}
