import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

import '../core/theme/bee2bix_theme.dart';

/// Crisp offline ISO QR Code painter powered by the `qr` package.
class BeeQrWidget extends StatelessWidget {
  const BeeQrWidget({
    super.key,
    required this.data,
    this.size = 96,
    this.foregroundColor = BeeColors.navy,
    this.backgroundColor = BeeColors.white,
    this.padding = 6,
  });

  final String data;
  final double size;
  final Color foregroundColor;
  final Color backgroundColor;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BeeColors.border),
      ),
      child: CustomPaint(
        painter: _BeeQrPainter(data: data, color: foregroundColor),
      ),
    );
  }
}

class _BeeQrPainter extends CustomPainter {
  _BeeQrPainter({required this.data, required this.color});

  final String data;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final qrCode = QrCode.fromData(
      data: data,
      errorCorrectLevel: QrErrorCorrectLevel.M,
    );
    final qrImage = QrImage(qrCode);
    final count = qrImage.moduleCount;
    if (count <= 0) return;

    final moduleSize = size.width / count;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    for (var y = 0; y < count; y++) {
      for (var x = 0; x < count; x++) {
        if (qrImage.isDark(y, x)) {
          canvas.drawRect(
            Rect.fromLTWH(
              x * moduleSize,
              y * moduleSize,
              moduleSize + 0.25,
              moduleSize + 0.25,
            ),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BeeQrPainter oldDelegate) =>
      oldDelegate.data != data || oldDelegate.color != color;
}

/// Shows a large, bright Delivery Confirmation QR + OTP modal for the driver/sales rep to scan.
Future<void> showDeliveryQrDialog(
  BuildContext context, {
  required String orderNumber,
  required String otp,
  required String payload,
  required String distributorName,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: BeeColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      contentPadding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: BeeColors.honey,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'DELIVERY VERIFICATION QR',
              style: BeeTypography.heading(
                size: 10.5,
                color: BeeColors.navyDark,
                letterSpacing: 0.7,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(orderNumber, style: BeeTypography.heading(size: 19)),
          Text(
            distributorName,
            style: BeeTypography.body(size: 12.5, color: BeeColors.textSecondary),
          ),
          const SizedBox(height: 16),
          BeeQrWidget(data: payload, size: 210, padding: 12),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: BeeColors.honeySoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BeeColors.honey),
            ),
            child: Text(
              'OTP: $otp',
              style: BeeTypography.heading(
                size: 18,
                color: BeeColors.navyDark,
                letterSpacing: 2.2,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Show this QR code or 6-digit OTP to the Sales Rep / Driver upon receiving your order.',
            textAlign: TextAlign.center,
            style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ),
        ],
      ),
    ),
  );
}
