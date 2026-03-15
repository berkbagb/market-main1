import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:market/core/database_helper.dart';
import 'package:intl/intl.dart';

// --- MODELLER ---

class ReportStats {
  final double totalRevenue;
  final double totalProfit;
  final int totalSales;
  final Map<String, double> paymentBreakdown;
  final List<Map<String, dynamic>> rawSales;

  ReportStats({
    required this.totalRevenue,
    required this.totalProfit,
    required this.totalSales,
    required this.paymentBreakdown,
    required this.rawSales,
  });
}

// --- NOTIFIER ---

class ReportsNotifier extends AsyncNotifier<ReportStats> {
  @override
  Future<ReportStats> build() async {
    return _fetchReportData();
  }

  Future<ReportStats> _fetchReportData() async {
    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);

    final List<Map<String, dynamic>> sales = await db.query(
      'sales',
      where: "createdAt LIKE ? AND isReturned = 0",
      whereArgs: ["$todayStr%"],
      orderBy: 'createdAt DESC',
    );

    double revenue = 0;
    double profit = 0;

    // UI'da "0" görünmesi için varsayılan değerleri baştan set ediyoruz
    Map<String, double> breakdown = {
      "NAKIT": 0.0,
      "KART": 0.0,
      "VERESIYE": 0.0,
    };

    for (var sale in sales) {
      final double saleTotal = (sale['totalAmount'] as num?)?.toDouble() ?? 0.0;
      final double saleProfit =
          (sale['totalProfit'] as num?)?.toDouble() ?? 0.0;

      revenue += saleTotal;
      profit += saleProfit;

      String method = sale['paymentMethod']
          .toString()
          .toUpperCase()
          .replaceAll('İ', 'I')
          .trim();

      breakdown[method] = (breakdown[method] ?? 0.0) + saleTotal;
    }

    return ReportStats(
      totalRevenue: revenue,
      totalProfit: profit,
      totalSales: sales.length,
      paymentBreakdown: breakdown,
      rawSales: sales,
    );
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchReportData());
  }
}

// --- PROVIDER TANIMLARI ---

final reportsProvider = AsyncNotifierProvider<ReportsNotifier, ReportStats>(() {
  return ReportsNotifier();
});

/// Haftalık Grafik Verisi (Son 7 Günü Sıralı Getirir)
final weeklyChartProvider = FutureProvider<List<double>>((ref) async {
  final db = await DatabaseHelper.instance.database;

  // SQLite'da tarihleri günlere göre gruplayıp toplamları çekiyoruz
  final List<Map<String, dynamic>> res = await db.rawQuery('''
    SELECT 
      date(createdAt) as sale_date, 
      SUM(totalAmount) as total 
    FROM sales 
    WHERE createdAt >= date('now', '-6 days') AND isReturned = 0
    GROUP BY sale_date
    ORDER BY sale_date ASC
  ''');

  // Grafiklerin doğru görünmesi için son 7 günün boş haritasını oluşturuyoruz
  Map<String, double> last7Days = {};
  for (int i = 6; i >= 0; i--) {
    final date = DateTime.now().subtract(Duration(days: i));
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    last7Days[dateStr] = 0.0;
  }

  // Veritabanından gelen verileri haritaya yerleştiriyoruz
  for (var row in res) {
    final String? date = row['sale_date']?.toString();
    if (date != null && last7Days.containsKey(date)) {
      last7Days[date] = (row['total'] as num?)?.toDouble() ?? 0.0;
    }
  }

  return last7Days.values.toList();
});
