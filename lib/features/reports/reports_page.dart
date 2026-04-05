import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:market/core/theme.dart';
import 'package:market/core/widgets/base_scaffold.dart';
import 'package:market/core/widgets/glass_card.dart';
import 'package:market/features/reports/reports_provider.dart';
import 'package:market/features/reports/widgets/animated_counter.dart';
import 'package:market/features/reports/widgets/chart_widget.dart';
import 'package:market/features/settings/settings_provider.dart';

class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage>
    with TickerProviderStateMixin {
  late TabController _tabController;
  DateTimeRange _currentRange = DateTimeRange(
    start: DateTime.now(),
    end: DateTime.now(),
  );

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _currentRange = DateTimeRange(
      start: DateTime(now.year, now.month, now.day),
      end: DateTime(now.year, now.month, now.day, 23, 59, 59),
    );
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(reportFilterProvider.notifier).state = _currentRange;
    });
  }

  void _onTabChanged() {
    final now = DateTime.now();
    DateTimeRange newRange;
    switch (_tabController.index) {
      case 0: // Bugün
        newRange = DateTimeRange(
          start: DateTime(now.year, now.month, now.day),
          end: DateTime(now.year, now.month, now.day, 23, 59, 59),
        );
        break;
      case 1: // Son 7 gün
        newRange = DateTimeRange(
          start: now.subtract(const Duration(days: 6)),
          end: DateTime(now.year, now.month, now.day, 23, 59, 59),
        );
        break;
      case 2: // Son 30 gün
        newRange = DateTimeRange(
          start: now.subtract(const Duration(days: 29)),
          end: DateTime(now.year, now.month, now.day, 23, 59, 59),
        );
        break;
      default:
        newRange = _currentRange;
    }
    setState(() {
      _currentRange = newRange;
    });
    ref.read(reportFilterProvider.notifier).state = newRange;
    ref.invalidate(reportsProvider);
    ref.invalidate(periodChartProvider);
  }

  Future<void> _selectDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: _currentRange,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.fromSeed(seedColor: MarketTheme.primary),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      final endOfDay = DateTime(
        picked.end.year,
        picked.end.month,
        picked.end.day,
        23,
        59,
        59,
      );
      final newRange = DateTimeRange(start: picked.start, end: endOfDay);
      setState(() {
        _currentRange = newRange;
      });
      ref.read(reportFilterProvider.notifier).state = newRange;
      ref.invalidate(reportsProvider);
      ref.invalidate(periodChartProvider);
    }
  }

  void _refreshData() {
    ref.invalidate(reportsProvider);
    ref.invalidate(periodChartProvider);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Veriler yenilendi')));
  }

  void _generateZReport() {
    ref.read(zReportProvider.future).then((data) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Z Raporu oluşturuldu: ${data['revenue'].toStringAsFixed(2)} ₺',
          ),
          backgroundColor: Colors.green,
        ),
      );
    });
  }

  Widget _buildStatCard({
    required IconData icon,
    required String title,
    required double value,
    required double changePercent,
    required Color color,
  }) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color, size: 32),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: changePercent > 0
                      ? Colors.green.withOpacity(0.2)
                      : Colors.red.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${changePercent > 0 ? '+' : ''}${changePercent.toStringAsFixed(1)}%',
                  style: TextStyle(
                    color: changePercent > 0 ? Colors.green : Colors.red,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          if (title == 'İşlem Sayısı')
            Text(
              '$value',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 28,
                color: Colors.white,
              ),
            )
          else if (title == 'Toplam Ciro' || title == 'Kâr')
            AnimatedCounter(value: value, decimals: 0, suffix: ' ₺')
          else
            AnimatedCounter(value: value, decimals: 0),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(settingsProvider);
    final reportsAsync = ref.watch(reportsProvider);
    final zReportAsync = ref.watch(zReportProvider);

    return MarketScaffold(
      title: 'Raporlar',
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            // Header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        store.name.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1,
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: MarketTheme.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            DateFormat('dd MMM yyyy').format(DateTime.now()),
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.6),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                GlassCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: GestureDetector(
                    onTap: _selectDateRange,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.calendar_month, color: MarketTheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          '${DateFormat('dd/MM').format(_currentRange.start)} - ${DateFormat('dd/MM').format(_currentRange.end)}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Icon(Icons.arrow_drop_down, color: Colors.white54),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            // Sekmeler
            TabBar(
              controller: _tabController,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white54,
              // Background kaldırıldı, varsayılan underline aktif
              labelStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
              unselectedLabelStyle: const TextStyle(fontSize: 14),
              tabs: const [
                Tab(text: 'Bugün'),
                Tab(text: '7 Gün'),
                Tab(text: '30 Gün'),
              ],
            ),
            const SizedBox(height: 24),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildContent(reportsAsync, zReportAsync),
                  _buildContent(reportsAsync, zReportAsync),
                  _buildContent(reportsAsync, zReportAsync),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(
    AsyncValue<ReportStats> reportsAsync,
    AsyncValue<Map<String, dynamic>> zAsync,
  ) {
    return Row(
      children: [
        // Sol: Stats
        Expanded(
          flex: 2,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: reportsAsync.when(
                      data: (data) => _buildStatCard(
                        icon: Icons.trending_up,
                        title: 'Toplam Ciro',
                        value: data.totalRevenue,
                        changePercent: data.revenueChangePercent,
                        color: MarketTheme.primary,
                      ),
                      loading: () => const GlassCard(
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (e, _) => GlassCard(child: Text('Hata: $e')),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: reportsAsync.when(
                      data: (data) => _buildStatCard(
                        icon: Icons.savings,
                        title: 'Kâr',
                        value: data.totalProfit,
                        changePercent: data.profitChangePercent,
                        color: Colors.green,
                      ),
                      loading: () => const GlassCard(
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (e, _) => GlassCard(child: Text('Hata: $e')),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: reportsAsync.when(
                      data: (data) => _buildStatCard(
                        icon: Icons.receipt_long,
                        title: 'İşlem Sayısı',
                        value: data.totalSales.toDouble(),
                        changePercent: 0.0,
                        color: MarketTheme.accent,
                      ),
                      loading: () => const GlassCard(
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (e, _) => GlassCard(child: Text('Hata: $e')),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Expanded(child: const ReportChartWidget()),
            ],
          ),
        ),
        const SizedBox(width: 24),
        // Sağ: Ödemeler + Butonlar
        Expanded(
          flex: 1,
          child: Column(
            children: [
              reportsAsync.when(
                data: (data) => GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Ödeme Yöntemleri',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 20),
                      ...data.paymentBreakdown.entries.map(
                        (e) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: e.key == 'Nakit'
                                      ? Colors.green
                                      : e.key == 'Kredi Kartı'
                                      ? Colors.blue
                                      : Colors.orange,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                e.key,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${e.value.toStringAsFixed(0)} ₺',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                loading: () => const GlassCard(
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => GlassCard(child: Text('Hata: $e')),
              ),
              const SizedBox(height: 16),
              // Top 3 Ürün
              reportsAsync.when(
                data: (data) => GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'En Çok Satan 3 Ürün',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...data.topProducts
                          .take(3)
                          .map(
                            (p) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  Text(
                                    p.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${p.quantity} adet - ${p.total.toStringAsFixed(0)} ₺',
                                  ),
                                ],
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
                loading: () => const SizedBox(height: 80),
                error: (e, _) => GlassCard(child: Text('Hata: $e')),
              ),
              const SizedBox(height: 16),
              // Kritik Stok
              ref
                  .watch(lowStockProvider)
                  .when(
                    data: (products) => GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.warning,
                                color: Colors.orange,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'Kritik Stok',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (products.isEmpty)
                            const Text(
                              'Yok',
                              style: TextStyle(color: Colors.green),
                            )
                          else
                            ...products.map(
                              (p) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '${p['name']} (${p['stock']} / ${p['minStockLevel']})',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.orange,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    loading: () => const SizedBox(height: 80),
                    error: (e, _) => GlassCard(child: Text('Hata: $e')),
                  ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _refreshData,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Yenile'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: MarketTheme.primary.withOpacity(0.5),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _generateZReport,
                      icon: const Icon(Icons.print),
                      label: const Text('Z Raporu'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: MarketTheme.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
}
