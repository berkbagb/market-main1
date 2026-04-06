import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:market/core/theme.dart';
import 'package:market/core/widgets/base_scaffold.dart';
import 'package:market/core/widgets/glass_card.dart';
import 'package:market/features/inventory/product_provider.dart';
import 'package:market/features/pos/market_provider.dart' hide categoryProvider;
import 'package:market/core/models/product_model.dart';

class InventoryScreen extends ConsumerWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsProvider);
    final categoriesAsync = ref.watch(categoryProvider);

    return MarketScaffold(
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context, ref),
            const SizedBox(height: 16),
            categoriesAsync.when(
              data: (cats) => _buildCategoryBar(ref, cats),
              loading: () => const SizedBox(height: 48),
              error: (e, s) => const SizedBox.shrink(),
            ),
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
                error: (e, s) => Center(child: Text("Hata: $e")),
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

  Widget _buildCategoryBar(
    WidgetRef ref,
    List<Map<String, dynamic>> categories,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _categoryChip(ref, "Hepsi", null),
          ...categories.map((c) => _categoryChip(ref, c['name'], c['id'])),
        ],
      ),
    );
  }

  Widget _categoryChip(WidgetRef ref, String label, int? id) {
    final selectedId = ref.watch(selectedCategoryProvider);
    final isSelected = selectedId == id;

    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (bool selected) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ref
                .read(productsProvider.notifier)
                .filterByCategory(selected ? id : null);
          });
        },
        selectedColor: MarketTheme.primary.withOpacity(0.2),
        checkmarkColor: MarketTheme.primary,
        backgroundColor: Colors.transparent,
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          letterSpacing: 0.2,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isSelected ? MarketTheme.primary : Colors.white24,
            width: 1.5,
          ),
        ),
      ),
    );
  }

  void _openAddProductDialog(
    BuildContext context,
    WidgetRef ref, {
    Product? existingProduct,
  }) {
    final nameC = TextEditingController(text: existingProduct?.name);
    final barC = TextEditingController(text: existingProduct?.barcode);
    final buyPriceC = TextEditingController(
      text: existingProduct?.buyPrice?.toString() ?? "",
    );
    final priceC = TextEditingController(
      text: existingProduct?.sellPrice.toString() ?? "",
    );
    final stockC = TextEditingController(
      text: existingProduct != null ? "0" : "",
    );

    String localUnit = existingProduct?.unit ?? "Adet";
    int? localSelectedCatId = existingProduct?.categoryId;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          void refreshUI() => setDialogState(() {});

          if (!buyPriceC.hasListeners) buyPriceC.addListener(refreshUI);
          if (!priceC.hasListeners) priceC.addListener(refreshUI);

          final buyVal =
              double.tryParse(buyPriceC.text.replaceAll(',', '.')) ?? 0.0;
          final sellVal =
              double.tryParse(priceC.text.replaceAll(',', '.')) ?? 0.0;
          final netProfit = sellVal - buyVal;
          final margin = buyVal > 0 ? (netProfit / buyVal) * 100 : 0.0;

          return Dialog(
            backgroundColor: Colors.transparent,
            child: GlassCard(
              width: 500,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      existingProduct == null
                          ? "YENİ ÜRÜN EKLE"
                          : "ÜRÜNÜ DÜZENLE",
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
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
                    ref
                        .watch(categoryProvider)
                        .maybeWhen(
                          data: (cats) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButtonFormField<int>(
                                value: localSelectedCatId,
                                hint: const Text("Kategori Seçin"),
                                dropdownColor: const Color(0xFF1E293B),
                                items: cats
                                    .map(
                                      (c) => DropdownMenuItem<int>(
                                        value: c['id'],
                                        child: Text(c['name']),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) => setDialogState(
                                  () => localSelectedCatId = v,
                                ),
                              ),
                            ),
                          ),
                          orElse: () => const SizedBox.shrink(),
                        ),
                    Row(
                      children: [
                        Expanded(
                          child: _glassInput(
                            buyPriceC,
                            "Alış Fiyatı",
                            Icons.arrow_downward_rounded,
                            isNum: true,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _glassInput(
                            priceC,
                            "Satış Fiyatı",
                            Icons.arrow_upward_rounded,
                            isNum: true,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _glassInput(
                            stockC,
                            existingProduct == null
                                ? "Miktar"
                                : "Stok Ekle (+)",
                            Icons.inventory_2_rounded,
                            isNum: true,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButtonFormField<String>(
                                value: localUnit,
                                decoration: const InputDecoration(
                                  labelText: "Birim",
                                  border: InputBorder.none,
                                ),
                                dropdownColor: const Color(0xFF1E293B),
                                items:
                                    [
                                          "Adet",
                                          "Kg",
                                          "Gr",
                                          "Lt",
                                          "Ml",
                                          "Paket",
                                          "Koli",
                                          "Çuval",
                                        ]
                                        .map(
                                          (u) => DropdownMenuItem(
                                            value: u,
                                            child: Text(u),
                                          ),
                                        )
                                        .toList(),
                                onChanged: (v) => setDialogState(
                                  () => localUnit = v ?? "Adet",
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.all(16),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: netProfit < 0
                            ? Colors.red.withOpacity(0.1)
                            : Colors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: netProfit < 0 ? Colors.red : Colors.green,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Tahmini Kâr:",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            "${netProfit >= 0 ? '+' : ''}${netProfit.toStringAsFixed(2)} ₺ (%${margin.toStringAsFixed(1)})",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: netProfit < 0 ? Colors.red : Colors.green,
                            ),
                          ),
                        ],
                      ),
                    ),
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
                            if (nameC.text.isEmpty) return;
                            final bP =
                                double.tryParse(
                                  buyPriceC.text.replaceAll(',', '.'),
                                ) ??
                                0.0;
                            final sP =
                                double.tryParse(
                                  priceC.text.replaceAll(',', '.'),
                                ) ??
                                0.0;
                            final st = double.tryParse(stockC.text) ?? 0.0;

                            if (existingProduct != null) {
                              final updated = existingProduct.copyWith(
                                name: nameC.text,
                                buyPrice: bP,
                                sellPrice: sP,
                                stock: existingProduct.stock + st,
                                categoryId: localSelectedCatId,
                                unit: localUnit,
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
                                      buyPrice: bP,
                                      sellPrice: sP,
                                      stock: st,
                                      categoryId: localSelectedCatId,
                                      minStockLevel: 5,
                                      unit: localUnit,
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
        },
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
        childAspectRatio: 1.2,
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
              _categoryBadge(p.categoryName ?? 'Genel'),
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
                ),
              ),
              _buildActionMenu(context, ref, p),
            ],
          ),
        ],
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
                fontSize: 12,
              ),
            ),
            Text(
              "Stok Yönetimi",
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900),
            ),
          ],
        ),
        const Spacer(),
        SizedBox(
          width: 400,
          child: GlassCard(
            padding: EdgeInsets.zero,
            child: TextField(
              onChanged: (v) =>
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    ref.read(productsProvider.notifier).filterBySearch(v);
                  }),
              decoration: const InputDecoration(
                hintText: "Ara...",
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: MarketTheme.primary,
                ),
                border: InputBorder.none,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _categoryBadge(String label) => Container(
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

  Widget _stockIndicator(Product p, bool isLow) => Row(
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
        "${p.stock.toInt()} ${p.unit ?? 'Adet'}",
        style: TextStyle(
          color: isLow ? Colors.orangeAccent : Colors.greenAccent,
          fontWeight: FontWeight.bold,
        ),
      ),
    ],
  );

  Widget _buildActionMenu(BuildContext context, WidgetRef ref, Product p) =>
      PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert_rounded, color: Colors.white24),
        onSelected: (val) {
          if (val == 'edit')
            _openAddProductDialog(context, ref, existingProduct: p);
          if (val == 'delete') _confirmDelete(context, ref, p);
        },
        itemBuilder: (ctx) => [
          const PopupMenuItem(value: 'edit', child: Text("Düzenle")),
          const PopupMenuItem(
            value: 'delete',
            child: Text("Sil", style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      );

  Widget _buildStatsOverview(
    AsyncValue<List<Product>> productsAsync,
  ) => productsAsync.maybeWhen(
    data: (list) => Row(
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
          list
              .where((p) => p.stock <= (p.minStockLevel ?? 5))
              .length
              .toString(),
          Icons.warning_amber_rounded,
          Colors.orangeAccent,
        ),
        const SizedBox(width: 16),
        _statCard(
          "Envanter Değeri",
          "₺${list.fold(0.0, (sum, item) => sum + (item.stock * item.sellPrice)).toStringAsFixed(0)}",
          Icons.account_balance_wallet_rounded,
          Colors.greenAccent,
        ),
      ],
    ),
    orElse: () => const SizedBox.shrink(),
  );

  Widget _statCard(String t, String v, IconData i, Color c) => Expanded(
    child: GlassCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(i, color: c),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.4),
                  fontSize: 12,
                ),
              ),
              Text(
                v,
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

  Widget _glassInput(
    TextEditingController c,
    String l,
    IconData icon, {
    bool isNum = false,
    bool enabled = true,
  }) => Padding(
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
        content: Text("${p.name} kalıcı olarak silinecek."),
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

  Widget _buildEmptyState() => const Center(
    child: Text(
      "Ürün Bulunamadı",
      style: TextStyle(color: Colors.white24, fontSize: 18),
    ),
  );
}
