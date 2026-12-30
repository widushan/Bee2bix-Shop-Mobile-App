import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bee2bix_shop_mobile_app/core/auth/auth_controller.dart';
import 'package:bee2bix_shop_mobile_app/core/utils/bee2bix_pdf.dart';
import 'package:bee2bix_shop_mobile_app/core/utils/formatters.dart';
import 'package:bee2bix_shop_mobile_app/main.dart';
import 'package:bee2bix_shop_mobile_app/widgets/bee_qr_widget.dart';

void main() {
  testWidgets('Landing page shows Bee2Bix branding and navigates to Login on Get Started',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = AuthController();
    await controller.initialize();

    await tester.pumpWidget(Bee2BixShopApp(authController: controller));
    await tester.pumpAndSettle();

    expect(find.text('SMART RETAIL SHOP COMPANION'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Wholesale Catalog'), findsOneWidget);
    expect(find.text('Counter POS'), findsOneWidget);

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('SHOP OWNER LOGIN'), findsOneWidget);
    expect(find.text('Sign In to Shop Portal'), findsOneWidget);
  });

  test('POS Receipt PDF (80mm & A4) and Wholesale Invoice PDF generate valid PDF bytes', () async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final posBytes = await Bee2BixPdfGenerator.buildPosReceiptPdf(
      {
        'bill_number': 'POS-261225-0001',
        'customer_name': 'Kamal Silva',
        'payment_method': 'cash',
        'status': 'completed',
        'subtotal': 384.0,
        'discount_amount': 0.0,
        'total_amount': 384.0,
        'amount_tendered': 500.0,
        'change_amount': 116.0,
        'sold_at_human': 'Dec 25, 2026 07:30 PM',
        'items': [
          {
            'product_name': 'Dhal Bulk',
            'quantity': 0.2,
            'unit_label': 'kg',
            'unit_price': 320.0,
            'discount_amount': 0.0,
            'line_total': 64.0,
          },
          {
            'product_name': 'Panadol 500mg',
            'quantity': 1,
            'unit_label': 'kg',
            'unit_price': 320.0,
            'discount_amount': 0.0,
            'line_total': 320.0,
          },
        ],
      },
      shopName: 'Jude Grocery Mart',
      thermal80mm: true,
    );

    expect(posBytes.length, greaterThan(500));
    expect(String.fromCharCodes(posBytes.take(4)), '%PDF');

    final invBytes = await Bee2BixPdfGenerator.buildWholesaleInvoicePdf(
      {
        'invoice_number': 'INV-261225-0009',
        'order_number': 'ORD-261225-AB12',
        'distributor_name': 'Go Cart',
        'payment_method': 'credit',
        'payment_status': 'unpaid',
        'status': 'out_for_delivery',
        'delivery_otp': '482910',
        'subtotal': 12500.0,
        'discount_total': 0.0,
        'total_amount': 12500.0,
        'created_at_human': 'Dec 25, 2026 07:15 PM',
        'items': [
          {
            'product_name': 'Araliya Rice White Nadu 5Kg',
            'quantity': 10,
            'unit_price': 1250.0,
            'discount_percentage': 0,
            'line_total': 12500.0,
          },
        ],
      },
      shopName: 'Jude Grocery Mart',
    );

    expect(invBytes.length, greaterThan(500));
    expect(String.fromCharCodes(invBytes.take(4)), '%PDF');
  });

  testWidgets('BeeQrWidget paints Delivery QR payload cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: BeeQrWidget(
              data: 'BEE2BIX-DELIVERY|ORD-261225-0001|482910',
              size: 160,
            ),
          ),
        ),
      ),
    );

    expect(find.byType(BeeQrWidget), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
  });

  test('cleanBarcode & matchesBarcode handle spaces, AIM prefixes, GS1-128, and UPC-A/EAN-13', () {
    expect(cleanBarcode('  479 214000 0014 \r\n'), '4792140000014');
    expect(cleanBarcode(']E04792140000014'), '4792140000014');
    expect(cleanBarcode(']C101047921400000141727123110B1'), '4792140000014');
    expect(cleanBarcode('(01)04792140000014(10)LOT9'), '4792140000014');
    expect(matchesBarcode('4792140000014', ' 479 214000 0014\t'), isTrue);
    expect(matchesBarcode('012345678905', '0012345678905'), isTrue);
    expect(matchesBarcode('0012345678905', '012345678905'), isTrue);
  });
}
