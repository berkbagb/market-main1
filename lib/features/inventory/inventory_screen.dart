import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market/core/theme.dart';
import 'package:market/core/widgets/base_scaffold.dart';
import 'package:market/core/widgets/glass_card.dart';
import 'package:market/features/inventory/product_provider.dart';
import 'package:market/core/models/product_model.dart';

class InventoryScreen extends ConsumerWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsProvider);

    return MarketScaffold(
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context, ref),
            const SizedBox(height: 24),
            _buildStatsOverview(productsAsync),
            const SizedBox(height: 24),
            Expanded(
              child: productsAsync.when(
                data: (list) => list.isEmpty
                    ? _buildEmptyState()
                    : _buildProductGrid(context, ref, list),
                loading: () => const Center(
                  child: CircularProgressIndicator(color: MarketTheme.primary),
                ),
                error: (e, s) => Center(
                  child: Text(
                    "Hata: $e",
                    style: const TextStyle(color: MarketTheme.error),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddProductDialog(context, ref),
        backgroundColor: MarketTheme.primary,
        icon: const Icon(Icons.add_box_rounded, color: Colors.white),
        label: const Text(
          "YENİ ÜRÜN EKLE",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "ENVANTER SİSTEMİ",
              style: TextStyle(
                color: MarketTheme.primary,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
                fontSize: 12,
              ),
            ),
            Text(
              "Stok Yönetimi",
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                letterSpacing: -1,
              ),
            ),
          ],
        ),
        const Spacer(),
        SizedBox(
          width: 450,
          child: GlassCard(
            padding: EdgeInsets.zero,
            child: TextField(
              onChanged: (v) =>
                  ref.read(productsProvider.notifier).filterProducts(v),
              decoration: const InputDecoration(
                hintText: "Ürün adı veya barkod ile ara...",
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: MarketTheme.primary,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatsOverview(AsyncValue<List<Product>> productsAsync) {
    return productsAsync.maybeWhen(
      data: (list) {
        final lowStockCount = list
            .where((p) => p.stock <= (p.minStockLevel ?? 5))
            .length;
        final totalValue = list.fold(
          0.0,
          (sum, item) => sum + (item.stock * item.sellPrice),
        );

        return Row(
          children: [
            _statCard(
              "Toplam Çeşit",
              list.length.toString(),
              Icons.category_rounded,
              MarketTheme.primary,
            ),
            const SizedBox(width: 16),
            _statCard(
              "Kritik Stok",
              lowStockCount.toString(),
              Icons.warning_amber_rounded,
              Colors.orangeAccent,
            ),
            const SizedBox(width: 16),
            _statCard(
              "Envanter Değeri",
              "₺${totalValue.toStringAsFixed(0)}",
              Icons.account_balance_wallet_rounded,
              Colors.greenAccent,
            ),
          ],
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: GlassCard(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.4),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductGrid(
    BuildContext context,
    WidgetRef ref,
    List<Product> list,
  ) {
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 1.3,
      ),
      itemCount: list.length,
      itemBuilder: (ctx, i) => _buildProductCard(context, ref, list[i]),
    );
  }

  Widget _buildProductCard(BuildContext context, WidgetRef ref, Product p) {
    final bool isLowStock = p.stock <= (p.minStockLevel ?? 5);

    return GlassCard(
      borderColor: isLowStock ? Colors.orangeAccent.withOpacity(0.5) : null,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _categoryBadge(p.category ?? "Genel"),
              _stockIndicator(p, isLowStock),
            ],
          ),
          const Spacer(),
          Text(
            p.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          Text(
            p.barcode,
            style: TextStyle(
              color: Colors.white.withOpacity(0.3),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "₺${p.sellPrice.toStringAsFixed(2)}",
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                  color: Colors.white,
                ),
              ),
              _buildActionMenu(context, ref, p),
            ],
          ),
        ],
      ),
    );
  }

  Widget _categoryBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: MarketTheme.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(
          color: MarketTheme.primary,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _stockIndicator(Product p, bool isLow) {
    return Row(
      children: [
        Icon(
          isLow
              ? Icons.warning_amber_rounded
              : Icons.check_circle_outline_rounded,
          color: isLow ? Colors.orangeAccent : Colors.greenAccent,
          size: 16,
        ),
        const SizedBox(width: 4),
        Text(
          "${p.stock.toInt()} ${p.unit}",
          style: TextStyle(
            color: isLow ? Colors.orangeAccent : Colors.greenAccent,
            fontWeight: FontWeight.w900,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildActionMenu(BuildContext context, WidgetRef ref, Product p) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert_rounded, color: Colors.white24),
      color: const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: (val) {
        if (val == 'edit')
          _openAddProductDialog(context, ref, existingProduct: p);
        if (val == 'delete') _confirmDelete(context, ref, p);
      },
      itemBuilder: (ctx) => [
        const PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit_rounded, size: 18),
              SizedBox(width: 8),
              Text("Düzenle"),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(
                Icons.delete_outline_rounded,
                color: Colors.redAccent,
                size: 18,
              ),
              SizedBox(width: 8),
              Text("Sil", style: TextStyle(color: Colors.redAccent)),
            ],
          ),
        ),
      ],
    );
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
          const SizedBox(height: 16),
          const Text(
            "Ürün Bulunamadı",
            style: TextStyle(
              color: Colors.white24,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // --- Dialoglar ve Yardımcı Fonksiyonlar (Önceki mantığın Glassmorphism hali) ---

  void _openAddProductDialog(
    BuildContext context,
    WidgetRef ref, {
    Product? existingProduct,
  }) {
    final nameC = TextEditingController(text: existingProduct?.name);
    final barC = TextEditingController(text: existingProduct?.barcode);
    final priceC = TextEditingController(
      text: existingProduct?.sellPrice.toString(),
    );
    final stockC = TextEditingController(
      text: existingProduct != null ? "0" : "",
    );

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: GlassCard(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                existingProduct == null ? "YENİ ÜRÜN EKLE" : "STOK GÜNCELLE",
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 24),
              _glassInput(nameC, "Ürün Adı", Icons.shopping_bag_outlined),
              _glassInput(
                barC,
                "Barkod",
                Icons.qr_code_scanner_rounded,
                enabled: existingProduct == null,
              ),
              Row(
                children: [
                  Expanded(
                    child: _glassInput(
                      priceC,
                      "Satış Fiyatı",
                      Icons.sell_outlined,
                      isNum: true,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _glassInput(
                      stockC,
                      existingProduct == null ? "Miktar" : "Eklenecek",
                      Icons.add_chart_rounded,
                      isNum: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      "İPTAL",
                      style: TextStyle(color: Colors.white38),
                    ),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: () async {
                      if (barC.text.isEmpty || nameC.text.isEmpty) return;
                      final stockVal = double.tryParse(stockC.text) ?? 0.0;
                      final priceVal = double.tryParse(priceC.text) ?? 0.0;

                      if (existingProduct != null) {
                        final updated = existingProduct.copyWith(
                          stock: existingProduct.stock + stockVal,
                          sellPrice: priceVal > 0
                              ? priceVal
                              : existingProduct.sellPrice,
                          name: nameC.text,
                        );
                        await ref
                            .read(productsProvider.notifier)
                            .updateProduct(updated);
                      } else {
                        await ref
                            .read(productsProvider.notifier)
                            .addProduct(
                              Product(
                                name: nameC.text,
                                barcode: barC.text,
                                buyPrice: 0,
                                sellPrice: priceVal,
                                stock: stockVal,
                                minStockLevel: 5,
                                taxRate: 20,
                              ),
                            );
                      }
                      if (context.mounted) Navigator.pop(context);
                    },
                    child: const Text("KAYDET"),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _glassInput(
    TextEditingController c,
    String l,
    IconData icon, {
    bool isNum = false,
    bool enabled = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: TextField(
          controller: c,
          enabled: enabled,
          keyboardType: isNum
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: InputDecoration(
            labelText: l,
            prefixIcon: Icon(icon, size: 20, color: MarketTheme.primary),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.all(16),
          ),
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref, Product p) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text(
          "Ürünü Sil?",
          style: TextStyle(
            color: Colors.redAccent,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text("${p.name} kalıcı olarak silinecek. Onaylıyor musunuz?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("VAZGEÇ"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              await ref.read(productsProvider.notifier).deleteProduct(p.id!);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text("SİL"),
          ),
        ],
      ),
    );
  }
}
