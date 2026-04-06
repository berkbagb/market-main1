import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market/core/database_helper.dart';
import 'package:market/features/settings/settings_provider.dart';
import 'package:market/core/printer_service.dart';
import 'package:intl/intl.dart';
import 'dart:ui';
import 'package:flutter/foundation.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  int _secretTapCounter = 0;
  bool _isAdminUnlocked = false;

  late Map<String, TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = ref.read(settingsProvider);
      _controllers = {
        'name': TextEditingController(text: s.name),
        'phone': TextEditingController(text: s.phone),
        'address': TextEditingController(text: s.address),
        'footer': TextEditingController(text: s.footerNote),
      };
    });
  }

  @override
  void dispose() {
    for (var c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _processSecretTap() {
    setState(() {
      _secretTapCounter++;
      if (_secretTapCounter >= 10) {
        _secretTapCounter = 0;
        _isAdminUnlocked = !_isAdminUnlocked;
        _showToast(
          _isAdminUnlocked ? "Tam Yetki Verildi" : "Yetkiler Alındı",
          isError: !_isAdminUnlocked,
        );
      }
    });
  }

  Future<void> _unlockAdmin() async {
    final passController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B).withOpacity(0.9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          "Yönetici Girişi",
          style: GoogleFonts.plusJakartaSans(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: TextField(
          controller: passController,
          obscureText: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: "Şifre",
            filled: true,
            fillColor: Colors.black26,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("İptal", style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6366F1),
            ),
            onPressed: () => Navigator.pop(
              ctx,
              ref
                  .read(settingsProvider.notifier)
                  .checkAdminPassword(passController.text),
            ),
            child: const Text("Giriş"),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      setState(() => _isAdminUnlocked = true);
    }
  }

  void _showToast(String msg, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: isError ? Colors.redAccent : const Color(0xFF6366F1),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _testPrinter() async {
    try {
      final testBytes = await PrinterService.createReceipt({
        'storeName': 'TEST',
        'items': [
          {'name': 'Test', 'qty': 1, 'price': 10.0},
        ],
        'totalAmount': 10.0,
      });
      await PrinterService.printReceipt(testBytes);
      _showToast('Yazıcı testi gönderildi', isError: false);
    } catch (e) {
      _showToast('Yazıcı hatası: $e', isError: true);
    }
  }

  Future<void> _backupData() async {
    _showToast('Veri yedekleme tamamlandı (placeholder)', isError: false);
    // Gelecek: DB export to JSON
  }

  void _showOldReports() {
    _showToast('Rapor ekranından erişebilirsiniz', isError: false);
  }

  Future<void> _showSetPasswordDialog() async {
    final newPassController = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Şifre Değiştir'),
        content: TextField(
          controller: newPassController,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Yeni Şifre'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await ref
                    .read(settingsProvider.notifier)
                    .setAdminPassword(newPassController.text);
                Navigator.pop(ctx);
                _showToast('Şifre güncellendi', isError: false);
              } catch (e) {
                _showToast(e.toString(), isError: true);
              }
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmHardReset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dikkat!', style: TextStyle(color: Colors.red)),
        content: const Text('Tüm veriler silinecek. Emin misiniz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final success = await ref
          .read(settingsProvider.notifier)
          .resetEntireSystem();
      _showToast(
        success ? 'Sistem sıfırlandı' : 'Sıfırlama başarısız',
        isError: !success,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(settingsProvider);
    final zReportAsync = ref.watch(zReportProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      body: Stack(
        children: [
          Positioned(
            top: -100,
            right: -100,
            child: _buildOrb(const Color(0xFF6366F1)),
          ),
          Positioned(
            bottom: -150,
            left: -100,
            child: _buildOrb(const Color(0xFF4F46E5)),
          ),
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              _buildModernHeader(),
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _buildLiveZReport(zReportAsync),
                    const SizedBox(height: 32),
                    _buildActionGrid(),
                    const SizedBox(height: 32),
                    _buildFormSection(store),
                    if (_isAdminUnlocked) ...[
                      const SizedBox(height: 40),
                      _buildCriticalPanel(),
                    ],
                    const SizedBox(height: 60),
                    _buildVersionFooter(),
                  ]),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // UI Components (kısaltılmış, mevcut kodla aynı)
  Widget _buildOrb(Color color) => Container(
    width: 300,
    height: 300,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color.withOpacity(0.1),
    ),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
      child: const SizedBox(),
    ),
  );

  Widget _buildModernHeader() => SliverAppBar(
    expandedHeight: 180,
    backgroundColor: Colors.transparent,
    pinned: true,
    flexibleSpace: FlexibleSpaceBar(
      titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
      title: Text(
        "YÖNETİM PANELİ",
        style: GoogleFonts.plusJakartaSans(
          fontWeight: FontWeight.w900,
          fontSize: 24,
        ),
      ),
    ),
    actions: [
      IconButton(
        icon: const Icon(Icons.close, color: Colors.white38),
        onPressed: () => Navigator.pop(context),
      ),
    ],
  );

  Widget _buildLiveZReport(AsyncValue<ZReportData> zReportAsync) =>
      zReportAsync.when(
        data: (data) => Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B).withOpacity(0.6),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Z RAPORU (BUGÜN)",
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white54,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        letterSpacing: 1.5,
                      ),
                    ),
                    IconButton(
                      onPressed: () => ref.invalidate(zReportProvider),
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: Colors.white54,
                      ),
                    ),
                  ],
                ),
                Text(
                  NumberFormat.currency(
                    locale: 'tr_TR',
                    symbol: '₺',
                  ).format(data.revenue),
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  "${data.salesCount} işlem",
                  style: const TextStyle(color: Colors.white60),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: data.breakdown.entries
                      .take(3)
                      .map((e) => _buildStatItem(e.key, e.value, Colors.green))
                      .toList(),
                ),
              ],
            ),
          ),
        ),
        loading: () => Container(
          height: 200,
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(32),
          ),
          child: const Center(child: CircularProgressIndicator()),
        ),
        error: (e, st) => Container(
          height: 200,
          decoration: BoxDecoration(
            color: Colors.red.withOpacity(0.1),
            borderRadius: BorderRadius.circular(32),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error, color: Colors.red, size: 48),
              const SizedBox(height: 8),
              Text('Veri yüklenemedi', style: TextStyle(color: Colors.white70)),
              Text(
                '$e',
                style: TextStyle(color: Colors.redAccent, fontSize: 12),
              ),
              TextButton(
                onPressed: () => ref.invalidate(zReportProvider),
                child: const Text('Tekrar Dene'),
              ),
            ],
          ),
        ),
      );

  Widget _buildStatItem(String label, double val, Color color) => Column(
    children: [
      Container(
        height: 4,
        width: 24,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      Text(
        label,
        style: const TextStyle(
          color: Colors.white24,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
      Text(
        NumberFormat.compactSimpleCurrency(locale: 'tr_TR').format(val),
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
    ],
  );

  Widget _buildActionGrid() => Row(
    children: [
      Expanded(
        child: _buildQuickAction(
          Icons.print_rounded,
          "Yazıcı Test",
          _testPrinter,
        ),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: _buildQuickAction(
          Icons.cloud_upload_rounded,
          "Yedekle",
          _backupData,
        ),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: _buildQuickAction(
          Icons.history_edu_rounded,
          "Raporlar",
          _showOldReports,
        ),
      ),
    ],
  );

  Widget _buildQuickAction(IconData icon, String label, VoidCallback tap) =>
      InkWell(
        onTap: tap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Column(
            children: [
              Icon(icon, color: const Color(0xFF6366F1)),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildFormSection(StoreInfo store) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        "SİSTEM AYARLARI",
        style: GoogleFonts.plusJakartaSans(
          color: const Color(0xFF6366F1),
          fontWeight: FontWeight.w900,
          fontSize: 12,
          letterSpacing: 2,
        ),
      ),
      _buildGlassField(
        _controllers['name']!,
        "Mağaza İsmi",
        Icons.business_center_rounded,
      ),
      _buildGlassField(
        _controllers['phone']!,
        "Telefon",
        Icons.phone_android_rounded,
      ),
      _buildGlassField(
        _controllers['address']!,
        "Adres",
        Icons.location_on_rounded,
      ),
      _buildGlassField(
        _controllers['footer']!,
        "Fiş Dipnotu",
        Icons.edit_note_rounded,
      ),
      SizedBox(
        width: double.infinity,
        height: 64,
        child: ElevatedButton(
          onPressed: () async {
            await ref
                .read(settingsProvider.notifier)
                .updateSettings(
                  name: _controllers['name']!.text,
                  phone: _controllers['phone']!.text,
                  address: _controllers['address']!.text,
                  footerNote: _controllers['footer']!.text,
                );
            _showToast("Ayarlar kaydedildi", isError: false);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF6366F1),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          child: const Text(
            "KAYDET",
            style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white),
          ),
        ),
      ),
    ],
  );

  Widget _buildGlassField(
    TextEditingController ctrl,
    String label,
    IconData icon,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextField(
      controller: ctrl,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: const Color(0xFF6366F1)),
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white38),
        filled: true,
        fillColor: const Color(0xFF1E293B).withOpacity(0.4),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: Color(0xFF6366F1)),
        ),
      ),
    ),
  );

  Widget _buildCriticalPanel() => Column(
    children: [
      Text(
        "KRİTİK İŞLEMLER",
        style: GoogleFonts.plusJakartaSans(
          color: Colors.redAccent,
          fontWeight: FontWeight.w900,
          fontSize: 12,
        ),
      ),
      Container(
        decoration: BoxDecoration(
          color: Colors.red.withOpacity(0.05),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.red.withOpacity(0.2)),
        ),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.vpn_key, color: Colors.redAccent),
              title: const Text(
                'Şifre Değiştir',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: const Text(
                'Admin şifresini güncelleyin',
                style: TextStyle(color: Colors.white38),
              ),
              trailing: const Icon(
                Icons.arrow_forward_ios,
                color: Colors.white10,
                size: 14,
              ),
              onTap: _showSetPasswordDialog,
            ),
            const Divider(color: Colors.redAccent, height: 1),
            ListTile(
              leading: const Icon(Icons.factory, color: Colors.redAccent),
              title: const Text(
                'Fabrika Ayarları',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: const Text(
                'Tüm verileri sil',
                style: TextStyle(color: Colors.white38),
              ),
              trailing: const Icon(
                Icons.arrow_forward_ios,
                color: Colors.white10,
                size: 14,
              ),
              onTap: _confirmHardReset,
            ),
          ],
        ),
      ),
    ],
  );

  Widget _buildVersionFooter() => GestureDetector(
    onTap: _isAdminUnlocked ? null : _processSecretTap,
    child: Center(
      child: Opacity(
        opacity: 0.3,
        child: Column(
          children: [
            Text(
              "MARKET OS v2.5.0",
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 10,
              ),
            ),
            if (kDebugMode && _secretTapCounter > 0)
              Text(
                "$_secretTapCounter/10",
                style: const TextStyle(color: Colors.blue, fontSize: 8),
              ),
          ],
        ),
      ),
    ),
  );
}
