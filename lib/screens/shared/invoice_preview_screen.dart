import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../core/api/bee2bix_api.dart';
import '../../core/theme/bee2bix_theme.dart';
import '../../core/utils/bee2bix_pdf.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/bee2bix_widgets.dart';

class InvoicePreviewScreen extends StatefulWidget {
  const InvoicePreviewScreen({
    super.key,
    required this.order,
    required this.shopName,
    this.shopOwnerName,
    this.shopPhone,
    this.shopEmail,
    this.shopLocation,
  });

  final Map<String, dynamic> order;
  final String shopName;
  final String? shopOwnerName;
  final String? shopPhone;
  final String? shopEmail;
  final String? shopLocation;

  @override
  State<InvoicePreviewScreen> createState() => _InvoicePreviewScreenState();
}

class _InvoicePreviewScreenState extends State<InvoicePreviewScreen> {
  bool _printing = false;
  late Map<String, dynamic> _order;

  @override
  void initState() {
    super.initState();
    _order = Map<String, dynamic>.from(widget.order);
    _enrichDistributorMetadataIfNeeded();
  }

  /// Automatically enriches distributor industry/address/contact/email from
  /// connected distributors when not already embedded in the order payload.
  Future<void> _enrichDistributorMetadataIfNeeded() async {
    if (asString(_order['distributor_address']).isNotEmpty &&
        asString(_order['distributor_contact']).isNotEmpty) {
      return;
    }
    final distId = asInt(_order['distributor_id']);
    if (distId <= 0) return;

    try {
      final overview = await Bee2BixApi.instance.shopOverview();
      final match = asMapList(overview['distributors'])
          .where((d) => asInt(d['distributor_id']) == distId)
          .firstOrNull;
      if (match != null && mounted) {
        setState(() {
          _order = {
            ..._order,
            if (asString(_order['distributor_logo']).isEmpty)
              'distributor_logo': match['business_logo'],
            if (asString(_order['distributor_industry']).isEmpty)
              'distributor_industry': match['industry'],
            if (asString(_order['distributor_address']).isEmpty)
              'distributor_address': match['location_address'],
            if (asString(_order['distributor_contact']).isEmpty)
              'distributor_contact': match['business_contact'],
            if (asString(_order['distributor_email']).isEmpty)
              'distributor_email': match['business_email'],
          };
        });
      }
    } catch (_) {}
  }

