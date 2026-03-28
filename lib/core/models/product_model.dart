class Product {
  final int? id;
  final String barcode;
  final String name;
  final double buyPrice;
  final double sellPrice;
  final double stock;
  final double minStockLevel;
  final String category;
  final int? categoryId;
  final String unit;
  final double taxRate;
  final DateTime? createdAt;
  final String categoryName; // JOIN'den gelen kategori ismi

  Product({
    this.id,
    required this.barcode,
    required this.name,
    required this.buyPrice,
    required this.sellPrice,
    required this.stock,
    this.minStockLevel = 5.0,
    this.category = 'Genel',
    this.categoryId,
    this.unit = 'Adet',
    this.taxRate = 20.0,
    this.createdAt,
    this.categoryName = 'Genel', // Default
  });

  Product copyWith({
    int? id,
    String? barcode,
    String? name,
    double? buyPrice,
    double? sellPrice,
    double? stock,
    double? minStockLevel,
    String? category,
    int? categoryId,
    String? unit,
    double? taxRate,
    DateTime? createdAt,
    String? categoryName,
  }) {
    return Product(
      id: id ?? this.id,
      barcode: barcode ?? this.barcode,
      name: name ?? this.name,
      buyPrice: buyPrice ?? this.buyPrice,
      sellPrice: sellPrice ?? this.sellPrice,
      stock: stock ?? this.stock,
      minStockLevel: minStockLevel ?? this.minStockLevel,
      category: category ?? this.category,
      categoryId: categoryId ?? this.categoryId,
      unit: unit ?? this.unit,
      taxRate: taxRate ?? this.taxRate,
      createdAt: createdAt ?? this.createdAt,
      categoryName: categoryName ?? this.categoryName,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'barcode': barcode,
      'name': name,
      'buyPrice': buyPrice,
      'sellPrice': sellPrice,
      'stock': stock,
      'minStockLevel': minStockLevel,
      'categoryId': categoryId,
      'unit': unit,
      'taxRate': taxRate,
      'createdAt': createdAt?.toIso8601String(),
    };
  }

  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id'],
      barcode: map['barcode'] ?? '',
      name: map['name'] ?? '',
      buyPrice: (map['buyPrice'] ?? 0.0).toDouble(),
      sellPrice: (map['sellPrice'] ?? 0.0).toDouble(),
      stock: (map['stock'] ?? 0.0).toDouble(),
      minStockLevel: (map['minStockLevel'] ?? 5.0).toDouble(),
      category: map['category'] ?? 'Genel',
      categoryId: map['categoryId'],
      unit: map['unit'] ?? 'Adet',
      taxRate: (map['taxRate'] ?? 20.0).toDouble(),
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'])
          : null,
      categoryName: map['categoryName'] ?? 'Genel', // JOIN'den gelen
    );
  }
}
