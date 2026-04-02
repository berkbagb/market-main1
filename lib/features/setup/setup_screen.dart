import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Titreşim (HapticFeedback) için
import 'package:mobile_scanner/mobile_scanner.dart'; // Kamera için
import '../../core/services/connection_service.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  bool isScanning = false; // Kamerayı açıp kapatmak için kontrol

  // Bağlantı başarılı olduğunda çalışacak fonksiyon
  void _handleConnection(String qrCode) async {
    // Kurulum QR'ı mı kontrol et (Örn: 192.168.1.35:8080)
    if (qrCode.contains(':') && qrCode.contains('.')) {
      // 1. IP'yi hafızaya kaydet
      await ConnectionService.setServerAddress(qrCode);

      // 2. Kullanıcıya geri bildirim ver (Titreşim)
      HapticFeedback.heavyImpact();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Bağlantı Başarılı: $qrCode"),
            backgroundColor: Colors.green,
          ),
        );
        // 3. Ana ekrana yönlendir (Dashboard veya Home hangisiyse)
        Navigator.pushReplacementNamed(context, '/dashboard');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Bilgisayar Bağlantısı")),
      body: Center(
        child: isScanning
            ? Column(
                children: [
                  Expanded(
                    child: MobileScanner(
                      onDetect: (capture) {
                        final List<Barcode> barcodes = capture.barcodes;
                        for (final barcode in barcodes) {
                          final String? code = barcode.rawValue;
                          if (code != null) {
                            setState(
                              () => isScanning = false,
                            ); // Okuyunca kamerayı kapat
                            _handleConnection(code);
                          }
                        }
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: ElevatedButton(
                      onPressed: () => setState(() => isScanning = false),
                      child: const Text("Vazgeç"),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.computer, size: 80, color: Colors.blueGrey),
                  const SizedBox(height: 20),
                  const Text(
                    "Market Programına Bağlan",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 40, vertical: 10),
                    child: Text(
                      "Bilgisayarınızdaki programı açın ve ekrandaki QR kodu okutun.",
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 30),
                  ElevatedButton.icon(
                    onPressed: () => setState(() => isScanning = true),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text("Kamerayı Başlat"),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 30,
                        vertical: 15,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
