import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market/features/customers/customer_provider.dart';
import 'package:market/core/models/customer_model.dart';
import 'package:intl/intl.dart';

class CustomerListScreen extends ConsumerWidget {
  const CustomerListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customers = ref.watch(customersProvider);

    final totalDebt = customers.fold<double>(
      0,
      (sum, item) => sum + (item.balance),
    );

    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF6366F1),
        onPressed: () => _showAddCustomerDialog(context, ref),
        icon: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white),
        label: Text(
          "YENİ MÜŞTERİ",
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
      body: Column(
        children: [
          _buildHeroHeader(totalDebt),
          _buildSearchBox(ref),
          Expanded(
            child: customers.isEmpty
                ? _buildEmptyState()
                : _buildCustomerList(customers, ref, context),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroHeader(double total) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 30),
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "MÜŞTERİ YÖNETİMİ",
            style: GoogleFonts.plusJakartaSans(
              color: const Color(0xFF6366F1),
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Veresiye\nDefteri",
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  height: 1.1,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFEF4444), Color(0xFFB91C1C)],
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      "TOPLAM ALACAK",
                      style: TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                    Text(
                      "${NumberFormat('#,###.00', 'tr_TR').format(total)} ₺",
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBox(WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: TextField(
        onChanged: (val) =>
            ref.read(customersProvider.notifier).refresh(query: val),
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: "Müşteri ara...",
          hintStyle: const TextStyle(color: Colors.white24),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: Color(0xFF6366F1),
          ),
          filled: true,
          fillColor: const Color(0xFF0F172A),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _buildCustomerList(
    List<Customer> customers,
    WidgetRef ref,
    BuildContext context,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 80),
      itemCount: customers.length,
      itemBuilder: (context, index) {
        final customer = customers[index];
        final bool isInDebt = customer.balance > 0;

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => _showPaymentDialog(context, ref, customer),
            onLongPress: () => _showOptionsBottomSheet(context, ref, customer),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor:
                        (isInDebt ? Colors.redAccent : Colors.greenAccent)
                            .withValues(alpha: 0.1),
                    child: Text(
                      customer.name.isNotEmpty
                          ? customer.name[0].toUpperCase()
                          : "?",
                      style: TextStyle(
                        color: isInDebt ? Colors.redAccent : Colors.greenAccent,
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),

                  // BÜTÜN YILDIZLI ROW YAPISINI SİLDİM, SADECE İKİ TEXT BIRAKTIM
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          customer.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 4),
                        // SADECE TELEFON NUMARASI
                        Text(
                          customer.phone,
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        "${customer.balance.toStringAsFixed(2)} ₺",
                        style: GoogleFonts.plusJakartaSans(
                          color: isInDebt
                              ? Colors.redAccent
                              : Colors.greenAccent,
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                        ),
                      ),
                      Text(
                        isInDebt ? "GÜNCEL BORÇ" : "BORCU YOK",
                        style: TextStyle(
                          color:
                              (isInDebt ? Colors.redAccent : Colors.greenAccent)
                                  .withValues(alpha: 0.5),
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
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

  void _showAddCustomerDialog(BuildContext context, WidgetRef ref) {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          "Yeni Müşteri",
          style: TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: "Ad Soyad",
                labelStyle: TextStyle(color: Colors.white38),
              ),
            ),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: "Telefon",
                labelStyle: TextStyle(color: Colors.white38),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("İPTAL"),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameController.text.trim().isNotEmpty) {
                ref
                    .read(customersProvider.notifier)
                    .addCustomer(nameController.text, phoneController.text);
                Navigator.pop(context);
              }
            },
            child: const Text("KAYDET"),
          ),
        ],
      ),
    );
  }

  void _showPaymentDialog(
    BuildContext context,
    WidgetRef ref,
    Customer customer,
  ) {
    final amountController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0F172A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text(
          customer.name,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "Mevcut Borç: ${customer.balance.toStringAsFixed(2)} ₺",
              style: const TextStyle(color: Colors.redAccent),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              autofocus: true,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 28),
              decoration: const InputDecoration(
                hintText: "0.00",
                suffixText: "₺",
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6366F1),
            ),
            onPressed: () {
              final miktar =
                  double.tryParse(amountController.text.replaceAll(',', '.')) ??
                  0;
              if (miktar > 0 && customer.id != null) {
                ref
                    .read(customersProvider.notifier)
                    .updateBalance(customer.id!, -miktar);
                Navigator.pop(context);
              }
            },
            child: const Text(
              "ÖDEMEYİ AL",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _showOptionsBottomSheet(
    BuildContext context,
    WidgetRef ref,
    Customer customer,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.delete_forever,
                color: Colors.redAccent,
              ),
              title: const Text(
                "Müşteriyi Sil",
                style: TextStyle(color: Colors.white),
              ),
              onTap: () {
                if (customer.id != null) {
                  ref
                      .read(customersProvider.notifier)
                      .deleteCustomer(customer.id!);
                  Navigator.pop(context);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.people_outline_rounded,
            size: 80,
            color: Colors.white.withValues(alpha: 0.05),
          ),
          const SizedBox(height: 16),
          const Text(
            "Müşteri bulunamadı.",
            style: TextStyle(color: Colors.white24),
          ),
        ],
      ),
    );
  }
}
