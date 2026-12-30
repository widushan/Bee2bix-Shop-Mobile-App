import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/theme/bee2bix_theme.dart';
import '../core/utils/formatters.dart';

/// Opens a full-screen camera barcode / QR scanner modal and returns the scanned code.
Future<String?> openCameraBarcodeScanner(
  BuildContext context, {
  String title = 'Scan Product / Bill Barcode',
}) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute<String>(
      fullscreenDialog: true,
      builder: (_) => _CameraBarcodeScannerScreen(title: title),
    ),
  );
}

class _CameraBarcodeScannerScreen extends StatefulWidget {
  const _CameraBarcodeScannerScreen({required this.title});

  final String title;

  @override
  State<_CameraBarcodeScannerScreen> createState() => _CameraBarcodeScannerScreenState();
}

class _CameraBarcodeScannerScreenState extends State<_CameraBarcodeScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.code93,
      BarcodeFormat.itf,
      BarcodeFormat.codabar,
      BarcodeFormat.qrCode,
      BarcodeFormat.dataMatrix,
    ],
  );
  bool _handled = false;
  bool _torchOn = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final cleaned = cleanBarcode(barcode.rawValue);
      if (cleaned.isNotEmpty) {
        _handled = true;
        Navigator.of(context).pop(cleaned);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: BeeColors.navyDark,
        foregroundColor: Colors.white,
        title: Text(
          widget.title,
          style: BeeTypography.heading(size: 16, color: Colors.white),
        ),
        actions: [
          IconButton(
            tooltip: 'Toggle Flashlight',
            onPressed: () {
              _controller.toggleTorch();
              setState(() => _torchOn = !_torchOn);
            },
            icon: Icon(
              _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              color: _torchOn ? BeeColors.honey : Colors.white,
            ),
          ),
          IconButton(
            tooltip: 'Switch Camera',
            onPressed: () => _controller.switchCamera(),
            icon: const Icon(Icons.cameraswitch_rounded, color: Colors.white),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.videocam_off_rounded, size: 46, color: BeeColors.honey),
                    const SizedBox(height: 12),
                    Text(
                      'Camera unavailable',
                      style: BeeTypography.heading(size: 17, color: Colors.white),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Please allow camera permission to scan barcodes, or type the barcode / SHP code manually.',
                      textAlign: TextAlign.center,
                      style: BeeTypography.body(size: 12.5, color: BeeColors.lightGrey),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: BeeColors.honey,
                        foregroundColor: BeeColors.navyDark,
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Go Back'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Scanning Reticle Overlay
          Center(
            child: Container(
              width: 260,
              height: 160,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: BeeColors.honey, width: 3),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 36,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: BeeColors.navyDark.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: BeeColors.honey.withValues(alpha: 0.5)),
              ),
              child: Text(
                'Align product barcode or POS bill barcode inside the honey frame',
                textAlign: TextAlign.center,
                style: BeeTypography.body(size: 12.5, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