  Future<void> _printInvoicePdf() async {
    setState(() => _printing = true);
    try {
      final code = asString(_order['invoice_number']).isNotEmpty
          ? asString(_order['invoice_number'])
          : asString(_order['order_number'], 'Bee2Bix-Invoice');
      await Printing.layoutPdf(
        name: '$code.pdf',
        onLayout: (_) => Bee2BixPdfGenerator.buildWholesaleInvoicePdf(
          _order,
          shopName: widget.shopName,
          shopOwnerName: widget.shopOwnerName,
          shopPhone: widget.shopPhone,
          shopEmail: widget.shopEmail,
          shopLocation: widget.shopLocation,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      showBeeSnack(context, 'Could not generate PDF: $e', isError: true);
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    final invoiceNo = asString(o['invoice_number']).isNotEmpty
        ? asString(o['invoice_number'])
        : 'DRAFT INVOICE';
    final orderNo = asString(o['order_number']);
    final distName = asString(o['distributor_name'], 'Wholesale Distributor');
    final distIndustry = asString(o['distributor_industry']);
    final distAddress = asString(o['distributor_address']);
    final distContactLine = [
      if (asString(o['distributor_contact']).isNotEmpty) 'Tel: ${asString(o['distributor_contact'])}',
      if (asString(o['distributor_email']).isNotEmpty) asString(o['distributor_email']),
    ].join(' • ');
    final shopContactLine = [
      if (widget.shopPhone != null && widget.shopPhone!.trim().isNotEmpty)
        'Tel: ${widget.shopPhone!.trim()}',
      if (widget.shopEmail != null && widget.shopEmail!.trim().isNotEmpty)
        widget.shopEmail!.trim(),
    ].join(' • ');

    final items = asMapList(o['items']);
    final totalUnits = items.fold<double>(0, (s, i) => s + asDouble(i['quantity']));
    final subtotal = asDouble(o['subtotal'], asDouble(o['total_amount']));
    final discountTotal = asDouble(o['discount_total']);
    final totalAmount = asDouble(o['total_amount']);
    final otp = asString(o['delivery_otp']);
    final salesRep = asString(o['sales_rep_name']);
    final salesRepPhone = asString(o['sales_rep_phone']);

    return Scaffold(
      appBar: AppBar(title: Text('Invoice $invoiceNo')),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: const BoxDecoration(
            color: BeeColors.white,
            border: Border(top: BorderSide(color: BeeColors.border)),
          ),
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _printing ? null : _printInvoicePdf,
              icon: _printing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: BeeColors.honey),
                    )
                  : const Icon(Icons.print_rounded, color: BeeColors.honey, size: 20),
              label: Text(_printing ? 'Generating PDF Invoice...' : 'Print / Save PDF Invoice'),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            decoration: BoxDecoration(
              color: BeeColors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: BeeColors.border),
              boxShadow: [
                BoxShadow(
                  color: BeeColors.navy.withValues(alpha: 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
                  child: Column(
                    children: [
                      Container(height: 6, color: BeeColors.navy),
                      Container(height: 3, color: BeeColors.honey),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header: Distributor Logo + Details & Invoice Badge
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: BeeColors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: BeeColors.border),
                            ),
                            child: BeeNetworkAvatar(
                              imageUrl: o['distributor_logo']?.toString(),
                              fallbackText: distName,
                              size: 50,
                              radius: 9,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: BeeColors.honey,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'WHOLESALE DELIVERY INVOICE',
                                    style: BeeTypography.heading(
                                      size: 9.5,
                                      color: BeeColors.navyDark,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(distName, style: BeeTypography.heading(size: 18)),
                                if (distIndustry.isNotEmpty)
                                  Text(
                                    distIndustry,
                                    style: BeeTypography.body(
                                      size: 11,
                                      weight: FontWeight.w600,
                                      color: BeeColors.honeyDark,
                                    ),
                                  ),
                                if (distAddress.isNotEmpty)
                                  Text(
                                    distAddress,
                                    style: BeeTypography.body(size: 11, color: BeeColors.textSecondary),
                                  ),
                                if (distContactLine.isNotEmpty)
                                  Text(
                                    distContactLine,
                                    style: BeeTypography.body(size: 11, color: BeeColors.textSecondary),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(invoiceNo, style: BeeTypography.heading(size: 15)),
                          Text(
                            'Order: $orderNo',
                            style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Parties & Payment Details Box
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: BeeColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: BeeColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'BILL & DELIVER TO (RETAIL SHOP)',
                                  style: BeeTypography.heading(size: 9.5, color: BeeColors.textMuted),
                                ),
                                StatusBadge(status: asString(o['payment_status'], 'unpaid')),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(widget.shopName, style: BeeTypography.heading(size: 14.5)),
                            if (widget.shopOwnerName != null && widget.shopOwnerName!.isNotEmpty)
                              Text(
                                'Owner: ${widget.shopOwnerName}',
                                style: BeeTypography.body(size: 12, weight: FontWeight.w600),
                              ),
                            if (widget.shopLocation != null && widget.shopLocation!.isNotEmpty)
                              Text(
                                widget.shopLocation!,
                                style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                              ),
                            if (shopContactLine.isNotEmpty)
                              Text(
                                shopContactLine,
                                style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                              ),
                            const Divider(height: 16),
                            Wrap(
                              spacing: 14,
                              runSpacing: 6,
                              children: [
                                Text(
                                  'Method: ${asString(o['payment_method']) == 'credit' ? 'Credit Account' : 'Cash on Delivery (COD)'}',
                                  style: BeeTypography.body(size: 11.5, weight: FontWeight.w600),
                                ),
                                Text(
                                  'Status: ${humanizeStatus(asString(o['status']))}',
                                  style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                                ),
                                if (salesRep.isNotEmpty)
                                  Text(
                                    'Driver: $salesRep${salesRepPhone.isNotEmpty ? ' ($salesRepPhone)' : ''}',
                                    style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                                  ),
                                if (otp.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: BeeColors.honeySoft,
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      'OTP: $otp',
                                      style: BeeTypography.heading(size: 11.5, color: BeeColors.amber),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Items Table
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: BeeColors.navy,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 5,
                              child: Text('PRODUCT DESCRIPTION', style: BeeTypography.heading(size: 10, color: Colors.white)),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                'QTY',
                                textAlign: TextAlign.center,
                                style: BeeTypography.heading(size: 10, color: Colors.white),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                'LINE TOTAL',
                                textAlign: TextAlign.right,
                                style: BeeTypography.heading(size: 10, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (items.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Text(
                            'Line item breakdown available on full order record.',
                            style: BeeTypography.body(size: 12, color: BeeColors.textMuted),
                          ),
                        )
                      else
                        ...items.map((item) => Container(
                              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                              decoration: const BoxDecoration(
                                border: Border(bottom: BorderSide(color: BeeColors.lightGrey)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          asString(item['product_name']),
                                          style: BeeTypography.body(size: 12.5, weight: FontWeight.w600),
                                        ),
                                        Text(
                                          '${formatLkr(asDouble(item['unit_price']))} / unit${asDouble(item['discount_percentage']) > 0 ? ' (-${formatQty(asDouble(item['discount_percentage']))}%)' : ''}',
                                          style: BeeTypography.body(size: 11, color: BeeColors.textMuted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Center(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: BeeColors.emeraldSoft,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: BeeColors.emerald.withValues(alpha: 0.35),
                                          ),
                                        ),
                                        child: Text(
                                          formatQty(asDouble(item['quantity'])),
                                          style: BeeTypography.heading(size: 12, color: BeeColors.emerald),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      formatLkr(asDouble(item['line_total'])),
                                      textAlign: TextAlign.right,
                                      style: BeeTypography.heading(size: 12.5),
                                    ),
                                  ),
                                ],
                              ),
                            )),

                      const SizedBox(height: 14),
                      if (totalUnits > 0) _InvRow('Total Units', formatQty(totalUnits)),
                      _InvRow('Subtotal', formatLkr(subtotal)),
                      if (discountTotal > 0)
                        _InvRow('Wholesale Discount', '- ${formatLkr(discountTotal)}', color: BeeColors.emerald),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: BeeColors.navy,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Total Payable', style: BeeTypography.heading(size: 14, color: Colors.white)),
                            Text(formatLkr(totalAmount), style: BeeTypography.heading(size: 17, color: BeeColors.honey)),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Image.asset('assets/images/bee2bix-logo.png', height: 22),
                          Text(
                            '© ${DateTime.now().year} Bee2Bix. All rights reserved.',
                            style: BeeTypography.body(size: 10.5, color: BeeColors.textMuted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InvRow extends StatelessWidget {
  const _InvRow(this.label, this.value, {this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: BeeTypography.body(size: 12.5, color: BeeColors.textSecondary)),
          Text(value, style: BeeTypography.heading(size: 13, color: color ?? BeeColors.navy)),
        ],
      ),
    );
  }
}
