import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:io';

// Kendi dosyaların (Yolları projenin yapısına göre kontrol et)
import 'package:market/core/database_helper.dart';
import 'package:market/core/platform_helper.dart';

import 'package:market/core/services/barcode_relay_service.dart';
import 'package:market/core/theme.dart';
import 'package:market/core/utils/icon_helper.dart';
import 'package:market/core/widgets/base_scaffold.dart';
import 'package:market/core/widgets/glass_card.dart';
import 'package:market/features/customers/customer_provider.dart';
import 'package:market/features/inventory/product_provider.dart';
import 'package:market/features/pos/market_provider.dart' hide categoryProvider;
import 'package:market/features/settings/settings_provider.dart';

// Az önce oluşturduğumuz servis ve görünüm
import '../../core/services/connection_service.dart';

// import 'package:network_info_plus/network_info_plus.dart';
import 'barcode_scanner_view.dart';

class PosScreen extends ConsumerStatefulWidget {
  const PosScreen({super.key});

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  final TextEditingController _barcodeController = TextEditingController();
  final FocusNode _barcodeFocusNode = FocusNode();
  final ScrollController _cartScrollController = ScrollController();

  @override
  void dispose() {
    _barcodeController.dispose();
    _barcodeFocusNode.dispose();
    _cartScrollController.dispose();
    super.dispose();
  }

