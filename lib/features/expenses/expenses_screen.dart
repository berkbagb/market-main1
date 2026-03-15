import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market/core/database_helper.dart';

/// Giderleri yöneten reaktif provider
/// Not: Daha profesyonel bir yapı için bu kısmı 'expense_provider.dart' dosyasına taşıyabilirsiniz.
final expensesProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final db = await DatabaseHelper.instance.database;
  // Sadece bu ayın giderlerini getirmek isterseniz WHERE cümlesi eklenebilir
  return await db.query('expenses', orderBy: 'createdAt DESC');
});

class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expensesAsync = ref.watch(expensesProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // --- MODERN APPBAR ---
          SliverAppBar(
            expandedHeight: 120,
            floating: true,
            pinned: true,
            backgroundColor: const Color(0xFF020617),
            elevation: 0,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 16,
              ),
              title: Text(
                "Dükkan Giderleri",
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                  color: Colors.white,
                ),
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(
                  Icons.add_chart_rounded,
                  color: Colors.orangeAccent,
                  size: 28,
                ),
                onPressed: () => _showAddExpenseDialog(context, ref),
              ),
              const SizedBox(width: 12),
            ],
          ),

          // --- ANA İÇERİK ---
          expensesAsync.when(
            data: (list) {
              if (list.isEmpty) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildEmptyState(),
                );
              }

              final totalExpense = list.fold<double>(
                0,
                (sum, item) => sum + (item['amount'] as num).toDouble(),
              );

              return SliverToBoxAdapter(
                child: Column(
                  children: [
                    _buildSummaryCard(totalExpense),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.history_rounded,
                            color: Colors.white24,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            "SON HAREKETLER",
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white24,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildExpenseList(list, ref),
                    const SizedBox(height: 100), // Kaydırma payı
                  ],
                ),
              );
            },
            loading: () => const SliverFillRemaining(
              child: Center(
                child: CircularProgressIndicator(color: Colors.orangeAccent),
              ),
            ),
            error: (e, _) => SliverFillRemaining(
              child: Center(
                child: Text(
                  "Hata: $e",
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(double total) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: const LinearGradient(
          colors: [Color(0xFFF97316), Color(0xFFEA580C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.orangeAccent.withValues(alpha: 0.2),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Toplam Harcama",
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Icon(
                Icons.trending_up_rounded,
                color: Colors.white.withValues(alpha: 0.5),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            child: Text(
              "₺${NumberFormat('#,###.00', 'tr_TR').format(total)}",
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 36,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseList(List<Map<String, dynamic>> list, WidgetRef ref) {
    return ListView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final item = list[index];
        final date = DateTime.parse(item['createdAt']);

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Dismissible(
            key: Key('expense_${item['id']}'),
            direction: DismissDirection.endToStart,
            confirmDismiss: (direction) async {
              // Silme öncesi basit bir onay mekanizması eklenebilir
              return true;
            },
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 24),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.delete_sweep_rounded,
                color: Colors.redAccent,
              ),
            ),
            onDismissed: (_) async {
              final db = await DatabaseHelper.instance.database;
              await db.delete(
                'expenses',
                where: 'id = ?',
                whereArgs: [item['id']],
              );
              ref.invalidate(expensesProvider);
            },
            child: _buildExpenseTile(item, date),
          ),
        );
      },
    );
  }

  Widget _buildExpenseTile(Map<String, dynamic> item, DateTime date) {
    final String category = item['category'] ?? 'Diğer';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: _getCategoryColor(category).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              _getCategoryIcon(category),
              color: _getCategoryColor(category),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['title'],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "$category • ${DateFormat('dd MMMM yyyy', 'tr_TR').format(date)}",
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            "-₺${NumberFormat('#,##0.00', 'tr_TR').format(item['amount'])}",
            style: GoogleFonts.plusJakartaSans(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  void _showAddExpenseDialog(BuildContext context, WidgetRef ref) {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    String selectedCat = 'Toptancı';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 24,
            right: 24,
            top: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                "Yeni Gider Kaydı",
                style: GoogleFonts.plusJakartaSans(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 32),
              _buildInput(
                titleCtrl,
                "Harcama Nedeni (Örn: Elektrik Faturası)",
                Icons.description_outlined,
              ),
              const SizedBox(height: 16),
              _buildInput(
                amountCtrl,
                "Tutar (₺)",
                Icons.confirmation_number_outlined,
                isNum: true,
              ),
              const SizedBox(height: 16),
              _buildCategorySelector(
                currentValue: selectedCat,
                onSelected: (val) => setModalState(() => selectedCat = val!),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orangeAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () async {
                    final title = titleCtrl.text.trim();
                    final amount =
                        double.tryParse(amountCtrl.text.replaceAll(',', '.')) ??
                        0;

                    if (title.isEmpty || amount <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            "Lütfen geçerli bir neden ve tutar girin.",
                          ),
                        ),
                      );
                      return;
                    }

                    final db = await DatabaseHelper.instance.database;
                    await db.insert('expenses', {
                      'title': title,
                      'amount': amount,
                      'category': selectedCat,
                      'createdAt': DateTime.now().toIso8601String(),
                    });

                    ref.invalidate(expensesProvider);
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: const Text(
                    "KAYDI TAMAMLA",
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategorySelector({
    required String currentValue,
    required void Function(String?) onSelected,
  }) {
    return DropdownButtonFormField<String>(
      value: currentValue,
      dropdownColor: const Color(0xFF1E293B),
      icon: const Icon(
        Icons.keyboard_arrow_down_rounded,
        color: Colors.white24,
      ),
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.03),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none,
        ),
        prefixIcon: const Icon(
          Icons.grid_view_rounded,
          color: Colors.orangeAccent,
          size: 20,
        ),
      ),
      items: ['Toptancı', 'Kira', 'Fatura', 'Personel', 'Diğer'].map((cat) {
        return DropdownMenuItem(value: cat, child: Text(cat));
      }).toList(),
      onChanged: onSelected,
    );
  }

  Widget _buildInput(
    TextEditingController ctrl,
    String hint,
    IconData icon, {
    bool isNum = false,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: isNum
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white24, fontSize: 14),
        prefixIcon: Icon(icon, color: Colors.white24, size: 20),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.03),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 18,
          horizontal: 16,
        ),
      ),
    );
  }

  IconData _getCategoryIcon(String cat) {
    switch (cat) {
      case 'Toptancı':
        return Icons.shopping_bag_rounded;
      case 'Kira':
        return Icons.vpn_key_rounded;
      case 'Fatura':
        return Icons.wb_incandescent_rounded;
      case 'Personel':
        return Icons.people_alt_rounded;
      default:
        return Icons.more_horiz_rounded;
    }
  }

  Color _getCategoryColor(String cat) {
    switch (cat) {
      case 'Toptancı':
        return Colors.blueAccent;
      case 'Kira':
        return Colors.purpleAccent;
      case 'Fatura':
        return Colors.amberAccent;
      case 'Personel':
        return Colors.tealAccent;
      default:
        return Colors.orangeAccent;
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.auto_graph_rounded,
            size: 80,
            color: Colors.white.withValues(alpha: 0.05),
          ),
          const SizedBox(height: 20),
          const Text(
            "Henüz bir harcama kaydı yok.",
            style: TextStyle(color: Colors.white24, fontSize: 16),
          ),
        ],
      ),
    );
  }
}
