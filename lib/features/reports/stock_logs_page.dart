import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market/core/theme.dart';
import 'package:market/core/widgets/base_scaffold.dart';
import 'package:market/core/widgets/glass_card.dart';
import 'package:market/features/pos/market_provider.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';

class StockLogsPage extends ConsumerWidget {
  const StockLogsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    initializeDateFormatting('tr_TR', null);
    final logsAsync = ref.watch(stockLogsProvider);

    return MarketScaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // --- Üst Başlık Alanı ---
          _buildSliverHeader(ref),

          // --- Stok Listesi ---
          logsAsync.when(
            data: (logs) => logs.isEmpty
                ? SliverFillRemaining(child: _buildEmptyState())
                : SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 8,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _buildLogItem(logs[index]),
                        childCount: logs.length,
                      ),
                    ),
                  ),
            loading: () => const SliverFillRemaining(
              child: Center(
                child: CircularProgressIndicator(color: MarketTheme.primary),
              ),
            ),
            error: (e, st) =>
                SliverFillRemaining(child: _buildErrorState(e.toString())),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverHeader(WidgetRef ref) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "ENVANTER TAKİBİ",
                  style: TextStyle(
                    color: MarketTheme.primary,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Stok Hareketleri",
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                  ),
                ),
              ],
            ),
            _buildHeaderActions(ref),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderActions(WidgetRef ref) {
    return Row(
      children: [
        GlassCard(
          padding: EdgeInsets.zero,
          child: IconButton(
            onPressed: () => ref.invalidate(stockLogsProvider),
            icon: const Icon(Icons.refresh_rounded, color: MarketTheme.primary),
            tooltip: "Yenile",
          ),
        ),
      ],
    );
  }

  Widget _buildLogItem(Map<String, dynamic> log) {
    final double amount = (log['amount'] as num?)?.toDouble() ?? 0.0;
    final bool isReduction = amount < 0;
    final String productName = log['productName'] ?? "Bilinmeyen Ürün";
    final Color stateColor = isReduction
        ? Colors.redAccent
        : Colors.greenAccent;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassCard(
        padding: EdgeInsets.zero,
        child: IntrinsicHeight(
          child: Row(
            children: [
              // Dinamik Durum Şeridi
              Container(
                width: 4,
                decoration: BoxDecoration(
                  color: stateColor,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(16),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      // Simge Alanı
                      _buildIconBox(isReduction, stateColor),
                      const SizedBox(width: 20),

                      // Ürün Bilgileri
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    productName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                ),
                                _buildBadge(log['type']?.toString() ?? "İŞLEM"),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(
                                  Icons.qr_code_rounded,
                                  size: 14,
                                  color: Colors.white.withOpacity(0.2),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  log['productBarcode'] ?? '---',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.3),
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Icon(
                                  Icons.access_time_filled_rounded,
                                  size: 14,
                                  color: MarketTheme.primary.withOpacity(0.5),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _formatDate(
                                    log['createdAt']?.toString() ?? "",
                                  ),
                                  style: TextStyle(
                                    color: MarketTheme.primary.withOpacity(0.7),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Miktar Alanı
                      const SizedBox(width: 16),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            "${amount > 0 ? '+' : ''}${amount.toStringAsFixed(0)}",
                            style: GoogleFonts.plusJakartaSans(
                              color: stateColor,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1,
                            ),
                          ),
                          Text(
                            "ADET",
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.1),
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIconBox(bool isReduction, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        isReduction
            ? Icons.remove_shopping_cart_rounded
            : Icons.add_business_rounded,
        color: color,
        size: 20,
      ),
    );
  }

  Widget _buildBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          color: Colors.white38,
          fontSize: 9,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
        ),
      ),
    );
  }

  String _formatDate(String isoDate) {
    if (isoDate.isEmpty) return "---";
    try {
      final date = DateTime.parse(isoDate);
      return DateFormat('dd MMM, HH:mm', 'tr_TR').format(date);
    } catch (e) {
      return isoDate;
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: 80,
            color: Colors.white.withOpacity(0.05),
          ),
          const SizedBox(height: 20),
          const Text(
            "Hareket Bulunmadı",
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            "Stok değişimleri burada görünecek.",
            style: TextStyle(color: Colors.white.withOpacity(0.2)),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String error) {
    return Center(
      child: GlassCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: Colors.orangeAccent,
              size: 40,
            ),
            const SizedBox(height: 16),
            const Text("Bir hata oluştu"),
            Text(
              error,
              style: const TextStyle(fontSize: 10, color: Colors.white24),
            ),
          ],
        ),
      ),
    );
  }
}
