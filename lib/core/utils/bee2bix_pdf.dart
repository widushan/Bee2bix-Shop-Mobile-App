import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'formatters.dart';

class Bee2BixPdfGenerator {
  static final PdfColor _navy = PdfColor.fromHex('#142B3B');
  static final PdfColor _navyDark = PdfColor.fromHex('#0D1E2A');
  static final PdfColor _honey = PdfColor.fromHex('#F5B942');
  static final PdfColor _honeyDark = PdfColor.fromHex('#D99C24');
  static final PdfColor _honeySoft = PdfColor.fromHex('#FEF3C7');
  static final PdfColor _amberDark = PdfColor.fromHex('#92400E');
  static final PdfColor _surface = PdfColor.fromHex('#F4F7F9');
  static final PdfColor _tableHeadLight = PdfColor.fromHex('#F1F5F9');
  static final PdfColor _cardTint = PdfColor.fromHex('#F8FAFC');
  static final PdfColor _border = PdfColor.fromHex('#DCE5EA');
  static final PdfColor _lineGrey = PdfColor.fromHex('#E2E8F0');
  static final PdfColor _muted = PdfColor.fromHex('#64748B');
  static final PdfColor _slate = PdfColor.fromHex('#475569');
  static final PdfColor _emerald = PdfColor.fromHex('#047857');
  static final PdfColor _emeraldSoft = PdfColor.fromHex('#ECFDF5');
  static final PdfColor _emeraldBorder = PdfColor.fromHex('#A7F3D0');
  static final PdfColor _rose = PdfColor.fromHex('#BE123C');
  static final PdfColor _roseSoft = PdfColor.fromHex('#FFF1F2');
  static final PdfColor _amberSoft = PdfColor.fromHex('#FFFBEB');
  static final PdfColor _amber = PdfColor.fromHex('#B45309');

  static final NumberFormat _plainNumFmt = NumberFormat('#,##0.00', 'en_US');

  static String _plainMoney(num value) => _plainNumFmt.format(value.toDouble());

  static Future<pw.ThemeData> _loadTheme() async {
    try {
      final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Lexend-Regular.ttf'));
      final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Saira-Bold.ttf'));
      return pw.ThemeData.withFont(base: regular, bold: bold);
    } catch (_) {
      return pw.ThemeData.base();
    }
  }

