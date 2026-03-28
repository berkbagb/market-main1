import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:market/core/database_helper.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';

// --- MODELLER ---

class ReportStats {
  final double totalRevenue;
  final double totalProfit;
  final int totalSales;
  final Map<String, double> paymentBreakdown;
  final List<TopProduct> topProducts;

  ReportStats({
    required this.totalRevenue,
    required this.totalProfit,
    required this.totalSales,
    required this.paymentBreakdown,
    required this.topProducts,
  });
}

class TopProduct {
  final String name;
  final int quantity;
  final double total;

  TopProduct({required this.name, required this.quantity, required this.total});
}

// --- ZAMAN ARALIĞI PROVIDER ---
// Rapor sayfasındaki tarih filtresini tutar
final reportFilterProvider = StateProvider<DateTimeRange>((ref) {
  final now = DateTime.now();
  return DateTimeRange(
    start: DateTime(now.year, now.month, now.day, 0, 0),
    end: DateTime(now.year, now.month, now.day, 23, 59),
  );
});

// --- ANA RAPOR PROVIDER ---
final reportsProvider = FutureProvider<ReportStats>((ref) async {
  final range = ref.watch(reportFilterProvider);
  final db = DatabaseHelper.instance;

  // 1. Belirlenen tarih aralığındaki tüm satışları çek
  final sales = await db.getSalesByRange(range.start, range.end);

  // 2. En çok satan ürünleri çek
  final topProductsData = await db.getTopSellingProducts(
    range.start,
    range.end,
  );

  double revenue = 0;
  double profit = 0;

  // Ödeme yöntemlerini standartlaştırıyoruz
  Map<String, double> breakdown = {
    "Nakit": 0.0,
    "Kredi Kartı": 0.0,
    "Veresiye": 0.0,
  };

  for (var sale in sales) {
    final double saleTotal = (sale['totalAmount'] as num?)?.toDouble() ?? 0.0;
    final double saleProfit = (sale['profit'] as num?)?.toDouble() ?? 0.0;

    revenue += saleTotal;
    profit += saleProfit;

    // Veritabanından gelen ödeme yöntemini eşleştir
    String method = sale['paymentMethod']?.toString() ?? 'Nakit';
    if (method.toUpperCase().contains("NAKIT")) method = "Nakit";
    if (method.toUpperCase().contains("KART")) method = "Kredi Kartı";
    if (method.toUpperCase().contains("VERESİYE") ||
        method.toUpperCase().contains("VERESIYE"))
      method = "Veresiye";

    breakdown[method] = (breakdown[method] ?? 0.0) + saleTotal;
  }

  // Ürün verilerini modele dönüştür
  final productList = topProductsData
      .map(
        (p) => TopProduct(
          name: p['productName'] ?? 'Bilinmeyen',
          quantity: (p['totalQty'] as num? ?? 0).toInt(),
          total: (p['totalSum'] as num? ?? 0)
              .toDouble(), // Sorguda 'totalSum' dediğimiz için burası da öyle kalmalı
        ),
      )
      .toList();

  return ReportStats(
    totalRevenue: revenue,
    totalProfit: profit,
    totalSales: sales.length,
    paymentBreakdown: breakdown,
    topProducts: productList,
  );
});

// --- HAFTALIK GRAFİK PROVIDER ---
final weeklyChartProvider = FutureProvider<List<double>>((ref) async {
  final db = await DatabaseHelper.instance.database;

  final List<Map<String, dynamic>> res = await db.rawQuery('''
    SELECT 
      date(createdAt) as sale_date, 
      SUM(totalAmount) as total 
    FROM sales 
    WHERE createdAt >= date('now', '-6 days') AND isReturned = 0
    GROUP BY sale_date
    ORDER BY sale_date ASC
  ''');

  Map<String, double> last7Days = {};
  for (int i = 6; i >= 0; i--) {
    final date = DateTime.now().subtract(Duration(days: i));
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    last7Days[dateStr] = 0.0;
  }

  for (var row in res) {
    final String? date = row['sale_date']?.toString();
    if (date != null && last7Days.containsKey(date)) {
      last7Days[date] = (row['total'] as num?)?.toDouble() ?? 0.0;
    }
  }

  return last7Days.values.toList();
});
