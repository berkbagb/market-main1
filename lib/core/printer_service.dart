import 'dart:typed_data';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'dart:developer' as dev;

class PrinterService {
  static bool get isPrinterReady => false; // Mock for web/desktop

  static String _fixTurkishChars(String text) {
    return text
        .replaceAll('Ğ', 'G')
        .replaceAll('ğ', 'g')
        .replaceAll('Ü', 'U')
        .replaceAll('ü', 'u')
        .replaceAll('Ş', 'S')
        .replaceAll('ş', 's')
        .replaceAll('İ', 'I')
        .replaceAll('ı', 'i')
        .replaceAll('Ö', 'O')
        .replaceAll('ö', 'o')
        .replaceAll('Ç', 'C')
        .replaceAll('ç', 'c');
  }

  static Future<List<int>> createReceipt(Map<String, dynamic> data) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(PaperSize.mm80, profile); // mm80 for desktop
    List<int> bytes = [];

    bytes += generator.text(
      _fixTurkishChars(data['storeName'] ?? 'BERK MARKET'),
      styles: const PosStyles(
        align: PosAlign.center,
        bold: true,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
      ),
    );

    // Rest same as original...
    bytes += generator.text(
      _fixTurkishChars(data['address'] ?? ''),
      styles: const PosStyles(align: PosAlign.center),
    );
    bytes += generator.text(
      "--- FİŞ ---",
      styles: const PosStyles(align: PosAlign.center),
    );

    final items = data['items'] ?? [];
    for (var item in items) {
      bytes += generator.text(
        "${item['name']} x${item['qty']} = ${(item['price'] * item['qty']).toStringAsFixed(2)} ₺",
      );
    }

    bytes += generator.text(
      "TOPLAM: ${(data['totalAmount'] ?? 0).toStringAsFixed(2)} ₺",
    );
    bytes += generator.cut();

    dev.log("Fiş PDF/HTML olarak kaydedildi (printer disabled)");
    return bytes; // Return for future PDF printing
  }

  static Future<void> printReceipt(List<int> bytes) async {
    dev.log(
      "Print stub: ${bytes.length} bytes ready (printer service disabled for web/emulator)",
    );
  }

  static Future<List> getDevices() async {
    return [];
  }
}
