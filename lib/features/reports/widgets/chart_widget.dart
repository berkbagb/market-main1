import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:market/features/reports/reports_provider.dart';
import 'package:market/core/theme.dart';
import 'package:market/core/widgets/glass_card.dart';

class ReportChartWidget extends ConsumerWidget {
  const ReportChartWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chartData = ref.watch(periodChartProvider);

    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ciro Trendi',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 160,
            child: chartData.when(
              data: (data) {
                debugPrint('🎨 Chart rendering data: $data');

                // Veri yoksa info göster
                if (data.isEmpty || data.every((d) => d == 0.0)) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.trending_flat,
                          size: 48,
                          color: Colors.white54,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Satış verisi yükleniyor...',
                          style: TextStyle(color: Colors.white54, fontSize: 16),
                        ),
                      ],
                    ),
                  );
                }

                // SPARKLINE - Tek/çok gün fark etmez
                return _buildSparkline(data);
              },
              loading: () => const Center(
                child: CircularProgressIndicator(color: MarketTheme.primary),
              ),
              error: (e, _) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline, size: 32, color: Colors.orange),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('Veri hatası: $e'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSparkline(List<double> data) {
    final spots = data
        .asMap()
        .entries
        .map((e) => FlSpot(e.key.toDouble(), e.value))
        .toList();

    return LineChart(
      LineChartData(
        lineTouchData: const LineTouchData(enabled: false),
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.4,
            color: MarketTheme.primary,
            barWidth: 2,
            isStrokeCapRound: true,
            dotData: const FlDotData(
              show: false,
            ), // Dots kaldırıldı - clean sparkline
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                colors: [
                  MarketTheme.primary.withOpacity(0.3),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ],
        minY: 0,
        minX: 0,
      ),
    );
  }
}
