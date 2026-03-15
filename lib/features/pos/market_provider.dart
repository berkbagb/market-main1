import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:market/core/database_helper.dart';
import 'package:market/features/customers/customer_provider.dart';
import 'package:market/core/models/product_model.dart';
import 'package:market/core/printer_service.dart';
import '../settings/settings_provider.dart';
import 'dart:developer' as dev;

// --- ARAYÜZ VE DURUM PROVIDERS ---
final searchQueryProvider = StateProvider<String>((ref) => "");
final globalTaxProvider = StateProvider<double>((ref) => 20.0);

// --- VERİTABANI PROVIDERS (SADECE OKUMA) ---
final categoryProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  return await DatabaseHelper.instance.getAllCategories();
});

final stockLogsProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final db = await DatabaseHelper.instance.database;
  return await db.query('stock_logs', orderBy: 'createdAt DESC');
});

final salesHistoryProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  return await DatabaseHelper.instance.getSalesHistory();
});

final topProductsProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  return await DatabaseHelper.instance.getTopSellingProducts();
});

// --- ÜRÜN YÖNETİMİ (NOTIFIER) ---
final productsProvider =
    StateNotifierProvider<ProductsNotifier, AsyncValue<List<Product>>>((ref) {
      return ProductsNotifier();
    });

class ProductsNotifier extends StateNotifier<AsyncValue<List<Product>>> {
  List<Product> _allProducts = [];

  ProductsNotifier() : super(const AsyncValue.loading()) {
    loadProducts();
  }

