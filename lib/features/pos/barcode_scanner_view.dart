import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:market/features/pos/market_provider.dart';
import 'package:google_fonts/google_fonts.dart';

typedef BarcodeCallback = void Function(String barcode);

class BarcodeScannerView extends ConsumerStatefulWidget {
  final BarcodeCallback? onBarcodeDetected;
  const BarcodeScannerView({super.key, this.onBarcodeDetected});

  @override
  ConsumerState<BarcodeScannerView> createState() => _BarcodeScannerViewState();
}

class _BarcodeScannerViewState extends ConsumerState<BarcodeScannerView>
    with SingleTickerProviderStateMixin {
  late MobileScannerController controller;
  late AnimationController _animationController;
  bool isProcessing = false;

  // Tasarım Sabitleri (Lint: prefer_const_declarations düzeltildi)
  static const Color accentColor = Color(0xFF6366F1);
  static const Color surfaceDark = Color(0xFF0F172A);
  static const Color successGreen = Color(0xFF10B981);

  @override
  void initState() {
    super.initState();
    controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _animationController.dispose();
    controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (isProcessing) return;

    final barcode = capture.barcodes.firstOrNull;
    final code = barcode?.rawValue;

    if (code != null && code.isNotEmpty) {
      setState(() => isProcessing = true);
      HapticFeedback.lightImpact();

      widget.onBarcodeDetected?.call(code);
      _handleSuccess(code);

      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) {
          Navigator.pop(context);
        }
      });
    }
  }

  void _handleSuccess(String code) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          "$code sepete eklendi",
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
        ),
        backgroundColor: successGreen,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.only(bottom: 140, left: 40, right: 40),
        duration: const Duration(milliseconds: 1000),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => isProcessing = false);
    });
  }

  void _handleError(String code) {
    HapticFeedback.heavyImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isDismissible: false,
      builder: (context) => _ErrorSheet(
        code: code,
        onRetry: () {
          if (mounted) setState(() => isProcessing = false);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    const double scanAreaSize = 280.0; // Lint düzeltildi
    final double centerOffset = size.height / 2.2;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          MobileScanner(controller: controller, onDetect: _onDetect),

          CustomPaint(
            painter: ScannerOverlayPainter(
              rect: Rect.fromCenter(
                center: Offset(size.width / 2, centerOffset),
                width: scanAreaSize,
                height: scanAreaSize,
              ),
            ),
            child: const SizedBox.expand(),
          ),

          _buildLaser(centerOffset, scanAreaSize),
          _buildHeader(),
          _buildStatusPanel(),
        ],
      ),
    );
  }

  Widget _buildLaser(double center, double areaSize) {
    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        return Positioned(
          top:
              (center - areaSize / 2) + (areaSize * _animationController.value),
          left: (MediaQuery.of(context).size.width - areaSize) / 2,
          child: Container(
            width: areaSize,
            height: 2,
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: accentColor.withValues(
                    alpha: 0.5,
                  ), // withOpacity yerine withValues
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
              gradient: LinearGradient(
                colors: [
                  accentColor.withValues(alpha: 0),
                  accentColor,
                  accentColor.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Positioned(
      top: 60,
      left: 24,
      right: 24,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _navBtn(Icons.close, () => Navigator.pop(context)),
          Row(
            children: [
              ValueListenableBuilder(
                valueListenable: controller,
                builder: (context, state, child) {
                  final isOn = state.torchState == TorchState.on;
                  return _navBtn(
                    isOn ? Icons.flashlight_on : Icons.flashlight_off,
                    () => controller.toggleTorch(),
                    color: isOn ? Colors.yellow : Colors.white,
                  );
                },
              ),
              const SizedBox(width: 12),
              _navBtn(Icons.flip_camera_ios, () => controller.switchCamera()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusPanel() {
    final cartCount = ref.watch(cartProvider).length;
    return Positioned(
      bottom: 50,
      left: 24,
      right: 24,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: surfaceDark.withValues(alpha: 0.9), // withOpacity düzeltildi
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          children: [
            _cartBadge(cartCount),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isProcessing ? "İşleniyor..." : "Tarama Aktif",
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    "Barkodu çerçeveye ortalayın",
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.white38,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            IconButton.filled(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.done_all),
              style: IconButton.styleFrom(backgroundColor: accentColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navBtn(
    IconData icon,
    VoidCallback onTap, {
    Color color = Colors.white,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.black45,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white10),
        ),
        child: Icon(icon, color: color, size: 22),
      ),
    );
  }

  Widget _cartBadge(int count) {
    return Stack(
      alignment: Alignment.topRight,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.1), // withOpacity düzeltildi
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Icon(Icons.shopping_bag_outlined, color: accentColor),
        ),
        if (count > 0)
          CircleAvatar(
            radius: 8,
            backgroundColor: successGreen,
            child: Text(
              count.toString(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
      ],
    );
  }
}

class _ErrorSheet extends StatelessWidget {
  final String code;
  final VoidCallback onRetry;
  const _ErrorSheet({required this.code, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: Colors.redAccent,
            size: 60,
          ),
          const SizedBox(height: 20),
          Text(
            "Ürün Bulunamadı",
            style: GoogleFonts.plusJakartaSans(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            "$code barkodlu ürün sistemde kayıtlı değil.",
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54),
          ),
          const SizedBox(height: 30),
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                onRetry();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6366F1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ), // Hata düzeltildi: OutlinedBorder eklendi
              ),
              child: const Text(
                "DEVAM ET",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ScannerOverlayPainter extends CustomPainter {
  final Rect rect;
  ScannerOverlayPainter({required this.rect});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withValues(alpha: 0.7); // withOpacity düzeltildi
    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(30)))
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(path, paint);

    final borderPaint = Paint()
      ..color = const Color(0xFF6366F1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    const cornerSize = 40.0; // Değişken artık kullanılıyor

    // Köşeleri Çiz
    canvas.drawArc(
      Rect.fromLTWH(rect.left, rect.top, cornerSize, cornerSize),
      3.14,
      1.57,
      false,
      borderPaint,
    );
    canvas.drawArc(
      Rect.fromLTWH(rect.right - cornerSize, rect.top, cornerSize, cornerSize),
      -1.57,
      1.57,
      false,
      borderPaint,
    );
    canvas.drawArc(
      Rect.fromLTWH(
        rect.left,
        rect.bottom - cornerSize,
        cornerSize,
        cornerSize,
      ),
      1.57,
      1.57,
      false,
      borderPaint,
    );
    canvas.drawArc(
      Rect.fromLTWH(
        rect.right - cornerSize,
        rect.bottom - cornerSize,
        cornerSize,
        cornerSize,
      ),
      0,
      1.57,
      false,
      borderPaint,
    );
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}
