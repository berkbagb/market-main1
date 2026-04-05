import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market/core/database_helper.dart';
import 'package:market/features/settings/settings_provider.dart';
import 'package:intl/intl.dart';
import 'dart:ui';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  int _secretTapCounter = 0;
  bool _isAdminUnlocked = false;

  // Controller setlerini bir Map içinde toplamak daha temiz bir mimari sağlar
  late Map<String, TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    final s = ref.read(settingsProvider);
    _controllers = {
      'name': TextEditingController(text: s.name),
      'phone': TextEditingController(text: s.phone),
      'address': TextEditingController(text: s.address),
      'footer': TextEditingController(text: s.footerNote),
    };
  }

  @override
  void dispose() {
    for (var c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  // --- ENGINE: YÖNETİCİ KİLİDİ ---
  void _processSecretTap() {
    setState(() {
      _secretTapCounter++;
      if (_secretTapCounter >= 10) {
        _secretTapCounter = 0;
        _isAdminUnlocked ? _lockAdmin() : _unlockAdmin();
      }
    });
  }

  void _lockAdmin() {
    setState(() => _isAdminUnlocked = false);
    _showToast("Yönetici Yetkileri Alındı", isError: true);
  }

  Future<void> _unlockAdmin() async {
    final passController = TextEditingController();
    await showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: "Auth",
      pageBuilder: (ctx, a1, a2) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: const Color(0xFF1E293B).withValues(alpha: 0.9),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            "Sistem Yetkilendirme",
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
              hintText: "Root Password",
              hintStyle: const TextStyle(color: Colors.white24),
              filled: true,
              fillColor: Colors.black26,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6366F1),
              ),
              onPressed: () {
                if (ref
                    .read(settingsProvider.notifier)
                    .checkAdminPassword(passController.text)) {
                  setState(() => _isAdminUnlocked = true);
                  Navigator.pop(ctx);
                  _showToast("Tam Yetki Verildi", isError: false);
                }
              },
              child: const Text("DOĞRULA"),
            ),
          ],
        ),
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      body: Stack(
        children: [
          // Background Gradient Orbs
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
                    _buildLiveZReport(),
                    const SizedBox(height: 32),
                    _buildActionGrid(),
                    const SizedBox(height: 32),
                    _buildFormSection(),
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

  // --- UI COMPONENTS ---

  Widget _buildOrb(Color color) {
    return Container(
      width: 300,
      height: 300,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.1),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 80, sigmaY: 80),
        child: const SizedBox(),
      ),
    );
  }

  Widget _buildModernHeader() {
    return SliverAppBar(
      expandedHeight: 180,
      backgroundColor: Colors.transparent,
      pinned: true,
      flexibleSpace: FlexibleSpaceBar(
        centerTitle: false,
        titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
        title: Text(
          "YÖNETİM\nPANELİ",
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w900,
            fontSize: 24,
            height: 1,
          ),
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.logout_rounded, color: Colors.white38),
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }

  Widget _buildLiveZReport() {
    return FutureBuilder<Map<String, double>>(
      future: ref.read(settingsProvider.notifier).getDailyZReport(),
      builder: (context, snapshot) {
        final data = snapshot.data ?? {'cash': 0.0, 'card': 0.0, 'debt': 0.0};
        final total = data.values.fold(0.0, (a, b) => a + b);

        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B).withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          clipBehavior: Clip.antiAlias,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "GÜNLÜK HAKEDİŞ",
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white54,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          letterSpacing: 2,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.greenAccent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          "CANLI",
                          style: TextStyle(
                            color: Colors.greenAccent,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    "${NumberFormat.currency(locale: 'tr_TR', symbol: '₺').format(total)}",
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatItem("NAKİT", data['cash']!, Colors.blueAccent),
                      _buildStatItem(
                        "KART",
                        data['card']!,
                        Colors.purpleAccent,
                      ),
                      _buildStatItem(
                        "VERESİYE",
                        data['debt']!,
                        Colors.orangeAccent,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatItem(String label, double val, Color color) {
    return Column(
      children: [
        Container(
          height: 4,
          width: 24,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white24,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          NumberFormat.compactSimpleCurrency(
            locale: 'tr_TR',
            decimalDigits: 0,
          ).format(val),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildActionGrid() {
    return Row(
      children: [
        _buildQuickAction(Icons.print_rounded, "Yazıcı\nTest", () {}),
        const SizedBox(width: 16),
        _buildQuickAction(Icons.cloud_upload_rounded, "Veri\nYedekle", () {}),
        const SizedBox(width: 16),
        _buildQuickAction(Icons.history_edu_rounded, "Eski\nRaporlar", () {}),
      ],
    );
  }

  Widget _buildQuickAction(IconData icon, String label, VoidCallback tap) {
    return Expanded(
      child: InkWell(
        onTap: tap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: Column(
            children: [
              Icon(icon, color: const Color(0xFF6366F1)),
              const SizedBox(height: 12),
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
      ),
    );
  }

  Widget _buildFormSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle("SİSTEM KONFİGÜRASYONU"),
        const SizedBox(height: 16),
        _buildGlassField(
          _controllers['name']!,
          "Mağaza İsmi",
          Icons.business_center_rounded,
        ),
        _buildGlassField(
          _controllers['phone']!,
          "Destek Hattı",
          Icons.phone_android_rounded,
        ),
        _buildGlassField(
          _controllers['address']!,
          "Operasyon Merkezi",
          Icons.location_on_rounded,
        ),
        _buildGlassField(
          _controllers['footer']!,
          "Fiş Altı Dipnotu",
          Icons.edit_note_rounded,
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 64,
          child: ElevatedButton(
            onPressed: () {
              ref
                  .read(settingsProvider.notifier)
                  .updateSettings(
                    name: _controllers['name']!.text,
                    phone: _controllers['phone']!.text,
                    address: _controllers['address']!.text,
                    footerNote: _controllers['footer']!.text,
                  );
              _showToast("Veritabanı Senkronize Edildi", isError: false);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6366F1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 20,
              shadowColor: const Color(0xFF6366F1).withValues(alpha: 0.5),
            ),
            child: const Text(
              "YAPILANDIRMAYI KAYDET",
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGlassField(
    TextEditingController ctrl,
    String label,
    IconData icon,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: ctrl,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: const Color(0xFF6366F1), size: 20),
          labelText: label,
          labelStyle: const TextStyle(color: Colors.white38),
          filled: true,
          fillColor: const Color(0xFF1E293B).withValues(alpha: 0.4),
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
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.plusJakartaSans(
        color: const Color(0xFF6366F1),
        fontWeight: FontWeight.w900,
        fontSize: 12,
        letterSpacing: 2,
      ),
    );
  }

  Widget _buildCriticalPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle("TEHLİKE BÖLGESİ"),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: Colors.redAccent.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.2)),
          ),
          child: Column(
            children: [
              _buildAdminTile(
                Icons.vpn_key_rounded,
                "Erişim Anahtarını Değiştir",
                "Sistem root şifresini günceller",
                () => _showSetPasswordDialog(),
              ),
              const Divider(
                color: Colors.redAccent,
                indent: 60,
                endIndent: 20,
                height: 1,
                thickness: 0.1,
              ),
              _buildAdminTile(
                Icons.auto_delete_rounded,
                "Sistemi Fabrika Ayarlarına Döndür",
                "Tüm satış ve stok verilerini kalıcı olarak yok eder",
                () => _confirmHardReset(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAdminTile(
    IconData icon,
    String title,
    String sub,
    VoidCallback tap,
  ) {
    return ListTile(
      onTap: tap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      leading: Icon(icon, color: Colors.redAccent),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
      subtitle: Text(
        sub,
        style: const TextStyle(color: Colors.white38, fontSize: 11),
      ),
      trailing: const Icon(
        Icons.arrow_forward_ios_rounded,
        color: Colors.white10,
        size: 14,
      ),
    );
  }

  void _showSetPasswordDialog() {
    /* Provider üzerinden setAdminPassword çağırılır */
  }
  void _confirmHardReset() async {
    await DatabaseHelper.instance.windowsTamTemizlik();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('✅ Sistem Temizlendi!')));
  }

  Widget _buildVersionFooter() {
    return GestureDetector(
      onTap: _processSecretTap,
      child: Center(
        child: Opacity(
          opacity: 0.3,
          child: Column(
            children: [
              Text(
                "SoftWise MARKET OS ENGINE",
                style: GoogleFonts.plusJakartaSans(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                "RELEASE v2.5.0-STABLE | BUILD 2026.03",
                style: TextStyle(color: Colors.white, fontSize: 8),
              ),
              if (_secretTapCounter > 0)
                Text(
                  "Step ${_secretTapCounter}/10",
                  style: const TextStyle(color: Colors.blue, fontSize: 8),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
