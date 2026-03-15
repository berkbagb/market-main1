import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:market/core/database_helper.dart';
import 'package:market/core/models/product_model.dart';

/// Ürünlerin listesini ve filtreleme durumunu yöneten Provider
final productsProvider =
    StateNotifierProvider<ProductsNotifier, AsyncValue<List<Product>>>((ref) {
      return ProductsNotifier();
    });

/// Arama çubuğu için kullanılan basit bir StateProvider
final productSearchQueryProvider = StateProvider<String>((ref) => "");

class ProductsNotifier extends StateNotifier<AsyncValue<List<Product>>> {
  // Veritabanından gelen orijinal liste (Filtreleme yaparken referans almak için)
  List<Product> _allProducts = [];

  ProductsNotifier() : super(const AsyncValue.loading()) {
    loadProducts();
  }

  /// Veritabanındaki tüm ürünleri yükler
  Future<void> loadProducts() async {
    try {
      state = const AsyncValue.loading();
      final data = await DatabaseHelper.instance.getAllProducts();
      _allProducts = data.map((item) => Product.fromMap(item)).toList();
      state = AsyncValue.data(_allProducts);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  /// Yeni ürün ekler ve listeyi tazeler
  Future<void> addProduct(Product product) async {
    try {
      await DatabaseHelper.instance.insertProduct(product.toMap());
      await loadProducts();
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  /// Mevcut ürünü günceller (Fiyat veya Stok değişimi dahil)
  Future<void> updateProduct(Product product) async {
    if (product.id == null) return;
    try {
      await DatabaseHelper.instance.updateProduct(product.toMap());
      await loadProducts();
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  /// Ürünü ID üzerinden siler
  Future<void> deleteProduct(int id) async {
    try {
      await DatabaseHelper.instance.deleteProduct(id);
      await loadProducts();
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  /// Arama sorgusuna göre listeyi anlık filtreler
  void filterProducts(String query) {
    if (query.isEmpty) {
      state = AsyncValue.data(_allProducts);
    } else {
      final lower = query.toLowerCase();
      final filtered = _allProducts.where((p) {
        return p.name.toLowerCase().contains(lower) ||
            p.barcode.contains(lower);
      }).toList();
      state = AsyncValue.data(filtered);
    }
  }
}
