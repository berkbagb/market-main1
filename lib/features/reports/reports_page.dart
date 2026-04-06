import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:market/core/theme.dart';
import 'package:market/core/widgets/base_scaffold.dart';
import 'package:market/core/widgets/glass_card.dart';
import 'package:market/features/reports/reports_provider.dart';
import 'package:market/features/reports/widgets/animated_counter.dart';
import 'package:market/features/reports/widgets/chart_widget.dart';
import 'package:market/features/settings/settings_provider.dart' as settings;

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
    if (!_tabController.indexIsChanging) {
      final now = DateTime.now();
      DateTimeRange newRange;
      switch (_tabController.index) {
        case 0:
          newRange = DateTimeRange(
            start: DateTime(now.year, now.month, now.day),
            end: DateTime(now.year, now.month, now.day, 23, 59, 59),
          );
          break;
        case 1:
          newRange = DateTimeRange(
            start: now.subtract(const Duration(days: 6)),
            end: DateTime(now.year, now.month, now.day, 23, 59, 59),
          );
          break;
        case 2:
          newRange = DateTimeRange(
            start: now.subtract(const Duration(days: 29)),
            end: DateTime(now.year, now.month, now.day, 23, 59, 59),
          );
          break;
        default:
          newRange = _currentRange;
      }
      _updateRange(newRange);
    }
  }

  void _updateRange(DateTimeRange range) {
    setState(() => _currentRange = range);
    ref.read(reportFilterProvider.notifier).state = range;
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
            colorScheme: ColorScheme.dark(
              primary: MarketTheme.primary,
              onPrimary: Colors.white,
              surface: const Color(0xFF1A1A1A),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      _updateRange(
        DateTimeRange(
          start: picked.start,
          end: DateTime(
            picked.end.year,
            picked.end.month,
            picked.end.day,
            23,
            59,
            59,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(settings.settingsProvider);
    final reportsAsync = ref.watch(reportsProvider);

    return MarketScaffold(
      title: 'Raporlar',
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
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
                      Text(
                        DateFormat('dd MMMM yyyy').format(_currentRange.start),
                        style: TextStyle(color: Colors.white.withOpacity(0.5)),
                      ),
                    ],
                  ),
                ),
                _buildDatePickerButton(),
              ],
            ),
            const SizedBox(height: 32),
            TabBar(
              controller: _tabController,
              indicatorSize: TabBarIndicatorSize.label,
              indicatorColor: MarketTheme.primary,
              tabs: const [
                Tab(text: 'Bugün'),
                Tab(text: '7 Gün'),
                Tab(text: '30 Gün'),
              ],
            ),
            const SizedBox(height: 24),
            Expanded(
              child: reportsAsync.when(
                data: (data) => _buildDashboardContent(data),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Hata: $e')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDatePickerButton() {
    return GestureDetector(
      onTap: _selectDateRange,
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.calendar_today, color: MarketTheme.primary),
            const SizedBox(width: 10),
            Text(
              '${DateFormat('dd/MM').format(_currentRange.start)} - ${DateFormat('dd/MM').format(_currentRange.end)}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboardContent(ReportStats data) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      'Ciro',
                      data.totalRevenue,
                      Icons.trending_up,
                      MarketTheme.primary,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildStatCard(
                      'Kar',
                      data.totalProfit,
                      Icons.savings,
                      Colors.green,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildStatCard(
                      'Islem',
                      data.totalSales.toDouble(),
                      Icons.receipt,
                      MarketTheme.accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const Expanded(child: ReportChartWidget()),
            ],
          ),
        ),
        const SizedBox(width: 24),
        Expanded(
          child: Column(
            children: [
              _buildPaymentBreakdown(data),
              const Spacer(),
              _buildActionButtons(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
    String title,
    double value,
    IconData icon,
    Color color,
  ) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          AnimatedCounter(
            value: value,
            decimals: title == 'Islem' ? 0 : 0,
            suffix: title == 'Islem' ? '' : ' TL',
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentBreakdown(ReportStats data) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Odeme Dagilimi',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 16),
          ...data.paymentBreakdown.entries.map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(e.key)),
                  Text('${e.value.toStringAsFixed(0)} TL'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        ElevatedButton.icon(
          onPressed: () => ref.invalidate(reportsProvider),
          icon: const Icon(Icons.refresh),
          label: const Text('Yenile'),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.print),
          label: const Text('Z Raporu'),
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
