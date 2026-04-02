import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:market/core/database_helper.dart';
import 'package:market/features/customers/customer_provider.dart';
import 'package:market/core/models/product_model.dart';
import 'package:market/core/printer_service.dart';
import '../settings/settings_provider.dart';
import '../inventory/product_provider.dart';
import 'dart:developer' as dev;
import 'package:flutter/material.dart';

// --- ARAYÜZ VE DURUM PROVIDERS ---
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

// --- HATA BURADAYDI: ARTIK TARİH PARAMETRELERİYLE ÇALIŞIYOR ---
final topProductsProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final now = DateTime.now();
  // Dashboard için son 30 günün en çok satanlarını getiriyoruz
  final thirtyDaysAgo = now.subtract(const Duration(days: 30));

  // DatabaseHelper'daki güncel fonksiyona tarihleri gönderiyoruz
  return await DatabaseHelper.instance.getTopSellingProducts(
    thirtyDaysAgo,
    now,
  );
});

// --- SEPET VE SATIŞ SİSTEMİ (NOTIFIER) ---
final cartProvider =
    StateNotifierProvider<CartNotifier, List<Map<String, dynamic>>>((ref) {
      return CartNotifier(ref);
    });

class CartNotifier extends StateNotifier<List<Map<String, dynamic>>> {
  final Ref ref;
  CartNotifier(this.ref) : super([]);

  double get totalAmount =>
      state.fold(0.0, (sum, item) => sum + (item['price'] * item['qty']));

  double get totalProfit => state.fold(0.0, (sum, item) {
    final buy = (item['buyPrice'] as num?)?.toDouble() ?? 0.0;
    final sell = (item['price'] as num).toDouble();
    return sum + ((sell - buy) * item['qty']);
  });

  Future<bool> checkStock(String barcode, double requestedQty) async {
    final data = await DatabaseHelper.instance.getProductByBarcode(barcode);
    if (data == null) return false;

    // Veritabanındaki stok miktarını alıyoruz
    final double currentStock = (data['stock'] as num).toDouble();

    // İstenen miktar stoktan küçük veya eşitse true döner
    return currentStock >= requestedQty;
  }

  Future<bool> addToCart(String barcode) async {
    final cleanBarcode = barcode.trim();
    if (cleanBarcode.isEmpty) return false;

    final data = await DatabaseHelper.instance.getProductByBarcode(
      cleanBarcode,
    );
    if (data == null) return false;

    final product = Product.fromMap(data);
    final index = state.indexWhere(
      (item) => item['barcode'].toString().trim() == cleanBarcode,
    );
    final currentQty = index != -1
        ? (state[index]['qty'] as num).toDouble()
        : 0.0;
    final currentUnit = product.unit; // For new items, use from DB

    if (product.stock <= currentQty) return false;

    if (index != -1) {
      state = [
        for (int i = 0; i < state.length; i++)
          i == index
              ? {...state[i], 'qty': (state[i]['qty'] as num) + 1}
              : state[i],
      ];
    } else {
      state = [
        ...state,
        {
          'barcode': product.barcode,
          'name': product.name,
          'unit': product.unit,
          'price': product.sellPrice,
          'buyPrice': product.buyPrice,
          'qty': 1.0,
          'categoryIcon': data['icon'] ?? 'inventory_2',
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
      await Future.delayed(const Duration(milliseconds: 300));
      _printReceipt(cartSnapshot, total, finalMethod);
      clear();
      _invalidateAll();
    } catch (e) {
      dev.log("Satış Tamamlama Hatası: $e");
      rethrow;
    }
  }

  String _sanitizeMethod(String method) {
    final m = method.toUpperCase();
    if (m.contains("KART")) return "KART";
    if (m.contains("VERESİYE") || m.contains("BORÇ")) return "VERESİYE";
    return "NAKİT";
  }

  void _invalidateAll() {
    ref.invalidate(salesHistoryProvider);
    ref.invalidate(todayStatsProvider);
    ref.invalidate(
      topProductsProvider,
    ); // Satıştan sonra en çok satanları da tazele
    ref.read(productsProvider.notifier).refreshAfterSale();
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
