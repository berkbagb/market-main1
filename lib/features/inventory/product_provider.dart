import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:market/core/database_helper.dart'; // Dosya yolundan emin ol
import 'package:market/core/models/product_model.dart';
import 'dart:developer' as dev;

// 1. Seçili Kategoriyi Tutacak Provider (null = Tümü)
final selectedCategoryProvider = StateProvider<int?>((ref) => null);

// 2. Arama Metnini Tutacak Provider
final searchQueryProvider = StateProvider<String>((ref) => "");

// 3. Ana Ürün Listesi Provider'ı
final productsProvider =
    StateNotifierProvider<ProductsNotifier, AsyncValue<List<Product>>>((ref) {
      return ProductsNotifier(ref);
    });

class ProductsNotifier extends StateNotifier<AsyncValue<List<Product>>> {
  final Ref ref;
  List<Product> _allProducts = []; // Veritabanındaki ham liste

  ProductsNotifier(this.ref) : super(const AsyncValue.loading()) {
    loadProducts();
  }

  // Satış sonrası stok yenileme - market_provider.dart'dan çağrılır
  Future<void> refreshAfterSale() async {
    await getProductsWithCategoryNames();
    // Filtreleri invalidate et (arama/kategori reset)
    ref.invalidate(searchQueryProvider);
    ref.invalidate(selectedCategoryProvider);
    dev.log("Stok satış sonrası yenilendi (kategori isimli)");
  }

  // Veritabanından verileri çek
  Future<void> loadProducts() async {
    try {
      final data = await DatabaseHelper.instance.getAllProducts();
      _allProducts = data.map((e) => Product.fromMap(e)).toList();
      _applyFilters(); // Veri gelince filtreleri hemen uygula
      dev.log("Ürünler DB'den yüklendi: ${_allProducts.length} adet");
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> getProductsWithCategoryNames() async {
    try {
      final data = await DatabaseHelper.instance.getProducts();
      _allProducts = data.map((e) => Product.fromMap(e)).toList();
      _applyFilters();
    } catch (e) {
      dev.log("Kategori isimli ürün yüklenemedi: $e");
      await loadProducts(); // Fallback
    }
  }

  // Filtreleme Mantığı (Hem Arama Hem Kategori)
  void _applyFilters() {
    final search = ref.read(searchQueryProvider).toLowerCase();
    final catId = ref.read(selectedCategoryProvider);

    final filtered = _allProducts.where((p) {
      final matchesSearch =
          p.name.toLowerCase().contains(search) || p.barcode.contains(search);
      // Eğer catId null ise tüm kategoriler uyar, değilse categoryId eşleşmeli
      final matchesCategory = catId == null || p.categoryId == catId;

      return matchesSearch && matchesCategory;
    }).toList();

    state = AsyncValue.data(filtered);
  }

  // UI'dan çağrılacak metodlar
  void filterBySearch(String query) {
    ref.read(searchQueryProvider.notifier).state = query;
    _applyFilters();
  }

  void filterByCategory(int? id) {
    ref.read(selectedCategoryProvider.notifier).state = id;
    _applyFilters();
  }

  // DB İşlemleri
  Future<void> addProduct(Product p) async {
    await DatabaseHelper.instance.insertProduct(p.toMap());
    await loadProducts();
  }

  Future<void> updateProduct(Product p) async {
    await DatabaseHelper.instance.updateProduct(p.toMap());
    await loadProducts();
  }

  Future<void> deleteProduct(int id) async {
    await DatabaseHelper.instance.deleteProduct(id);
    await loadProducts();
  }
}

// 4. Kategori Listesi Provider'ı (Üstteki Chip'ler için)
final categoryProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  return await DatabaseHelper.instance.getAllCategories();
});