  Future<void> loadProducts() async {
    try {
      final data = await DatabaseHelper.instance.getAllProducts();
      _allProducts = data.map((item) => Product.fromMap(item)).toList();
      state = AsyncValue.data(_allProducts);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  // Ürün Ekleme
  Future<void> addProduct(Product product) async {
    await DatabaseHelper.instance.insertProduct(product.toMap());
    await loadProducts();
  }

  // Ürün Güncelleme
  Future<void> updateProduct(Product product) async {
    if (product.id != null) {
      await DatabaseHelper.instance.updateProduct(product.toMap());
      await loadProducts();
    }
  }

  // Ürün Silme
  Future<void> deleteProduct(int id) async {
    await DatabaseHelper.instance.deleteProduct(id);
    await loadProducts();
  }

  // Filtreleme Mantığı
  void filterProducts(String query) {
    if (query.isEmpty) {
      state = AsyncValue.data(_allProducts);
    } else {
      final lower = query.toLowerCase();
      state = AsyncValue.data(
        _allProducts
            .where(
              (p) =>
                  p.name.toLowerCase().contains(lower) ||
                  p.barcode.contains(lower),
            )
            .toList(),
      );
    }
  }
}

// --- SEPET VE SATIŞ SİSTEMİ (NOTIFIER) ---
final cartProvider =
    StateNotifierProvider<CartNotifier, List<Map<String, dynamic>>>((ref) {
      return CartNotifier(ref);
    });

class CartNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final Ref ref;
  CartNotifier(this.ref) : super([]);

  // Getters: Toplam Tutar ve Toplam Kâr
  double get totalAmount =>
      state.fold(0.0, (sum, item) => sum + (item['price'] * item['qty']));

  double get totalProfit => state.fold(0.0, (sum, item) {
    final buy = (item['buyPrice'] as num?)?.toDouble() ?? 0.0;
    final sell = (item['price'] as num).toDouble();
    return sum + ((sell - buy) * item['qty']);
  });

  // Stok Kontrolü
  Future<bool> checkStock(String barcode, double requestedQty) async {
    final data = await DatabaseHelper.instance.getProductByBarcode(barcode);
    if (data == null) return false;
    return (data['stock'] as num).toDouble() >= requestedQty;
  }

  // Sepete Ekleme
  Future<bool> addToCart(String barcode) async {
    final data = await DatabaseHelper.instance.getProductByBarcode(barcode);
    if (data == null) return false;

    final product = Product.fromMap(data);
    final index = state.indexWhere((item) => item['barcode'] == barcode);
    final currentQty = index != -1
        ? (state[index]['qty'] as num).toDouble()
        : 0.0;

    // Stok Yetersizse ekleme yapma
    if (product.stock <= currentQty) return false;

    if (index != -1) {
      state = [
        for (int i = 0; i < state.length; i++)
          i == index ? {...state[i], 'qty': state[i]['qty'] + 1} : state[i],
      ];
    } else {
      state = [
        ...state,
        {
          'barcode': product.barcode,
          'name': product.name,
          'price': product.sellPrice,
          'buyPrice': product.buyPrice,
          'qty': 1.0,
        },
      ];
    }
    return true;
  }

  void updateQuantity(String barcode, double qty) {
    state = [
      for (final item in state)
        item['barcode'] == barcode ? {...item, 'qty': qty} : item,
    ];
  }

  void removeFromCart(String barcode) =>
      state = state.where((i) => i['barcode'] != barcode).toList();

  void clear() => state = [];

  // SATIŞI TAMAMLA
  Future<void> completeSale(String method, {int? customerId}) async {
    if (state.isEmpty) return;

    final String finalMethod = _sanitizeMethod(method);
    final double profit = totalProfit;
    final double total = totalAmount;
    final cartSnapshot = List<Map<String, dynamic>>.from(state);

    try {
      await DatabaseHelper.instance.completeSale(
        totalAmount: total,
        totalProfit: profit,
        items: cartSnapshot,
        paymentMethod: finalMethod,
        customerId: finalMethod == "VERESİYE" ? customerId : null,
      );

      // Yazıcı çıktısını arka planda başlat (Hata oluşsa bile satış iptal edilmez)
      _printReceipt(cartSnapshot, total, finalMethod);

      // Temizlik ve Senkronizasyon
      clear();
      _invalidateAll();
    } catch (e) {
      dev.log("Satış Tamamlama Hatası: $e");
      rethrow; // UI tarafında yakalamak istenirse
    }
  }

  String _sanitizeMethod(String method) {
    final m = method.toUpperCase();
    if (m.contains("KART")) return "KART";
    if (m.contains("VERESİYE") || m.contains("BORÇ")) return "VERESİYE";
    return "NAKİT";
  }

  // Tüm ekranları (Dashboard, Ürün Listesi, Müşteriler) günceller
  void _invalidateAll() {
    ref.invalidate(salesHistoryProvider);
    ref.invalidate(todayStatsProvider);
    ref.invalidate(weeklySalesProvider);
    ref.invalidate(topProductsProvider);
    ref.invalidate(stockLogsProvider);
    ref.read(productsProvider.notifier).loadProducts();
    ref.read(customersProvider.notifier).refresh();
  }

  Future<void> _printReceipt(List items, double total, String method) async {
    try {
      final store = ref.read(settingsProvider);
      final receiptData = {
        'items': items,
        'totalAmount': total,
        'paymentMethod': method,
        'storeName': store.name,
        'address': store.address,
        'phone': store.phone,
        'footer': store.footerNote,
      };
      final bytes = await PrinterService.createReceipt(receiptData);
      await PrinterService.printReceipt(bytes);
    } catch (e) {
      dev.log("Yazıcı Hatası: $e");
    }
  }
}

// --- ANALİTİK VE İSTATİSTİK PROVIDERS ---

// Günlük Ciro ve Kâr
final todayStatsProvider = FutureProvider<Map<String, double>>((ref) async {
  final sales = await ref.watch(salesHistoryProvider.future);
  final now = DateTime.now();

  double rev = 0;
  double prof = 0;
  for (var s in sales) {
    if (s['createdAt'] == null || s['isReturned'] == 1) continue;
    final d = DateTime.parse(s['createdAt']);
    if (d.day == now.day && d.month == now.month && d.year == now.year) {
      rev += (s['totalAmount'] as num).toDouble();
      prof += (s['totalProfit'] as num).toDouble();
    }
  }
  return {'revenue': rev, 'profit': prof};
});

// Haftalık Satış Grafiği Verisi
final weeklySalesProvider = FutureProvider<List<double>>((ref) async {
  final sales = await ref.watch(salesHistoryProvider.future);
  final now = DateTime.now();
  List<double> totals = List.filled(7, 0.0);

  for (var s in sales) {
    if (s['isReturned'] == 1 || s['createdAt'] == null) continue;
    final d = DateTime.parse(s['createdAt']);
    final diff = now.difference(d).inDays;

    // Son 7 güne ait verileri dizine yerleştir
    if (diff >= 0 && diff < 7) {
      totals[6 - diff] += (s['totalAmount'] as num).toDouble();
    }
  }
  return totals;
});