  void _handleBarcodeSubmit(String value, {dynamic product}) async {
    if (value.isEmpty) return;

    // Eğer ürün nesnesi varsa direkt onu, yoksa barkodla ara
    final success = await ref.read(cartProvider.notifier).addToCart(value);

    if (!success) {
      _showSnack("Ürün bulunamadı veya stok yetersiz!", isError: true);
    } else {
      _scrollToBottom();
    }
    _barcodeController.clear();
    _barcodeFocusNode.requestFocus();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_cartScrollController.hasClients) {
        _cartScrollController.animateTo(
          _cartScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showServerDialog(BuildContext context) {
    final ip = ConnectionService.getServerAddress(); // Sync call for simplicity
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.black87,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Row(
          children: [
            Icon(Icons.wifi, color: Colors.green, size: 28),
            SizedBox(width: 12),
            Text(
              "Scanner Hazır!",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: FutureBuilder<String>(
          future: _getLocalIp(),
          builder: (context, snapshot) {
            if (!snapshot.hasData)
              return const CircularProgressIndicator(color: Colors.green);
            final ip = snapshot.data!;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "Telefon kodunu okut:",
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.green.withValues(alpha: 0.5),
                      width: 2,
                    ),
                  ),
                  child: SelectableText(
                    '$ip:8080',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  "Telefonda bu kodu Setup ekranına gir",
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.54)),
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("KAPAT", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  static Future<String> _getLocalIp() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      String? ip;
      for (var interface in interfaces) {
        for (var addr in interface.addresses) {
          if (!addr.isLoopback && addr.address.startsWith('192.168.')) {
            ip = addr.address;
            break;
          }
        }
        if (ip != null) break;
      }
      return ip ?? '127.0.0.1';
    } catch (e) {
      return '127.0.0.1';
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        backgroundColor: isError ? MarketTheme.error : MarketTheme.primary,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cartItems = ref.watch(cartProvider);
    final cartNotifier = ref.watch(cartProvider.notifier);
    final store = ref.watch(settingsProvider);

    // Scanner relay
    ref.listen(barcodeRelayProvider, (previous, next) {
      next.whenData((barcode) {
        if (barcode != null && barcode.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _handleBarcodeSubmit(barcode);
          });
        }
      });
    });

    // YENİ: Süzülmüş ürünleri izleyelim
    final productsAsync = ref.watch(productsProvider);

    return MarketScaffold(
      floatingActionButton: Builder(
        builder: (context) {
          final relayState = ref.watch(barcodeRelayProvider);
          final notifier = ref.read(barcodeRelayProvider.notifier);

          bool isActive = relayState.hasValue && relayState.value != null;
          bool isError = relayState.hasError;

          return FloatingActionButton.extended(
            onPressed: isError
                ? null
                : () async {
                    if (isActive) {
                      await notifier.stopServer();
                      if (!mounted) return;
                      _showSnack("🔌 Scanner kapandı");
                    } else {
                      await notifier.startServer();
                      if (!mounted) return;
                      _showSnack("📶 Scanner aktif ✓");
                      _showServerDialog(context);
                    }
                  },
            backgroundColor: isActive
                ? Colors.green.shade600
                : Colors.blue.shade600,
            foregroundColor: Colors.white,
            icon: Icon(isActive ? Icons.wifi : Icons.wifi_find),
            label: Text(
              isActive ? "AKTİF" : "SCANNER",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            tooltip: isError ? relayState.error.toString() : null,
          );
        },
      ),
      body: Row(
        children: [
          // SOL TARAF: Sepet ve Hızlı Ürün Seçimi
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(store.name),
                  const SizedBox(height: 24),
                  _buildBarcodeField(), // Senin mevcut barkod alanın

                  const SizedBox(height: 16),

                  // 1. YENİ: Kategori Şeridi
                  _buildCategoryFilter(ref),

                  const SizedBox(height: 16),

                  // 2. YENİ: Hızlı Ürün Seçim Izgarası (Grid)
                  SizedBox(
                    height: 200, // Yüksekliği ihtiyacına göre ayarla
                    child: productsAsync.when(
                      data: (products) => _buildQuickProductGrid(products),
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) => Text("Hata: $e"),
                    ),
                  ),

                  const Divider(height: 40, color: Colors.white10),

                  // SEPET LİSTESİ (Senin mevcut listen)
                  Expanded(
                    child: cartItems.isEmpty
                        ? _buildEmptyState()
                        : _buildCartList(cartItems, cartNotifier),
                  ),
                ],
              ),
            ),
          ),
          // SAĞ TARAF: Ödeme Paneli (Olduğu gibi kalıyor)
          SizedBox(width: 420, child: _buildSidePanel(cartItems, cartNotifier)),
        ],
      ),
    );
  }

  Widget _buildCategoryFilter(WidgetRef ref) {
    final categoriesAsync = ref.watch(categoryProvider);
    final selectedCatId = ref.watch(selectedCategoryProvider);

    return categoriesAsync.when(
      data: (categories) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            // 1. "Tümü" Butonu (ID'si 0 veya -1 olsun, menü açılmasını engelleyeceğiz)
            _categoryChip(
              id: -1,
              label: "Tümü",
              iconName: null,
              isSelected: selectedCatId == null,
              onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                ref.read(productsProvider.notifier).filterByCategory(null);
              }),
            ),

            // 2. Veritabanından gelen kategoriler
            ...categories.map(
              (cat) => _categoryChip(
                id: cat['id'], // VERİTABANINDAN GELEN ID BURADA PASLANIYOR
                label: cat['name'],
                iconName: cat['icon'],
                isSelected: selectedCatId == cat['id'],
                onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                  ref
                      .read(productsProvider.notifier)
                      .filterByCategory(cat['id']);
                }),
              ),
            ),

            // 3. Yeni Kategori Ekleme Butonu
            _addCategoryChip(onTap: () => _openAddCategoryDialog(context, ref)),
          ],
        ),
      ),
      loading: () => const LinearProgressIndicator(),
      error: (_, __) => const SizedBox(),
    );
  }

  // Barkod okunduğunda tetiklenen fonksiyonun içine ekle:
  void onBarcodeRead(String code) async {
    // Eğer okunan kod içinde ":" varsa (192.168.1.37:8080 gibi), bu bir kurulum kodudur.
    if (code.contains(':') && code.split('.').length > 2) {
      await ConnectionService.setServerAddress(code);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Bilgisayara bağlandı: $code")));
      return; // Kurulum bitti, aşağıya (satış işlemine) geçme.
    }

    // Normal barkod okuma işlemi (Masaüstüne gönder)
    _sendBarcodeToDesktop(code);
  }

  void onBarcodeScanned(String code) async {
    // 1. Durum: Eğer okunan kod bir IP adresi formatındaysa (Kurulum yap)
    if (code.contains(':') && code.contains('.')) {
      await ConnectionService.setServerAddress(code);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Bağlantı Başarılı: $code"),
          backgroundColor: Colors.green,
        ),
      );
      return; // Kurulum bitti, sunucuya barkod olarak gönderme
    }

    // 2. Durum: Normal Barkod (Sunucuya Gönder)
    final address = await ConnectionService.getServerAddress();
    if (address != null) {
      try {
        await http.post(
          Uri.parse('http://$address/scan'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'barcode': code}),
        );
      } catch (e) {
        debugPrint("Gönderim hatası: $e");
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Önce bilgisayardaki QR'ı okutun!")),
      );
    }
  }

  void _sendBarcodeToDesktop(String barcode) async {
    final address = await ConnectionService.getServerAddress();
    if (address == null) {
      debugPrint("Hata: Önce bilgisayardaki QR kodu okutun!");
      return;
    }

    try {
      final response = await http.post(
        Uri.parse('http://$address/scan'),
        headers: {'Content-Type': 'application/json'},
        body: '{"barcode": "$barcode"}',
      );
      debugPrint("Sunucu yanıtı: ${response.statusCode}");
    } catch (e) {
      debugPrint("Gönderim hatası: $e");
    }
  }

  void _openAddCategoryDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          "Yeni Kategori Ekle",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: "Kategori Adı (Örn: Kasap)",
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
            enabledBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.white24),
            ),
            focusedBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: MarketTheme.primary),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("İptal", style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                // VERİTABANI KAYDI:
                // 'categories' tablosuna ismi ve varsayılan bir ikonu ekliyoruz
                await DatabaseHelper.instance.insert('categories', {
                  'name': name,
                  'icon': 'grid_view_rounded', // Varsayılan ikon
                });

                // Provider'ı geçersiz kıl ki arayüz kendini yenilesin
                ref.invalidate(categoryProvider);

                if (context.mounted) {
                  Navigator.pop(context);
                  _showSnack("$name kategorisi eklendi.");
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: MarketTheme.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text("Ekle"),
          ),
        ],
      ),
    );
  }

  Widget _addCategoryChip({required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 12), // Sona biraz boşluk
      child: ActionChip(
        avatar: const Icon(
          Icons.add_circle_outline_rounded,
          size: 20,
          color: MarketTheme.primary,
        ),
        label: const Text("Yeni"),
        onPressed: onTap,
        backgroundColor: MarketTheme.primary.withValues(alpha: 0.1),
        labelStyle: const TextStyle(
          color: MarketTheme.primary,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: MarketTheme.primary.withValues(alpha: 0.3)),
        ),
      ),
    );
  }

  Widget _categoryChip({
    required int id, // ID ekledik ki silebilelim
    required String label,
    String? iconName,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onLongPress: () => _showCategoryOptions(
          context,
          ref,
          id,
          label,
        ), // Uzun basınca menü aç
        child: ActionChip(
          avatar: iconName != null
              ? Icon(
                  IconHelper.getIcon(iconName),
                  size: 20,
                  color: isSelected ? Colors.white : MarketTheme.primary,
                )
              : null,
          label: Text(label),
          onPressed: onTap,
          backgroundColor: isSelected
              ? MarketTheme.primary
              : Colors.white.withValues(alpha: 0.05),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          labelStyle: TextStyle(
            color: isSelected ? Colors.white : Colors.white.withOpacity(0.8),
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            letterSpacing: 0.3,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: isSelected
                ? BorderSide(color: Colors.white.withOpacity(0.2))
                : BorderSide(color: Colors.white.withOpacity(0.1)),
          ),
        ),
      ),
    );
  }

  void _showCategoryOptions(
    BuildContext context,
    WidgetRef ref,
    int catId,
    String currentName,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              "$currentName Kategorisi",
              style: const TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.edit_outlined, color: Colors.blueAccent),
            title: const Text("Düzenle", style: TextStyle(color: Colors.white)),
            onTap: () {
              Navigator.pop(context);
              _openEditCategoryDialog(context, ref, catId, currentName);
            },
          ),
          ListTile(
            leading: const Icon(
              Icons.delete_outline_rounded,
              color: Colors.redAccent,
            ),
            title: const Text(
              "Kategoriyi Sil",
              style: TextStyle(color: Colors.white),
            ),
            subtitle: const Text(
              "Bu kategoriye ait ürünler silinmez.",
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
            onTap: () async {
              // Silme işlemi
              await DatabaseHelper.instance.update(
                'products',
                {'categoryId': null},
                where: 'categoryId = ?',
                whereArgs: [catId],
              );
              await DatabaseHelper.instance.delete(
                'categories',
                where: 'id = ?',
                whereArgs: [catId],
              );
              ref.invalidate(productsProvider);
              ref.invalidate(categoryProvider);
              if (context.mounted) Navigator.pop(context);
              _showSnack("Kategori silindi", isError: true);
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  void _openEditCategoryDialog(
    BuildContext context,
    WidgetRef ref,
    int catId,
    String currentName,
  ) {
    final controller = TextEditingController(text: currentName);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text(
          "Kategoriyi Düzenle",
          style: TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.white24),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("İptal"),
          ),
          ElevatedButton(
            onPressed: () async {
              if (controller.text.isNotEmpty) {
                await DatabaseHelper.instance.update(
                  'categories',
                  {'name': controller.text.trim()},
                  where: 'id = ?',
                  whereArgs: [catId],
                );
                ref.invalidate(categoryProvider);
                if (context.mounted) Navigator.pop(context);
              }
            },
            child: const Text("Güncelle"),
          ),
        ],
      ),
    );
  }

  Widget _buildProductIcon(String? iconName) {
    // Parametre ekledik
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: MarketTheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        IconHelper.getIcon(iconName), // Ürünün kategorisine göre ikon basar
        color: MarketTheme.primary,
        size: 20,
      ),
    );
  }

  Widget _buildQuickProductGrid(List products) {
    if (products.isEmpty) return const Center(child: Text("Ürün bulunamadı"));

    return GridView.builder(
      scrollDirection:
          Axis.horizontal, // Yatayda kaysın ki sepeti aşağı itmesin
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2, // 2 satır yapalım
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.6,
      ),
      itemCount: products.length,
      itemBuilder: (context, index) {
        final p = products[index]; // O anki ürünü yakala
        return InkWell(
          onTap: () {
            debugPrint(
              "Tıklanan Ürün: ${p.name} - Barkod: ${p.barcode}",
            ); // Debug için ekle
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _handleBarcodeSubmit(p.barcode);
            });
          },
          child: GlassCard(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.add_shopping_cart,
                  size: 20,
                  color: MarketTheme.primary,
                ),
                const SizedBox(height: 4),
                Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  "${p.sellPrice} ₺",
                  style: const TextStyle(
                    fontSize: 10,
                    color: MarketTheme.accent,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(String storeName) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              storeName.toUpperCase(),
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
                  "TERMINAL #01 • ÇALIŞMAYA HAZIR",
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.3),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ],
        ),
        IconButton(
          onPressed: () => ref.read(cartProvider.notifier).clear(),
          icon: const Icon(
            Icons.delete_sweep_outlined,
            color: Colors.redAccent,
            size: 28,
          ),
          tooltip: "Sepeti Temizle",
        ),
      ],
    );
  }

  Widget _buildBarcodeField() {
    return Column(
      children: [
        GlassCard(
          padding: EdgeInsets.zero,
          child: TextField(
            controller: _barcodeController,
            focusNode: _barcodeFocusNode,
            autofocus: true,
            onSubmitted: _handleBarcodeSubmit,
            decoration: InputDecoration(
              hintText: "Barkod okutun veya ürün arayın...",
              prefixIcon: const Icon(Icons.qr_code_scanner_rounded, size: 24),
              suffixIcon: IconButton(
                icon: const Icon(Icons.camera_alt, color: MarketTheme.primary),
                onPressed: () {
                  if (!PlatformHelper.isMobile) {
                    _showSnack(
                      "Kamera sadece mobil cihazlarda!",
                      isError: true,
                    );
                    return;
                  }
                  Navigator.of(context)
                      .push(
                        PageRouteBuilder(
                          pageBuilder:
                              (context, animation, secondaryAnimation) =>
                                  BarcodeScannerView(
                                    onBarcodeDetected: (code) =>
                                        _handleBarcodeSubmit(code),
                                  ),
                          transitionsBuilder:
                              (context, animation, secondaryAnimation, child) =>
                                  FadeTransition(
                                    opacity: animation,
                                    child: child,
                                  ),
                        ),
                      )
                      .then((_) => _barcodeFocusNode.requestFocus());
                },
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCartList(
    List<Map<String, dynamic>> items,
    CartNotifier notifier,
  ) {
    return ListView.builder(
      controller: _cartScrollController,
      itemCount: items.length,
      padding: const EdgeInsets.only(bottom: 20),
      itemBuilder: (context, index) {
        final item = items[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                _buildProductIcon(item['categoryIcon']),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['name'],
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        "${item['price']} ₺ / birim",
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.4),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildQtyController(item, notifier),
                const SizedBox(width: 24),
                Text(
                  "${(item['price'] * item['qty']).toStringAsFixed(2)} ₺ / ${item['unit'] ?? 'Adet'}",
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    color: MarketTheme.accent,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Colors.white24,
                    size: 20,
                  ),
                  onPressed: () => notifier.removeFromCart(item['barcode']),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildQtyController(Map item, CartNotifier notifier) {
    final unit = item['unit'] ?? 'Adet';
    final qty = (item['qty'] as double);
    final needsFraction = ['Kg', 'Gr', 'Lt', 'Ml'].contains(unit);

    if (needsFraction) {
      final qtyController = TextEditingController(text: qty.toStringAsFixed(2));
      return Container(
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.remove, size: 16, color: Colors.red),
              onPressed: () {
                final step = (unit == 'Gr' || unit == 'Ml') ? 0.001 : 0.01;
                final newQty = (qty - step).clamp(0.001, 999.0);
                qtyController.text = newQty.toStringAsFixed(
                  (unit == 'Gr' || unit == 'Ml') ? 3 : 2,
                );
                notifier.updateQuantity(item['barcode'], newQty);
              },
            ),
            SizedBox(
              width: 60,
              child: TextField(
                controller: qtyController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (value) {
                  final newQty = double.tryParse(value) ?? qty;
                  notifier.updateQuantity(item['barcode'], newQty);
                },
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add, size: 16, color: MarketTheme.primary),
              onPressed: () async {
                final step = (unit == 'Gr' || unit == 'Ml') ? 0.001 : 0.01;
                final newQty = qty + step;
                if (await notifier.checkStock(item['barcode'], newQty)) {
                  qtyController.text = newQty.toStringAsFixed(
                    (unit == 'Gr' || unit == 'Ml') ? 3 : 2,
                  );
                  notifier.updateQuantity(item['barcode'], newQty);
                } else {
                  _showSnack("Stok yetersiz!", isError: true);
                }
              },
            ),
            const SizedBox(width: 4),
            Text(unit, style: TextStyle(fontSize: 12, color: Colors.white70)),
          ],
        ),
      );
    } else {
      // Eski butonlar adet için
      return Container(
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            _qtyBtn(
              Icons.remove,
              () => notifier.updateQuantity(
                item['barcode'],
                (qty - 1).clamp(1.0, 99.0),
              ),
            ),
            Text(
              "${qty.toInt()}",
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            _qtyBtn(Icons.add, () async {
              if (await notifier.checkStock(item['barcode'], qty + 1)) {
                notifier.updateQuantity(item['barcode'], qty + 1);
              } else {
                _showSnack("Stok yetersiz!", isError: true);
              }
            }),
            const SizedBox(width: 4),
            Text('Adet', style: TextStyle(fontSize: 12, color: Colors.white70)),
          ],
        ),
      );
    }
  }

  Widget _qtyBtn(IconData icon, VoidCallback onTap) {
    return IconButton(
      icon: Icon(icon, size: 16, color: MarketTheme.primary),
      onPressed: onTap,
    );
  }

  Widget _buildSidePanel(
    List<Map<String, dynamic>> items,
    CartNotifier notifier,
  ) {
    final taxRate = ref.watch(globalTaxProvider);
    final total = notifier.totalAmount;

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: GlassCard(
        borderColor: MarketTheme.primary.withOpacity(0.2),
        child: Column(
          children: [
            Text(
              "FİŞ ÖZETİ",
              style: TextStyle(
                color: MarketTheme.primary,
                fontWeight: FontWeight.w900,
                fontSize: 12,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 32),
            _priceRow(
              "Ara Toplam",
              "${(total / (1 + (taxRate / 100))).toStringAsFixed(2)} ₺",
            ),
            _priceRow(
              "KDV (%${taxRate.toInt()})",
              "${(total - (total / (1 + (taxRate / 100)))).toStringAsFixed(2)} ₺",
            ),
            const Spacer(),
            const Divider(color: Colors.white10),
            const SizedBox(height: 16),
            const Text(
              "ÖDENECEK TUTAR",
              style: TextStyle(
                color: Colors.white38,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
            FittedBox(
              child: Text(
                "${total.toStringAsFixed(2)} ₺",
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 56,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 32),
            _payBtn(
              "NAKİT ÖDEME",
              Icons.payments_outlined,
              Colors.greenAccent,
              () => _finalizeSale(items, notifier, "NAKİT"),
            ),
            const SizedBox(height: 12),
            _payBtn(
              "KREDİ KARTI",
              Icons.credit_card_rounded,
              MarketTheme.primary,
              () => _finalizeSale(items, notifier, "K.KARTI"),
            ),
            const SizedBox(height: 12),
            _payBtn(
              "VERESİYE / MÜŞTERİ",
              Icons.person_outline_rounded,
              Colors.orangeAccent,
              items.isEmpty ? null : () => _openCustomerDialog(total),
            ),
          ],
        ),
      ),
    );
  }

  Widget _priceRow(String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white60)),
          Text(
            val,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _payBtn(
    String label,
    IconData icon,
    Color color,
    VoidCallback? action,
  ) {
    return SizedBox(
      width: double.infinity,
      height: 64,
      child: ElevatedButton.icon(
        onPressed: action,
        icon: Icon(icon, size: 22),
        label: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color.withOpacity(0.1),
          foregroundColor: color,
          side: BorderSide(color: color.withOpacity(0.4), width: 1.5),
        ),
      ),
    );
  }

  void _finalizeSale(List items, CartNotifier n, String method) async {
    if (items.isEmpty) return _showSnack("Sepet henüz boş!", isError: true);
    await n.completeSale(method);
    _showSnack("Satış başarıyla kaydedildi.");
  }

  void _openCustomerDialog(double total) {
    showDialog(
      context: context,
      builder: (context) => _CustomerSelectionDialog(total: total),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.shopping_cart_outlined,
            size: 80,
            color: Colors.white.withOpacity(0.05),
          ),
          const SizedBox(height: 16),
          Text(
            "Sepet Boş",
            style: TextStyle(
              color: Colors.white.withOpacity(0.1),
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomerSelectionDialog extends ConsumerWidget {
  final double total;
  const _CustomerSelectionDialog({required this.total});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customers = ref.watch(customersProvider);
    return Dialog(
      backgroundColor: Colors.transparent,
      child: GlassCard(
        width: 500,
        height: 600,
        child: Column(
          children: [
            const Text(
              "MÜŞTERİ SEÇİMİ",
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
            ),
            const SizedBox(height: 20),
            _buildSearchField(ref),
            const SizedBox(height: 20),
            Expanded(
              child: ListView.builder(
                itemCount: customers.length,
                itemBuilder: (context, index) {
                  final c = customers[index];
                  return ListTile(
                    title: Text(
                      c.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(c.phone),
                    trailing: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                    ),
                    onTap: () async {
                      await ref
                          .read(cartProvider.notifier)
                          .completeSale("VERESİYE", customerId: c.id);
                      Navigator.pop(context);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchField(WidgetRef ref) {
    return TextField(
      onChanged: (v) => ref.read(customersProvider.notifier).refresh(query: v),
      decoration: const InputDecoration(
        hintText: "İsim veya telefon ile ara...",
        prefixIcon: Icon(Icons.search),
      ),
    );
  }
}
