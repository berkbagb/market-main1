import 'dart:ui'; // Bu eksik olan parça
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market/core/theme.dart';
import 'package:market/core/widgets/base_scaffold.dart';
import 'package:market/core/widgets/glass_card.dart';
import 'package:market/features/reports/reports_provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:market/core/database_helper.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

// Seçili tarih aralığını tutar (Varsayılan: Bugün)
final reportFilterProvider = StateProvider<DateTimeRange>((ref) {
  final now = DateTime.now();
  return DateTimeRange(
    start: DateTime(now.year, now.month, now.day, 0, 0),
    end: DateTime(now.year, now.month, now.day, 23, 59),
  );
});

// Filtreye göre satış listesini getirir
final filteredSalesProvider = FutureProvider((ref) async {
  final range = ref.watch(reportFilterProvider);
  return await DatabaseHelper.instance.getSalesByRange(range.start, range.end);
});

// Tüm zamanların verisini getirir
final lifetimeProvider = FutureProvider((ref) async {
  return await DatabaseHelper.instance.getLifetimeTotal();
});

class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(reportsProvider);
    final weeklyAsync = ref.watch(weeklyChartProvider);
    // Yeni eklediğimiz satış verisi provider'ı (filtrelemeyi tetikler)
    final filteredSalesAsync = ref.watch(filteredSalesProvider);

    return MarketScaffold(
      body: reportsAsync.when(
        data: (stats) => SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(ref),
              const SizedBox(height: 24),

              // --- YENİ: ZAMAN FİLTRELEME ŞERİDİ ---
              _buildTimeFilters(context, ref),
              const SizedBox(height: 16),

              // --- YENİ: LIFETIME VE DÖNEMSEL ÖZET ---
              filteredSalesAsync.when(
                data: (sales) => _buildSummarySection(ref, sales),
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text("Hata: $e"),
              ),

              const SizedBox(height: 32),

              // --- ANA İSTATİSTİK KARTLARI (Ciro, Kar, İşlem) ---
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
                  Expanded(flex: 1, child: _buildQuickActions(ref, context)),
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

  Widget _quickActionChip(WidgetRef ref, String label, int days) {
    final currentRange = ref.watch(reportFilterProvider);
    final now = DateTime.now();

    // Bu chip'in temsil ettiği tarih aralığını hesapla
    final targetDate = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: days));
    final isSelected =
        currentRange.start.day == targetDate.day &&
        currentRange.end.day == now.day;

    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: Theme(
        // FilterChip'in varsayılan kenarlığını kaldırmak için Theme kullanıyoruz
        data: ThemeData.dark().copyWith(
          chipTheme: const ChipThemeData(
            shape: StadiumBorder(side: BorderSide(color: Colors.transparent)),
          ),
        ),
        child: FilterChip(
          label: Text(label),
          selected: isSelected,
          onSelected: (selected) {
            if (selected) {
              ref.read(reportFilterProvider.notifier).state = DateTimeRange(
                start: targetDate,
                end: DateTime(now.year, now.month, now.day, 23, 59),
              );
            }
          },
          // Seçilince canlı gradyanla parlayan arka plan
          selectedColor: MarketTheme.primary,
          checkmarkColor: Colors.white,
          backgroundColor: Colors.white.withOpacity(
            0.03,
          ), // Seçili değilken çok hafif cam
          labelStyle: TextStyle(
            color: isSelected ? Colors.white : Colors.white60,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            fontSize: 12,
          ),
          elevation: 0,
          pressElevation: 4,
        ),
      ),
    );
  }

  Widget _buildTimeFilters(BuildContext context, WidgetRef ref) {
    final currentRange = ref.watch(reportFilterProvider);

    return Container(
      // ANA GRADYAN BURADA
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32), // GlassCard ile aynı radius
        gradient: LinearGradient(
          colors: [
            MarketTheme.primary.withOpacity(0.3),
            Colors.black.withOpacity(0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: GlassCard(
        // Padding'i sıfırlıyoruz çünkü Row içinde kendimiz yöneteceğiz
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        // GlassCard'ın içindeki sabit rengin gradyanı tamamen kapatmaması için
        // istersen blur değerini biraz artırabilirsin
        blur: 20,
        child: Row(
          children: [
            _quickActionChip(ref, "Bugün", 0),
            _quickActionChip(ref, "7 Gün", 7),
            _quickActionChip(ref, "30 Gün", 30),
            const Spacer(),
            GestureDetector(
              onTap: () => _pickDateRange(context, ref),
              child: Row(
                children: [
                  const Icon(
                    Icons.date_range_rounded,
                    size: 18,
                    color: MarketTheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "${currentRange.start.day}/${currentRange.start.month} - ${currentRange.end.day}/${currentRange.end.month}",
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Icon(
                    Icons.arrow_drop_down_rounded,
                    color: Colors.white30,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummarySection(WidgetRef ref, List sales) {
    final lifetimeAsync = ref.watch(lifetimeProvider);
    double periodTotal = sales.fold(
      0,
      (sum, item) => sum + (item['totalAmount'] ?? 0),
    );

    return Row(
      children: [
        // LIFETIME KARTI (Tüm Zamanlar)
        Expanded(
          child: GlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "LIFETIME CİRO",
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white38,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 8),
                lifetimeAsync.when(
                  data: (total) => Text(
                    "${total.toStringAsFixed(2)} ₺",
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  loading: () => const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  error: (_, __) => const Text("0.00 ₺"),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        // SEÇİLİ DÖNEM KARTI
        Expanded(
          child: GlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "DÖNEMSEL TOPLAM",
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white38,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "${periodTotal.toStringAsFixed(2)} ₺",
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: MarketTheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showZReport(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(reportsProvider);

    reportsAsync.whenData((stats) {
      // Kâr oranını hesapla
      double profitMargin = stats.totalRevenue > 0
          ? (stats.totalProfit / stats.totalRevenue) * 100
          : 0;

      showDialog(
        context: context,
        builder: (context) => BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Center(
            child: GlassCard(
              width: MediaQuery.of(context).size.width * 0.85,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _reportHeader("GÜNLÜK Z RAPORU"),
                  const SizedBox(height: 20),

                  // GENEL ÖZET GRUBU
                  _reportSectionTitle("FİNANSAL ÖZET"),
                  _reportRow(
                    "Toplam Ciro",
                    "${stats.totalRevenue.toStringAsFixed(2)} ₺",
                    isBold: true,
                  ),
                  _reportRow(
                    "Net Kâr",
                    "${stats.totalProfit.toStringAsFixed(2)} ₺",
                    color: Colors.greenAccent,
                  ),
                  _reportRow(
                    "Kâr Oranı",
                    "%${profitMargin.toStringAsFixed(1)}",
                  ),

                  const Divider(color: Colors.white10, height: 30),

                  // ÖDEME DETAYLARI GRUBU
                  _reportSectionTitle("ÖDEME DAĞILIMIasd"),
                  ...(stats.paymentBreakdown.entries.toList()
                        ..sort((a, b) => a.key.compareTo(b.key)))
                      .map(
                        (e) => _reportRow(
                          e.key,
                          "${e.value.toStringAsFixed(2)} ₺",
                        ),
                      ),

                  const Divider(color: Colors.white10, height: 30),

                  // OPERASYONEL BİLGİ
                  _reportRow("Toplam İşlem", "${stats.totalSales} Fiş"),
                  _reportRow(
                    "Rapor Saati",
                    DateFormat('HH:mm').format(DateTime.now()),
                  ),

                  const SizedBox(height: 30),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text(
                            "Kapat",
                            style: TextStyle(color: Colors.white38),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: MarketTheme.primary,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () => _generatePDF(stats),
                          icon: const Icon(Icons.picture_as_pdf),
                          label: const Text("PDF OLARAK KAYDET"),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  // Yardımcı Widgetlar (Aynı sayfa içine ekleyebilirsin)
  Widget _reportHeader(String title) {
    return Column(
      children: [
        const Icon(
          Icons.analytics_outlined,
          color: MarketTheme.primary,
          size: 40,
        ),
        const SizedBox(height: 8),
        Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }

  Widget _reportSectionTitle(String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8.0),
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 10,
            color: MarketTheme.primary,
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
          ),
        ),
      ),
    );
  }

  Widget _reportRow(
    String label,
    String value, {
    bool isBold = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white60, fontSize: 13),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: color ?? Colors.white,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _generatePDF(ReportStats stats) async {
    final pdf = pw.Document();
    final now = DateTime.now();

    // Termal yazıcı formatı (80mm)
    const rollFormat = PdfPageFormat(
      80 * PdfPageFormat.mm,
      double.infinity,
      marginAll: 5 * PdfPageFormat.mm,
    );

    pdf.addPage(
      pw.Page(
        pageFormat: rollFormat,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // --- HEADER BOX ---
              pw.Container(
                padding: const pw.EdgeInsets.all(5),
                decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
                child: pw.Column(
                  children: [
                    pw.Center(
                      child: pw.Text(
                        "Z RAPORU #001",
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          "Sube: Ana Magaza",
                          style: const pw.TextStyle(fontSize: 8),
                        ),
                        pw.Text(
                          DateFormat('HH:mm').format(now),
                          style: const pw.TextStyle(fontSize: 8),
                        ),
                      ],
                    ),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          "Tarih: ${DateFormat('dd.MM.yyyy').format(now)}",
                          style: const pw.TextStyle(fontSize: 8),
                        ),
                        pw.Text(
                          "Gun: ${DateFormat('EEEE', 'tr_TR').format(now)}",
                          style: const pw.TextStyle(fontSize: 8),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 10),

              // --- 1. GUNLUK SATIS OZETI ---
              _sectionTitle("1) GUNLUK SATIS OZETI"),
              _posRow("Toplam Satis Adedi:", "${stats.totalSales} pc"),
              _posRow(
                "Toplam Ciro:",
                "${stats.totalRevenue.toStringAsFixed(2)} TL",
              ),
              _posRow(
                "Veresiye Tutari:",
                "${(stats.paymentBreakdown['Veresiye'] ?? 0).toStringAsFixed(2)} TL",
              ),
              _posRow(
                "Net Nakit+Kart:",
                "${(stats.totalRevenue - (stats.paymentBreakdown['Veresiye'] ?? 0)).toStringAsFixed(2)} TL",
                isBold: true,
              ),

              pw.SizedBox(height: 10),

              // --- 2. ODEME YONTEMLERI ---
              _sectionTitle("2) ODEME YONTEMLERI"),
              ...stats.paymentBreakdown.entries.map((e) {
                double percentage = stats.totalRevenue > 0
                    ? (e.value / stats.totalRevenue) * 100
                    : 0;
                return _posRow(
                  "${e.key}:",
                  "${e.value.toStringAsFixed(2)} TL  (%${percentage.toStringAsFixed(0)})",
                );
              }).toList(),
              pw.Text(
                "--------------------------------",
                style: const pw.TextStyle(fontSize: 8),
              ),
              _posRow(
                "TOPLAM:",
                "${stats.totalRevenue.toStringAsFixed(2)} TL",
                isBold: true,
              ),

              pw.SizedBox(height: 10),

              // --- 3. SATILAN URUNLER DETAYI ---
              _sectionTitle("3) SATILAN URUNLER DETAYI"),
              pw.Container(
                decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.5)),
                child: pw.Column(
                  children: [
                    pw.Container(
                      color: PdfColors.grey200,
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 1,
                      ),
                      child: pw.Row(
                        children: [
                          pw.Expanded(
                            flex: 3,
                            child: pw.Text(
                              "Urun Adi",
                              style: pw.TextStyle(
                                fontSize: 7,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                          pw.Expanded(
                            flex: 1,
                            child: pw.Text(
                              "Adet",
                              style: pw.TextStyle(
                                fontSize: 7,
                                fontWeight: pw.FontWeight.bold,
                              ),
                              textAlign: pw.TextAlign.center,
                            ),
                          ),
                          pw.Expanded(
                            flex: 2,
                            child: pw.Text(
                              "Tutar",
                              style: pw.TextStyle(
                                fontSize: 7,
                                fontWeight: pw.FontWeight.bold,
                              ),
                              textAlign: pw.TextAlign.right,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Not: stats içinde topSellingProducts gibi bir liste olduğunu varsayıyoruz
                    // Eğer yoksa buraya manuel veri veya dummy liste basabilirsin
                    ...(stats.topProducts ?? [])
                        .map(
                          (product) => pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 2,
                              vertical: 1,
                            ),
                            child: pw.Row(
                              children: [
                                pw.Expanded(
                                  flex: 3,
                                  child: pw.Text(
                                    product.name,
                                    style: const pw.TextStyle(fontSize: 7),
                                  ),
                                ),
                                pw.Expanded(
                                  flex: 1,
                                  child: pw.Text(
                                    product.quantity.toString(),
                                    style: const pw.TextStyle(fontSize: 7),
                                    textAlign: pw.TextAlign.center,
                                  ),
                                ),
                                pw.Expanded(
                                  flex: 2,
                                  child: pw.Text(
                                    "${product.total.toStringAsFixed(2)} TL",
                                    style: const pw.TextStyle(fontSize: 7),
                                    textAlign: pw.TextAlign.right,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ],
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                "TOPLAM: ${stats.totalSales} adet - ${stats.totalRevenue.toStringAsFixed(2)} TL",
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),

              pw.SizedBox(height: 10),

              // --- 4. KASA DURUMU ---
              _sectionTitle("4) KASA DURUMU"),
              _posRow("- Kasa Baslangic:", "1.000,00 TL"),
              _posRow(
                "- Gun Sonu Kasa:",
                "${(1000 + (stats.paymentBreakdown['Nakit'] ?? 0)).toStringAsFixed(2)} TL",
              ),
              _posRow("- Fark:", "0,00 TL v", isBold: true),

              pw.SizedBox(height: 20),
              pw.Center(
                child: pw.Text(
                  "MALI BELGE DEGILDIR",
                  style: pw.TextStyle(
                    fontSize: 7,
                    fontStyle: pw.FontStyle.italic,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }

  // Yardımcı Metotlar
  pw.Widget _sectionTitle(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Text(
        title,
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: pw.FontWeight.bold,
          decoration: pw.TextDecoration.underline,
        ),
      ),
    );
  }

  pw.Widget _posRow(String label, String value, {bool isBold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  // PDF Tablo Satırı Yardımcısı
  pw.TableRow _pdfTableRow(String label, String value) {
    return pw.TableRow(
      children: [
        pw.Padding(padding: const pw.EdgeInsets.all(8), child: pw.Text(label)),
        pw.Padding(
          padding: const pw.EdgeInsets.all(8),
          child: pw.Text(
            value,
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
        ),
      ],
    );
  }

  // DİKKAT: Eski sade _reportRow fonksiyonunu sildik,
  // yerine senin yukarıda yazdığın gelişmiş olanı (color/isBold olanı) kullanıyoruz.

  Future<void> _pickDateRange(BuildContext context, WidgetRef ref) async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            // 1. Tüm panelin arka planını tamamen şeffaf yapıyoruz
            canvasColor: Colors.transparent,
            scaffoldBackgroundColor: Colors.transparent,
            dialogBackgroundColor: Colors.transparent,

            colorScheme: ColorScheme.dark(
              primary: MarketTheme.primary, // Seçili günlerin yuvarlak rengi
              onPrimary: Colors.white,
              surface: Colors
                  .transparent, // İşte burası! Panelin ana rengini öldürdük
              onSurface: Colors.white, // Yazı renkleri
            ),

            // 2. Takvim özel teması (Header ve içerik için)
            datePickerTheme: DatePickerThemeData(
              backgroundColor:
                  Colors.transparent, // Takvim kutusunun içini boşalt
              headerBackgroundColor:
                  Colors.transparent, // Üst kısmın rengini sil
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(32),
              ),
            ),
          ),
          // 3. Kendi oluşturduğumuz Glass Yapısı
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Center(
              child: Container(
                constraints: const BoxConstraints(
                  maxWidth: 400,
                  maxHeight: 600,
                ),
                margin: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: Colors.white.withOpacity(0.12)),
                  // ARKA PLAN GRADYANI (Uygulamanın ana temasıyla aynı)
                  gradient: LinearGradient(
                    colors: [
                      MarketTheme.primary.withOpacity(0.25),
                      const Color(0xFF1E293B).withOpacity(0.9),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: child, // Artık bu 'child' şeffaf bir zemine oturuyor
              ),
            ),
          ),
        );
      },
    );

    if (picked != null) {
      ref.read(reportFilterProvider.notifier).state = picked;
    }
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
    if (data.isEmpty) {
      return const GlassCard(
        height: 250,
        child: Center(child: Text("Görüntülenecek veri bulunamadı.")),
      );
    }

    final now = DateTime.now();
    final dayLabels = List.generate(7, (i) {
      return DateFormat(
        'E',
        'tr_TR',
      ).format(now.subtract(Duration(days: 6 - i)));
    });

    return GlassCard(
      height: 250,
      padding: const EdgeInsets.fromLTRB(16, 24, 24, 10),
      child: LineChart(
        LineChartData(
          // --- TOOLTIP (BİLGİ KUTUCUĞU) AYARLARI ---
          lineTouchData: LineTouchData(
            handleBuiltInTouches: true,
            touchTooltipData: LineTouchTooltipData(
              // Arka plan rengini senin koyu cam rengine çektik
              getTooltipColor: (touchedSpot) =>
                  const Color(0xFF1E293B).withOpacity(0.9),
              // Eski satırı sil, bunu ekle:
              tooltipBorderRadius: BorderRadius.circular(12),
              tooltipPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              // KRİTİK: Tepeden taşmayı engeller, kutuyu içeri iter
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              tooltipMargin: 12,
              getTooltipItems: (List<LineBarSpot> touchedBarSpots) {
                return touchedBarSpots.map((barSpot) {
                  return LineTooltipItem(
                    "${barSpot.y.toStringAsFixed(2)} ₺",
                    GoogleFonts.plusJakartaSans(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  );
                }).toList();
              },
            ),
          ),

          // --- GRID (IZGARA) AYARLARI ---
          gridData: FlGridData(
            show: true,
            drawVerticalLine: true,
            horizontalInterval: 1,
            verticalInterval: 1,
            // 'const' sildik, dinamik şeffaflık verdik
            getDrawingHorizontalLine: (_) =>
                FlLine(color: Colors.white.withOpacity(0.05), strokeWidth: 0.5),
            getDrawingVerticalLine: (_) =>
                FlLine(color: Colors.white.withOpacity(0.05), strokeWidth: 0.5),
          ),

          // --- EKSEN BAŞLIKLARI ---
          titlesData: FlTitlesData(
            show: true,
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            // Sol Eksen (Tutar)
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: (data.reduce((a, b) => a > b ? a : b) / 4).clamp(
                  1.0,
                  double.infinity,
                ),
                reservedSize: 40,
                getTitlesWidget: (value, _) => Text(
                  "${value.toInt()}",
                  style: const TextStyle(fontSize: 10, color: Colors.white30),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            // Alt Eksen (Gün İsimleri)
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: 1,
                getTitlesWidget: (value, _) {
                  int idx = value.toInt();
                  if (idx < 0 || idx >= dayLabels.length)
                    return const SizedBox();
                  return Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(
                      dayLabels[idx],
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white60,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          borderData: FlBorderData(show: false),

          // --- VERİ ÇİZGİSİ (LINE BAR) ---
          lineBarsData: [
            LineChartBarData(
              spots: data
                  .asMap()
                  .entries
                  .map((e) => FlSpot(e.key.toDouble(), e.value))
                  .toList(),
              isCurved: true,
              preventCurveOverShooting: true,
              color: MarketTheme.primary,
              barWidth: 4,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: false),
              // Çizginin Altını Gradyanla Doldur
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: [
                    MarketTheme.primary.withOpacity(0.2),
                    MarketTheme.primary.withOpacity(0.01),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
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
    if (stats.paymentBreakdown.isEmpty) {
      return GlassCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "Ödeme Dağılımı",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            const Icon(
              Icons.analytics_outlined,
              color: Colors.white38,
              size: 48,
            ),
            const SizedBox(height: 16),
            const Text(
              "Bu dönemde ödeme yok",
              style: TextStyle(color: Colors.white38),
            ),
            const Text(
              "Satış yapın veriler görünsün",
              style: TextStyle(color: Colors.white24, fontSize: 12),
            ),
          ],
        ),
      );
    }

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

  Widget _buildQuickActions(WidgetRef ref, BuildContext context) {
    // context ekledik
    return Column(
      children: [
        _actionBtn(
          "Z Raporu",
          Icons.print_rounded,
          () => _showZReport(context, ref), // ARTIK BAĞLANDI!
        ),
        const SizedBox(height: 12),
        _actionBtn(
          "Yenile",
          Icons.refresh_rounded,
          () => ref.refresh(reportsProvider), // Yenileme mantığı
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