  static Future<pw.MemoryImage?> _loadBee2BixLogo() async {
    try {
      final bytes = await rootBundle.load('assets/images/bee2bix-logo.png');
      return pw.MemoryImage(bytes.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  /// Fetches a remote logo URL (e.g. Cloudinary) as PDF-safe PNG/JPG bytes.
  static Future<pw.MemoryImage?> _loadNetworkImage(String? rawUrl) async {
    if (rawUrl == null || rawUrl.trim().isEmpty) return null;
    var url = rawUrl.trim();

    // Ask Cloudinary to deliver PDF-safe PNG (handles WEBP/SVG transparently)
    if (url.contains('res.cloudinary.com') && url.contains('/image/upload/')) {
      if (url.contains('/image/upload/f_auto,q_auto/')) {
        url = url.replaceFirst(
          '/image/upload/f_auto,q_auto/',
          '/image/upload/f_png,q_90,w_280,c_limit/',
        );
      } else if (!url.contains('/f_png')) {
        url = url.replaceFirst(
          '/image/upload/',
          '/image/upload/f_png,q_90,w_280,c_limit/',
        );
      }
      if (url.endsWith('.svg')) {
        url = '${url.substring(0, url.length - 4)}.png';
      }
    }

    try {
      final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        return pw.MemoryImage(res.bodyBytes);
      }
    } catch (_) {
      // Fallback silently to initials / text
    }
    return null;
  }

  static pw.Widget _dashedDivider() {
    return pw.LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints?.maxWidth ?? 200;
        final dashCount = (width / 5).floor().clamp(8, 120);
        return pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: List.generate(
            dashCount,
            (_) => pw.Container(width: 2.5, height: 0.8, color: _border),
          ),
        );
      },
    );
  }

  /// Generates a POS Customer Receipt PDF matching the Web POS Receipt layout 1-to-1.
  static Future<Uint8List> buildPosReceiptPdf(
    Map<String, dynamic> sale, {
    required String shopName,
    String? shopLogoUrl,
    String? shopPhone,
    String? shopEmail,
    String? shopLocation,
    bool thermal80mm = true,
  }) async {
    final results = await Future.wait([
      _loadTheme(),
      _loadBee2BixLogo(),
      _loadNetworkImage(shopLogoUrl),
    ]);
    final theme = results[0] as pw.ThemeData;
    final beeLogo = results[1] as pw.MemoryImage?;
    final shopLogo = results[2] as pw.MemoryImage?;
    final doc = pw.Document(theme: theme);

    final billNo = asString(sale['bill_number'], 'POS-RECEIPT');
    final items = asMapList(sale['items']);
    final isVoid = asString(sale['status']).toLowerCase() == 'voided';
    final subtotal = asDouble(sale['subtotal'], asDouble(sale['total_amount']));
    final totalDiscount = asDouble(sale['discount_amount']);
    final grandTotal = asDouble(sale['total_amount']);
    final tendered = asDouble(sale['amount_tendered']);
    final change = asDouble(sale['change_amount']);
    final customerName = asString(sale['customer_name']).isNotEmpty
        ? asString(sale['customer_name'])
        : 'Walk-in Customer';
    final payMethod = asString(sale['payment_method'], 'cash').replaceAll('_', ' ').toUpperCase();

    final pageFormat = thermal80mm
        ? const PdfPageFormat(
            80 * PdfPageFormat.mm,
            double.infinity,
            marginAll: 4.5 * PdfPageFormat.mm,
          )
        : PdfPageFormat.a4.copyWith(
            marginLeft: 16 * PdfPageFormat.mm,
            marginRight: 16 * PdfPageFormat.mm,
            marginTop: 14 * PdfPageFormat.mm,
            marginBottom: 14 * PdfPageFormat.mm,
          );

    final fs = thermal80mm ? 7.8 : 10.0;
    final titleFs = thermal80mm ? 14.0 : 20.0;

    final contactLine = [
      if (shopPhone != null && shopPhone.trim().isNotEmpty) 'Tel: ${shopPhone.trim()}',
      if (shopEmail != null && shopEmail.trim().isNotEmpty) shopEmail.trim(),
    ].join(' • ');

    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // Signature Navy -> Honey -> Navy Top Accent Strip (matching Web)
            pw.Row(
              children: [
                pw.Expanded(child: pw.Container(height: 3.5, color: _navy)),
                pw.Expanded(child: pw.Container(height: 3.5, color: _honey)),
                pw.Expanded(child: pw.Container(height: 3.5, color: _navy)),
              ],
            ),
            pw.SizedBox(height: 10),

            // Centered Shop Logo + Name + Address + Contact
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                if (shopLogo != null) ...[
                  pw.Image(
                    shopLogo,
                    height: thermal80mm ? 34 : 48,
                    fit: pw.BoxFit.contain,
                  ),
                  pw.SizedBox(height: 6),
                ],
                pw.Text(
                  shopName.isEmpty ? 'Bee2Bix Retail Shop' : shopName,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: titleFs,
                    fontWeight: pw.FontWeight.bold,
                    color: _navy,
                  ),
                ),
                if (shopLocation != null && shopLocation.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 2),
                  pw.Text(
                    shopLocation.trim(),
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(fontSize: fs - 0.5, color: _slate),
                  ),
                ],
                if (contactLine.isNotEmpty) ...[
                  pw.SizedBox(height: 1.5),
                  pw.Text(
                    contactLine,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(fontSize: fs - 0.5, color: _slate),
                  ),
                ],
                if (isVoid) ...[
                  pw.SizedBox(height: 5),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: _rose, width: 1.4),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Text(
                      'VOIDED RECEIPT',
                      style: pw.TextStyle(
                        fontSize: fs,
                        fontWeight: pw.FontWeight.bold,
                        color: _rose,
                      ),
                    ),
                  ),
                ],
              ],
            ),

            pw.SizedBox(height: 9),
            _dashedDivider(),
            pw.SizedBox(height: 7),

            // 2-Column Meta Grid matching Web
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.RichText(
                        text: pw.TextSpan(
                          style: pw.TextStyle(fontSize: fs - 0.3, color: _muted),
                          children: [
                            const pw.TextSpan(text: 'Bill No: '),
                            pw.TextSpan(
                              text: billNo,
                              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _navy),
                            ),
                          ],
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.RichText(
                        text: pw.TextSpan(
                          style: pw.TextStyle(fontSize: fs - 0.3, color: _muted),
                          children: [
                            const pw.TextSpan(text: 'Customer: '),
                            pw.TextSpan(
                              text: customerName,
                              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _navy),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.RichText(
                        textAlign: pw.TextAlign.right,
                        text: pw.TextSpan(
                          style: pw.TextStyle(fontSize: fs - 0.3, color: _muted),
                          children: [
                            const pw.TextSpan(text: 'Date: '),
                            pw.TextSpan(
                              text: asString(sale['sold_at_human']),
                              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _navy),
                            ),
                          ],
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.RichText(
                        textAlign: pw.TextAlign.right,
                        text: pw.TextSpan(
                          style: pw.TextStyle(fontSize: fs - 0.3, color: _muted),
                          children: [
                            const pw.TextSpan(text: 'Payment: '),
                            pw.TextSpan(
                              text: payMethod,
                              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _navy),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            pw.SizedBox(height: 7),
            _dashedDivider(),
            pw.SizedBox(height: 8),

            // Clean Light-Grey 4-Column Items Table Header (matching Web Image 3!)
            pw.Container(
              color: _tableHeadLight,
              padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
              child: pw.Row(
                children: [
                  pw.Expanded(
                    flex: 5,
                    child: pw.Text(
                      'ITEM',
                      style: pw.TextStyle(
                        fontSize: fs - 0.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                  ),
                  pw.Expanded(
                    flex: 2,
                    child: pw.Text(
                      'QTY',
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        fontSize: fs - 0.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                  ),
                  pw.Expanded(
                    flex: 2,
                    child: pw.Text(
                      'PRICE',
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        fontSize: fs - 0.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                  ),
                  pw.Expanded(
                    flex: 3,
                    child: pw.Text(
                      'TOTAL',
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        fontSize: fs - 0.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Numbered Line Items with Code subline
            ...List.generate(items.length, (idx) {
              final item = items[idx];
              final qty = asDouble(item['quantity']);
              final uLabel = asString(item['unit_label'], 'Unit');
              final uPrice = asDouble(item['unit_price']);
              final disc = asDouble(item['discount_amount']);
              final lineTotal = asDouble(item['line_total']);
              final code = asString(item['product_code']);
              final qtyText = uLabel.toLowerCase() == 'unit'
                  ? formatQty(qty)
                  : '${formatQty(qty)} $uLabel';

              return pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5.5),
                decoration: pw.BoxDecoration(
                  border: pw.Border(bottom: pw.BorderSide(color: _lineGrey, width: 0.6)),
                ),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      flex: 5,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            '${idx + 1}. ${asString(item['product_name'])}',
                            style: pw.TextStyle(
                              fontSize: fs,
                              fontWeight: pw.FontWeight.bold,
                              color: _navy,
                            ),
                          ),
                          if (code.isNotEmpty)
                            pw.Text(
                              'Code: $code',
                              style: pw.TextStyle(fontSize: fs - 1.0, color: _muted),
                            ),
                          if (disc > 0)
                            pw.Text(
                              'Disc: -${formatLkr(disc)}',
                              style: pw.TextStyle(fontSize: fs - 1.0, color: _emerald),
                            ),
                        ],
                      ),
                    ),
                    pw.Expanded(
                      flex: 2,
                      child: pw.Text(
                        qtyText,
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(fontSize: fs - 0.2, color: _navy),
                      ),
                    ),
                    pw.Expanded(
                      flex: 2,
                      child: pw.Text(
                        _plainMoney(uPrice),
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(fontSize: fs - 0.2, color: _slate),
                      ),
                    ),
                    pw.Expanded(
                      flex: 3,
                      child: pw.Text(
                        _plainMoney(lineTotal),
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(
                          fontSize: fs,
                          fontWeight: pw.FontWeight.bold,
                          color: _navy,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),

            pw.SizedBox(height: 8),
            _dashedDivider(),
            pw.SizedBox(height: 7),

            // Totals
            _pdfTotalRow(
              'Subtotal (${items.length} ${items.length == 1 ? 'item' : 'items'})',
              formatLkr(subtotal),
              fs,
              labelColor: _navy,
            ),
            if (totalDiscount > 0)
              _pdfTotalRow(
                'Discount',
                '- ${formatLkr(totalDiscount)}',
                fs,
                valueColor: _emerald,
              ),

            pw.SizedBox(height: 5),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: pw.BoxDecoration(
                color: _navy,
                borderRadius: pw.BorderRadius.circular(7),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'GRAND TOTAL',
                    style: pw.TextStyle(
                      fontSize: fs + 1.0,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                  ),
                  pw.Text(
                    formatLkr(grandTotal),
                    style: pw.TextStyle(
                      fontSize: fs + 1.6,
                      fontWeight: pw.FontWeight.bold,
                      color: _honey,
                    ),
                  ),
                ],
              ),
            ),

            if (tendered > 0) ...[
              pw.SizedBox(height: 6),
              _pdfTotalRow('Cash Tendered', formatLkr(tendered), fs, labelColor: _navy),
              _pdfTotalRow(
                'Balance / Change',
                formatLkr(change),
                fs,
                labelColor: _navy,
                boldLabel: true,
              ),
            ],

            pw.SizedBox(height: 10),

            // Soft Rounded Barcode Verification Card (matching Web Image 3!)
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: pw.BoxDecoration(
                color: _cardTint,
                border: pw.Border.all(color: _border, width: 0.8),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                children: [
                  pw.BarcodeWidget(
                    barcode: pw.Barcode.code128(),
                    data: billNo,
                    width: thermal80mm ? 54 * PdfPageFormat.mm : 76 * PdfPageFormat.mm,
                    height: thermal80mm ? 11 * PdfPageFormat.mm : 14 * PdfPageFormat.mm,
                    drawText: false,
                  ),
                  pw.SizedBox(height: 5),
                  pw.Text(
                    billNo,
                    style: pw.TextStyle(
                      fontSize: fs + 0.4,
                      fontWeight: pw.FontWeight.bold,
                      color: _navy,
                      letterSpacing: 1.5,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Scan this barcode to verify bill or process returns',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(fontSize: fs - 1.2, color: _muted),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 10),
            pw.Divider(color: _lineGrey, thickness: 0.7),
            pw.SizedBox(height: 6),

            // Centered Branded Footer matching Web Image 3
            pw.Text(
              'Thank you for shopping with us!',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: fs,
                fontWeight: pw.FontWeight.bold,
                color: _navy,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                if (beeLogo != null) ...[
                  pw.Image(beeLogo, height: thermal80mm ? 12 : 15),
                  pw.SizedBox(width: 6),
                ],
                pw.Text(
                  '© ${DateTime.now().year} Bee2Bix. All rights reserved.',
                  style: pw.TextStyle(fontSize: fs - 1.0, color: _muted),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  /// Generates a professional A4 Wholesale Delivery Invoice PDF matching Web Image 1 1-to-1.
  static Future<Uint8List> buildWholesaleInvoicePdf(
    Map<String, dynamic> order, {
    required String shopName,
    String? shopOwnerName,
    String? shopPhone,
    String? shopEmail,
    String? shopLocation,
  }) async {
    final results = await Future.wait([
      _loadTheme(),
      _loadBee2BixLogo(),
      _loadNetworkImage(order['distributor_logo']?.toString()),
    ]);
    final theme = results[0] as pw.ThemeData;
    final beeLogo = results[1] as pw.MemoryImage?;
    final distLogo = results[2] as pw.MemoryImage?;
    final doc = pw.Document(theme: theme);

    final invoiceNo = asString(order['invoice_number']).isNotEmpty
        ? asString(order['invoice_number'])
        : asString(order['order_number'], 'DRAFT-INVOICE');
    final orderNo = asString(order['order_number']);
    final distName = asString(order['distributor_name'], 'Wholesale Distributor');
    final distIndustry = asString(order['distributor_industry']);
    final distAddress = asString(order['distributor_address']);
    final distContact = asString(order['distributor_contact']);
    final distEmail = asString(order['distributor_email']);
    final distContactLine = [
      if (distContact.isNotEmpty) 'Tel: $distContact',
      if (distEmail.isNotEmpty) distEmail,
    ].join(' • ');

    final shopContactLine = [
      if (shopPhone != null && shopPhone.trim().isNotEmpty) 'Tel: ${shopPhone.trim()}',
      if (shopEmail != null && shopEmail.trim().isNotEmpty) shopEmail.trim(),
    ].join(' • ');

    final items = asMapList(order['items']);
    final totalUnits = items.fold<double>(0, (s, i) => s + asDouble(i['quantity']));
    final subtotal = asDouble(order['subtotal'], asDouble(order['total_amount']));
    final discountTotal = asDouble(order['discount_total']);
    final grandTotal = asDouble(order['total_amount']);
    final paymentMethod = asString(order['payment_method']) == 'credit'
        ? 'Credit Account'
        : 'Cash on Delivery (COD)';
    final payStatusRaw = asString(order['payment_status'], 'unpaid').toLowerCase();
    final payStatusLabel = payStatusRaw.toUpperCase();
    final payBadgeBg = payStatusRaw == 'paid'
        ? _emeraldSoft
        : (payStatusRaw == 'partial' ? _amberSoft : _roseSoft);
    final payBadgeFg = payStatusRaw == 'paid'
        ? _emerald
        : (payStatusRaw == 'partial' ? _amber : _rose);

    final salesRepName = asString(order['sales_rep_name']);
    final salesRepPhone = asString(order['sales_rep_phone']);
    final driverText = salesRepName.isNotEmpty
        ? '$salesRepName${salesRepPhone.isNotEmpty ? ' ($salesRepPhone)' : ''}'
        : 'Assigned at Dispatch';
    final otp = asString(order['delivery_otp']);
    final invoiceDate = asString(order['ready_at']).isNotEmpty
        ? asString(order['ready_at'])
        : asString(order['created_at_human']);
    final distInitials = distName.trim().length >= 2
        ? distName.trim().substring(0, 2).toUpperCase()
        : 'DT';

    // Use Page (when <= 12 items) so signatures & footer lock cleanly to the bottom just like Web Image 1!
    final useSinglePage = items.length <= 12;

    pw.Widget buildHeader() => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(height: 5, color: _navy),
            pw.Container(height: 2.5, color: _honey),
            pw.SizedBox(height: 16),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                // Left: Distributor Logo Box + Name + Industry + Address + Contact
                pw.Expanded(
                  flex: 6,
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      if (distLogo != null)
                        pw.Container(
                          width: 52,
                          height: 52,
                          padding: const pw.EdgeInsets.all(4),
                          decoration: pw.BoxDecoration(
                            color: PdfColors.white,
                            border: pw.Border.all(color: _border),
                            borderRadius: pw.BorderRadius.circular(10),
                          ),
                          child: pw.Image(distLogo, fit: pw.BoxFit.contain),
                        )
                      else
                        pw.Container(
                          width: 52,
                          height: 52,
                          alignment: pw.Alignment.center,
                          decoration: pw.BoxDecoration(
                            color: _navy,
                            borderRadius: pw.BorderRadius.circular(10),
                          ),
                          child: pw.Text(
                            distInitials,
                            style: pw.TextStyle(
                              fontSize: 18,
                              fontWeight: pw.FontWeight.bold,
                              color: _honey,
                            ),
                          ),
                        ),
                      pw.SizedBox(width: 12),
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              distName,
                              style: pw.TextStyle(
                                fontSize: 18,
                                fontWeight: pw.FontWeight.bold,
                                color: _navy,
                              ),
                            ),
                            if (distIndustry.isNotEmpty) ...[
                              pw.SizedBox(height: 1.5),
                              pw.Text(
                                distIndustry,
                                style: pw.TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: pw.FontWeight.bold,
                                  color: _honeyDark,
                                ),
                              ),
                            ],
                            if (distAddress.isNotEmpty) ...[
                              pw.SizedBox(height: 3),
                              pw.Text(
                                distAddress,
                                style: pw.TextStyle(fontSize: 9, color: _slate),
                              ),
                            ],
                            if (distContactLine.isNotEmpty) ...[
                              pw.SizedBox(height: 1.5),
                              pw.Text(
                                distContactLine,
                                style: pw.TextStyle(fontSize: 9, color: _slate),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 12),
                // Right: Honey Badge + Invoice No + Meta + Code-128 Barcode
                pw.Expanded(
                  flex: 5,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                        decoration: pw.BoxDecoration(
                          color: _honey,
                          borderRadius: pw.BorderRadius.circular(5),
                        ),
                        child: pw.Text(
                          'WHOLESALE DELIVERY INVOICE',
                          style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                            color: _navyDark,
                          ),
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      pw.Text(
                        invoiceNo,
                        style: pw.TextStyle(
                          fontSize: 15,
                          fontWeight: pw.FontWeight.bold,
                          color: _navy,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Order No: $orderNo',
                        style: pw.TextStyle(fontSize: 8.8, color: _slate),
                      ),
                      pw.Text(
                        'Invoice Date: $invoiceDate',
                        style: pw.TextStyle(fontSize: 8.8, color: _slate),
                      ),
                      pw.Text(
                        'Status: ${humanizeStatus(asString(order['status']))}',
                        style: pw.TextStyle(fontSize: 8.8, color: _slate),
                      ),
                      pw.SizedBox(height: 7),
                      pw.BarcodeWidget(
                        barcode: pw.Barcode.code128(),
                        data: invoiceNo,
                        width: 150,
                        height: 28,
                        drawText: false,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 12),
            pw.Divider(color: _lineGrey, thickness: 1.2),
          ],
        );

    pw.Widget buildParties() => pw.Container(
          margin: const pw.EdgeInsets.symmetric(vertical: 10),
          padding: const pw.EdgeInsets.all(13),
          decoration: pw.BoxDecoration(
            color: _surface,
            border: pw.Border.all(color: _border),
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'BILL & DELIVER TO (RETAIL SHOP)',
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: _muted,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      shopName,
                      style: pw.TextStyle(
                        fontSize: 12.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                    if (shopOwnerName != null && shopOwnerName.isNotEmpty)
                      pw.Text(
                        'Owner: $shopOwnerName',
                        style: pw.TextStyle(fontSize: 9.2, color: _navy),
                      ),
                    if (shopLocation != null && shopLocation.trim().isNotEmpty)
                      pw.Text(
                        shopLocation.trim(),
                        style: pw.TextStyle(fontSize: 9, color: _slate),
                      ),
                    if (shopContactLine.isNotEmpty)
                      pw.Text(
                        shopContactLine,
                        style: pw.TextStyle(fontSize: 9, color: _slate),
                      ),
                  ],
                ),
              ),
              pw.SizedBox(width: 16),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'DELIVERY & PAYMENT DETAILS',
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: _muted,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Payment Method: $paymentMethod',
                      style: pw.TextStyle(fontSize: 9.2, color: _navy),
                    ),
                    pw.SizedBox(height: 2.5),
                    pw.Row(
                      children: [
                        pw.Text(
                          'Payment Status: ',
                          style: pw.TextStyle(fontSize: 9.2, color: _navy),
                        ),
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: pw.BoxDecoration(
                            color: payBadgeBg,
                            borderRadius: pw.BorderRadius.circular(99),
                          ),
                          child: pw.Text(
                            payStatusLabel,
                            style: pw.TextStyle(
                              fontSize: 7.8,
                              fontWeight: pw.FontWeight.bold,
                              color: payBadgeFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 2.5),
                    pw.Text(
                      'Sales Rep / Driver: $driverText',
                      style: pw.TextStyle(fontSize: 9.2, color: _navy),
                    ),
                    if (otp.isNotEmpty) ...[
                      pw.SizedBox(height: 2.5),
                      pw.Row(
                        children: [
                          pw.Text(
                            'Delivery OTP: ',
                            style: pw.TextStyle(fontSize: 9.2, color: _navy),
                          ),
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: pw.BoxDecoration(
                              color: _honeySoft,
                              borderRadius: pw.BorderRadius.circular(4),
                            ),
                            child: pw.Text(
                              otp,
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                                color: _amberDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );

    pw.Widget buildItemsTable() => pw.Column(
          children: [
            // Navy Header Row matching Web Image 1
            pw.Container(
              color: _navy,
              padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: pw.Row(
                children: [
                  pw.SizedBox(
                    width: 22,
                    child: pw.Text(
                      '#',
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                  pw.Expanded(
                    flex: 5,
                    child: pw.Text(
                      'PRODUCT DESCRIPTION',
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                  pw.SizedBox(
                    width: 48,
                    child: pw.Text(
                      'QTY',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                  pw.SizedBox(
                    width: 78,
                    child: pw.Text(
                      'UNIT PRICE (LKR)',
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                  pw.SizedBox(
                    width: 46,
                    child: pw.Text(
                      'DISC %',
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                  pw.SizedBox(
                    width: 84,
                    child: pw.Text(
                      'LINE TOTAL (LKR)',
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ...List.generate(items.length, (idx) {
              final item = items[idx];
              final subParts = [
                if (asString(item['size_with_dimension']).isNotEmpty)
                  'Size: ${asString(item['size_with_dimension'])}',
                if (asString(item['product_code']).isNotEmpty)
                  'Code: ${asString(item['product_code'])}',
                if (asString(item['barcode']).isNotEmpty)
                  'Barcode: ${asString(item['barcode'])}',
              ].join(' | ');

              return pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                decoration: pw.BoxDecoration(
                  color: idx.isOdd ? _cardTint : PdfColors.white,
                  border: pw.Border(bottom: pw.BorderSide(color: _lineGrey, width: 0.7)),
                ),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.SizedBox(
                      width: 22,
                      child: pw.Text('${idx + 1}', style: const pw.TextStyle(fontSize: 9.2)),
                    ),
                    pw.Expanded(
                      flex: 5,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            asString(item['product_name']),
                            style: pw.TextStyle(
                              fontSize: 9.5,
                              fontWeight: pw.FontWeight.bold,
                              color: _navy,
                            ),
                          ),
                          if (subParts.isNotEmpty)
                            pw.Text(
                              subParts,
                              style: pw.TextStyle(fontSize: 7.8, color: _muted),
                            ),
                        ],
                      ),
                    ),
                    pw.SizedBox(
                      width: 48,
                      child: pw.Center(
                        child: pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                          decoration: pw.BoxDecoration(
                            color: _emeraldSoft,
                            border: pw.Border.all(color: _emeraldBorder, width: 0.8),
                            borderRadius: pw.BorderRadius.circular(5),
                          ),
                          child: pw.Text(
                            formatQty(asDouble(item['quantity'])),
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                              color: _emerald,
                            ),
                          ),
                        ),
                      ),
                    ),
                    pw.SizedBox(
                      width: 78,
                      child: pw.Text(
                        _plainMoney(asDouble(item['unit_price'])),
                        textAlign: pw.TextAlign.right,
                        style: const pw.TextStyle(fontSize: 9.2),
                      ),
                    ),
                    pw.SizedBox(
                      width: 46,
                      child: pw.Text(
                        '${formatQty(asDouble(item['discount_percentage']))}%',
                        textAlign: pw.TextAlign.right,
                        style: const pw.TextStyle(fontSize: 9.2),
                      ),
                    ),
                    pw.SizedBox(
                      width: 84,
                      child: pw.Text(
                        _plainMoney(asDouble(item['line_total'])),
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: _navy,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        );

    pw.Widget buildSummary() => pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              flex: 5,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (asString(order['notes']).isNotEmpty) ...[
                    pw.Container(
                      padding: const pw.EdgeInsets.all(8),
                      decoration: pw.BoxDecoration(
                        color: _cardTint,
                        border: pw.Border.all(color: _lineGrey),
                        borderRadius: pw.BorderRadius.circular(6),
                      ),
                      child: pw.Text(
                        'Notes: ${asString(order['notes'])}',
                        style: pw.TextStyle(fontSize: 8.8, color: _slate),
                      ),
                    ),
                    pw.SizedBox(height: 6),
                  ],
                  pw.Text(
                    'Please inspect all delivered items upon receipt before signing or confirming delivery OTP.',
                    style: pw.TextStyle(fontSize: 8.5, color: _muted),
                  ),
                ],
              ),
            ),
            pw.SizedBox(width: 24),
            pw.Expanded(
              flex: 4,
              child: pw.Column(
                children: [
                  _pdfTotalRow('Total Units', formatQty(totalUnits), 9.5, divider: true),
                  _pdfTotalRow('Subtotal', formatLkr(subtotal), 9.5, divider: true),
                  if (discountTotal > 0)
                    _pdfTotalRow(
                      'Wholesale Discount',
                      '- ${formatLkr(discountTotal)}',
                      9.5,
                      valueColor: _emerald,
                      divider: true,
                    ),
                  pw.SizedBox(height: 6),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                    decoration: pw.BoxDecoration(
                      color: _navy,
                      borderRadius: pw.BorderRadius.circular(7),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          'Total Payable',
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                          ),
                        ),
                        pw.Text(
                          formatLkr(grandTotal),
                          style: pw.TextStyle(
                            fontSize: 12.5,
                            fontWeight: pw.FontWeight.bold,
                            color: _honey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

    pw.Widget buildSignaturesAndFooter() => pw.Column(
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _signatureBox('Prepared By (Warehouse)'),
                pw.SizedBox(width: 20),
                _signatureBox('Delivered By (Sales Rep / Driver)'),
                pw.SizedBox(width: 20),
                _signatureBox('Received By (Shop Owner & Stamp)'),
              ],
            ),
            pw.SizedBox(height: 18),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: pw.BoxDecoration(
                color: _cardTint,
                border: pw.Border(top: pw.BorderSide(color: _border)),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  if (beeLogo != null) pw.Image(beeLogo, height: 17) else pw.Text('Bee2Bix'),
                  pw.Text(
                    '© ${DateTime.now().year} Bee2Bix. All rights reserved.',
                    style: pw.TextStyle(fontSize: 8.5, color: _muted),
                  ),
                ],
              ),
            ),
          ],
        );

    if (useSinglePage) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(26, 20, 26, 18),
          build: (ctx) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              buildHeader(),
              buildParties(),
              pw.SizedBox(height: 4),
              buildItemsTable(),
              pw.SizedBox(height: 16),
              buildSummary(),
              pw.Spacer(),
              buildSignaturesAndFooter(),
            ],
          ),
        ),
      );
    } else {
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(26, 20, 26, 18),
          footer: (ctx) => pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: pw.BoxDecoration(
              color: _cardTint,
              border: pw.Border(top: pw.BorderSide(color: _border)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                if (beeLogo != null) pw.Image(beeLogo, height: 16) else pw.Text('Bee2Bix'),
                pw.Text(
                  '© ${DateTime.now().year} Bee2Bix. All rights reserved. • Page ${ctx.pageNumber}/${ctx.pagesCount}',
                  style: pw.TextStyle(fontSize: 8.5, color: _muted),
                ),
              ],
            ),
          ),
          build: (ctx) => [
            buildHeader(),
            buildParties(),
            pw.SizedBox(height: 4),
            buildItemsTable(),
            pw.SizedBox(height: 16),
            buildSummary(),
            pw.SizedBox(height: 40),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _signatureBox('Prepared By (Warehouse)'),
                pw.SizedBox(width: 20),
                _signatureBox('Delivered By (Sales Rep / Driver)'),
                pw.SizedBox(width: 20),
                _signatureBox('Received By (Shop Owner & Stamp)'),
              ],
            ),
          ],
        ),
      );
    }

    return doc.save();
  }

  static pw.Widget _pdfTotalRow(
    String label,
    String value,
    double fontSize, {
    PdfColor? valueColor,
    PdfColor? labelColor,
    bool boldLabel = false,
    bool divider = false,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      decoration: divider
          ? pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _lineGrey, width: 0.6)))
          : null,
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: fontSize,
              fontWeight: boldLabel ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: labelColor ?? _muted,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: fontSize,
              fontWeight: pw.FontWeight.bold,
              color: valueColor ?? _navy,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _signatureBox(String caption) {
    return pw.Expanded(
      child: pw.Column(
        children: [
          pw.Divider(color: _muted, thickness: 0.8),
          pw.SizedBox(height: 3),
          pw.Text(
            caption,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(fontSize: 8.5, color: _muted),
          ),
        ],
      ),
    );
  }
}
