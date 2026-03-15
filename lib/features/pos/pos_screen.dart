import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market/core/theme.dart';
import 'package:market/core/widgets/base_scaffold.dart';
import 'package:market/core/widgets/glass_card.dart';
import 'package:market/features/pos/market_provider.dart';
import 'package:market/features/settings/settings_provider.dart';
import 'package:market/features/customers/customer_provider.dart';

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

  void _handleBarcodeSubmit(String value) async {
    if (value.isEmpty) return;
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

    return MarketScaffold(
      body: Row(
        children: [
          // SOL TARAF: Sepet Akışı
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(store.name),
                  const SizedBox(height: 24),
                  _buildBarcodeField(),
                  const SizedBox(height: 16),
                  Expanded(
                    child: cartItems.isEmpty
                        ? _buildEmptyState()
                        : _buildCartList(cartItems, cartNotifier),
                  ),
                ],
              ),
            ),
          ),
          // SAĞ TARAF: Ödeme Paneli
          SizedBox(width: 420, child: _buildSidePanel(cartItems, cartNotifier)),
        ],
      ),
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
    return GlassCard(
      padding: EdgeInsets.zero,
      child: TextField(
        controller: _barcodeController,
        focusNode: _barcodeFocusNode,
        autofocus: true,
        onSubmitted: _handleBarcodeSubmit,
        decoration: InputDecoration(
          hintText: "Barkod okutun veya ürün arayın...",
          prefixIcon: const Icon(Icons.qr_code_scanner_rounded, size: 24),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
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
                _buildProductIcon(),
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
                  "${(item['price'] * item['qty']).toStringAsFixed(2)} ₺",
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    color: MarketTheme.accent,
                  ),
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

  Widget _buildProductIcon() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: MarketTheme.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.inventory_2_outlined,
        color: MarketTheme.primary,
        size: 20,
      ),
    );
  }

  Widget _buildQtyController(Map item, CartNotifier notifier) {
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
              (item['qty'] - 1).clamp(1.0, 99.0),
            ),
          ),
          Text(
            "${item['qty'].toInt()}",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          _qtyBtn(Icons.add, () async {
            if (await notifier.checkStock(item['barcode'], item['qty'] + 1)) {
              notifier.updateQuantity(item['barcode'], item['qty'] + 1);
            } else {
              _showSnack("Stok yetersiz!", isError: true);
            }
          }),
        ],
      ),
    );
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
