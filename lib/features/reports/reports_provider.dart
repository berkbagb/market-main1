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
  final double revenueChangePercent;
  final double profitChangePercent;

  ReportStats({
    required this.totalRevenue,
    required this.totalProfit,
    required this.totalSales,
    required this.paymentBreakdown,
    required this.topProducts,
    required this.revenueChangePercent,
    required this.profitChangePercent,
  });
}

class TopProduct {
  final String name;
  final int quantity;
  final double total;

  TopProduct({required this.name, required this.quantity, required this.total});
}

// --- ZAMAN ARALIĞI PROVIDER ---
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

  // 1. Current period
  final sales = await db.getSalesByRange(range.start, range.end);
  debugPrint(
    "🗓️ Filtre: ${range.start.toString().split(' ')[0]} - ${range.end.toString().split(' ')[0]} | Satış sayısı: ${sales.length}",
  );

  // Previous period for change %
  DateTimeRange prevRange;
  final duration = range.end.difference(range.start);
  prevRange = DateTimeRange(
    start: range.start.subtract(duration),
    end: range.start.subtract(const Duration(seconds: 1)),
  );

  final prevSales = await db.getSalesByRange(prevRange.start, prevRange.end);
  double prevRevenue = 0;
  double prevProfit = 0;
  for (var sale in prevSales) {
    prevRevenue += (sale['totalAmount'] as num?)?.toDouble() ?? 0.0;
    prevProfit += (sale['totalProfit'] as num?)?.toDouble() ?? 0.0;
  }

  // 2. Top products
  final topProductsData = await db.getTopSellingProducts(
    range.start,
    range.end,
  );

  double revenue = 0;
  double profit = 0;
  Map<String, double> breakdown = {
    "Nakit": 0.0,
    "Kredi Kartı": 0.0,
    "Veresiye": 0.0,
  };

  for (var sale in sales) {
    final double saleTotal = (sale['totalAmount'] as num?)?.toDouble() ?? 0.0;
    final double saleProfit = (sale['totalProfit'] as num?)?.toDouble() ?? 0.0;
    revenue += saleTotal;
    profit += saleProfit;

    String rawMethod = sale['paymentMethod']?.toString().trim() ?? 'Nakit';
    String method = rawMethod.toUpperCase();
    if (method.contains("NAKİT") || method.contains("NAKIT"))
      method = "Nakit";
    else if (method.contains("K.KARTI") ||
        method.contains("KART") ||
        method.contains("KREDI"))
      method = "Kredi Kartı";
    else if (method.contains("VERESİYE") || method.contains("VERE"))
      method = "Veresiye";
    else
      method = rawMethod;

    breakdown[method] = (breakdown[method] ?? 0.0) + saleTotal;
  }

  breakdown.removeWhere((key, value) => value == 0.0);

  final productList = topProductsData
      .map(
        (p) => TopProduct(
          name: p['productName'] ?? 'Bilinmeyen',
          quantity: (p['totalQty'] as num? ?? 0).toInt(),
          total: (p['totalSum'] as num? ?? 0).toDouble(),
        ),
      )
      .toList();

  double revenueChange = prevRevenue > 0
      ? ((revenue - prevRevenue) / prevRevenue * 100)
      : 0.0;
  double profitChange = prevProfit > 0
      ? ((profit - prevProfit) / prevProfit * 100)
      : 0.0;

  return ReportStats(
    totalRevenue: revenue,
    totalProfit: profit,
    totalSales: sales.length,
    paymentBreakdown: breakdown,
    topProducts: productList,
    revenueChangePercent: revenueChange,
    profitChangePercent: profitChange,
  );
});

// --- CHART PROVIDER - İYİLEŞTİRİLMİŞ ---
final periodChartProvider = FutureProvider<List<double>>((ref) async {
  final range = ref.watch(reportFilterProvider);

  final db = await DatabaseHelper.instance.database;
  final List<Map<String, dynamic>> res = await db.rawQuery(
    '''
    SELECT 
      date(createdAt) as sale_date, 
      SUM(totalAmount) as total 
    FROM sales 
    WHERE date(createdAt) BETWEEN ? AND ?
    GROUP BY date(createdAt)
    ORDER BY sale_date ASC
  ''',
    [
      range.start.toIso8601String().split('T')[0],
      range.end.toIso8601String().split('T')[0],
    ],
  );

  // Seçili aralıktaki tüm günleri 0.0 ile ilklendir
  Map<String, double> chartDataMap = {};
  final int dayCount = range.end.difference(range.start).inDays + 1;
  for (int i = 0; i < dayCount; i++) {
    final date = range.start.add(Duration(days: i));
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    chartDataMap[dateStr] = 0.0;
  }

  for (var row in res) {
    final String? date = row['sale_date']?.toString();
    if (date != null && chartDataMap.containsKey(date)) {
      chartDataMap[date] = (row['total'] as num?)?.toDouble() ?? 0.0;
    }
  }

  final chartList = chartDataMap.values.toList();
  debugPrint(
    '📊 Chart data (length: ${chartList.length}, range: $range): $chartList',
  );

  // Render garantisi: Boşsa minimum 1 eleman ekle
  if (chartList.isEmpty) {
    chartList.add(0.0);
  }

  return chartList;
});

// --- Z RAPORU PROVIDER ---
final zReportProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final today = DateTime.now();
  final start = DateTime(today.year, today.month, today.day, 0, 0);
  final end = DateTime(today.year, today.month, today.day, 23, 59);

  final db = DatabaseHelper.instance;
  final sales = await db.getSalesByRange(start, end);

  double revenue = 0, profit = 0;
  Map<String, double> breakdown = {
    "Nakit": 0.0,
    "Kredi Kartı": 0.0,
    "Veresiye": 0.0,
  };
  int salesCount = sales.length;

  for (var sale in sales) {
    final total = (sale['totalAmount'] as num?)?.toDouble() ?? 0.0;
    final saleProfit = (sale['totalProfit'] as num?)?.toDouble() ?? 0.0;
    revenue += total;
    profit += saleProfit;

    String method = (sale['paymentMethod'] ?? 'Nakit').toString().toUpperCase();
    if (method.contains('NAK'))
      method = 'Nakit';
    else if (method.contains('KART') || method.contains('KREDI'))
      method = 'Kredi Kartı';
    else if (method.contains('VERES'))
      method = 'Veresiye';

    breakdown[method] = (breakdown[method] ?? 0.0) + total;
  }

  breakdown.removeWhere((k, v) => v == 0);

  debugPrint('🧾 Z RAPORU - ${DateFormat('dd/MM/yyyy').format(today)}');
  debugPrint(
    'Ciro: ${revenue.toStringAsFixed(2)} ₺ | Kâr: ${profit.toStringAsFixed(2)} ₺ | İşlem: $salesCount',
  );
  debugPrint('Ödemeler: $breakdown');

  return {
    'date': DateFormat('dd/MM/yyyy').format(today),
    'revenue': revenue,
    'profit': profit,
    'salesCount': salesCount,
    'breakdown': breakdown,
  };
});

// --- KRİTİK STOK PROVIDER ---
final lowStockProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final db = DatabaseHelper.instance;
  return await db.getLowStockProducts();
});

// --- BUGÜN SATIŞ KONTROLÜ ---
final todayHasSalesProvider = FutureProvider.family<bool, DateTimeRange>((
  ref,
  range,
) async {
  final sales = await DatabaseHelper.instance.getSalesByRange(
    range.start,
    range.end,
  );
  return sales.isNotEmpty;
});
