import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market/core/theme.dart';
import 'package:market/core/widgets/base_scaffold.dart';
import 'package:market/core/widgets/glass_card.dart';
import 'package:market/features/reports/reports_provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(reportsProvider);
    final weeklyAsync = ref.watch(weeklyChartProvider);

    return MarketScaffold(
      body: reportsAsync.when(
        data: (stats) => SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(ref),
              const SizedBox(height: 32),

              // --- ANA İSTATİSTİK KARTLARI ---
              _buildMainStats(stats),
              const SizedBox(height: 24),

              // --- HAFTALIK GRAFİK ALANI ---
              _buildSectionHeader("HAFTALIK SATIŞ TRENDİ"),
              const SizedBox(height: 16),
              weeklyAsync.when(
                data: (chartData) => _buildChartCard(chartData),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text("Grafik hatası: $e"),
              ),
              const SizedBox(height: 24),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: _buildPaymentDistribution(stats)),
                  const SizedBox(width: 24),
                  Expanded(flex: 1, child: _buildQuickActions(ref)),
                ],
              ),
            ],
          ),
        ),
        loading: () => const Center(
          child: CircularProgressIndicator(color: MarketTheme.primary),
        ),
        error: (e, _) => Center(child: Text("Hata: $e")),
      ),
    );
  }

  Widget _buildHeader(WidgetRef ref) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "FİNANSAL ÖZET",
              style: TextStyle(
                color: MarketTheme.primary,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
                fontSize: 11,
              ),
            ),
            Text(
              "İşletme Analizi",
              style: GoogleFonts.plusJakartaSans(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                letterSpacing: -1,
              ),
            ),
          ],
        ),
        _buildDateCard(),
      ],
    );
  }

  Widget _buildDateCard() {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          const Icon(
            Icons.calendar_today_rounded,
            color: MarketTheme.primary,
            size: 18,
          ),
          const SizedBox(width: 12),
          Text(
            DateFormat('dd MMMM', 'tr_TR').format(DateTime.now()),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildMainStats(ReportStats stats) {
    return Row(
      children: [
        _statBox(
          "Ciro",
          "${stats.totalRevenue.toStringAsFixed(0)} ₺",
          Icons.payments_rounded,
          Colors.greenAccent,
        ),
        const SizedBox(width: 16),
        _statBox(
          "Kâr",
          "${stats.totalProfit.toStringAsFixed(0)} ₺",
          Icons.auto_graph_rounded,
          MarketTheme.primary,
        ),
        const SizedBox(width: 16),
        _statBox(
          "İşlem",
          "${stats.totalSales}",
          Icons.receipt_long_rounded,
          Colors.orangeAccent,
        ),
      ],
    );
  }

  Widget _statBox(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: GlassCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 20),
            Text(
              value,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                letterSpacing: -1,
              ),
            ),
            Text(
              title,
              style: TextStyle(
                color: Colors.white.withOpacity(0.3),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- GRAFİK WIDGETI ---
  Widget _buildChartCard(List<double> data) {
    return GlassCard(
      height: 250,
      padding: const EdgeInsets.fromLTRB(10, 24, 24, 10),
      child: LineChart(
        LineChartData(
          gridData: const FlGridData(show: false),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: data
                  .asMap()
                  .entries
                  .map((e) => FlSpot(e.key.toDouble(), e.value))
                  .toList(),
              isCurved: true,
              color: MarketTheme.primary,
              barWidth: 4,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                color: MarketTheme.primary.withOpacity(0.1),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: Colors.white30,
        fontWeight: FontWeight.bold,
        fontSize: 12,
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildPaymentDistribution(ReportStats stats) {
    return GlassCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Ödeme Dağılımı",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          ...stats.paymentBreakdown.entries.map((e) {
            double perc = stats.totalRevenue > 0
                ? e.value / stats.totalRevenue
                : 0;
            return _progressRow(e.key, e.value, perc);
          }),
        ],
      ),
    );
  }

  Widget _progressRow(String label, double val, double perc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label),
              Text(
                "${val.toStringAsFixed(0)} ₺",
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: perc,
            backgroundColor: Colors.white10,
            color: MarketTheme.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions(WidgetRef ref) {
    return Column(
      children: [
        _actionBtn("Z Raporu", Icons.print_rounded, () {}),
        const SizedBox(height: 12),
        _actionBtn(
          "Yenile",
          Icons.refresh_rounded,
          () => ref.read(reportsProvider.notifier).refresh(),
        ),
      ],
    );
  }

  Widget _actionBtn(String t, IconData i, VoidCallback o) {
    return GlassCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        onTap: o,
        leading: Icon(i, color: MarketTheme.primary),
        title: Text(t, style: const TextStyle(fontSize: 13)),
      ),
    );
  }
}
