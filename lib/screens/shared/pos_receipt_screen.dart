import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../core/theme/bee2bix_theme.dart';
import '../../core/utils/bee2bix_pdf.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/bee2bix_widgets.dart';

class PosReceiptScreen extends StatefulWidget {
  const PosReceiptScreen({
    super.key,
    required this.sale,
    required this.shopName,
    this.shopLogoUrl,
    this.shopPhone,
    this.shopEmail,
    this.shopLocation,
    this.onVoidRequested,
  });

  final Map<String, dynamic> sale;
  final String shopName;
  final String? shopLogoUrl;
  final String? shopPhone;
  final String? shopEmail;
  final String? shopLocation;
  final VoidCallback? onVoidRequested;

  @override
  State<PosReceiptScreen> createState() => _PosReceiptScreenState();
}

class _PosReceiptScreenState extends State<PosReceiptScreen> {
  bool _thermal80mm = true;
  bool _printing = false;

  Future<void> _printOrSavePdf() async {
    setState(() => _printing = true);
    try {
      final billNo = asString(widget.sale['bill_number'], 'POS-Receipt');
      await Printing.layoutPdf(
        name: '$billNo-${_thermal80mm ? '80mm' : 'A4'}.pdf',
        onLayout: (_) => Bee2BixPdfGenerator.buildPosReceiptPdf(
          widget.sale,
          shopName: widget.shopName,
          shopLogoUrl: widget.shopLogoUrl,
          shopPhone: widget.shopPhone,
          shopEmail: widget.shopEmail,
          shopLocation: widget.shopLocation,
          thermal80mm: _thermal80mm,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      showBeeSnack(context, 'Print failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sale = widget.sale;
    final billNo = asString(sale['bill_number'], 'POS Bill');
    final items = asMapList(sale['items']);
    final status = asString(sale['status'], 'completed');
    final isCompleted = status == 'completed';
    final subtotal = asDouble(sale['subtotal'], asDouble(sale['total_amount']));
    final discount = asDouble(sale['discount_amount']);
    final total = asDouble(sale['total_amount']);
    final tendered = asDouble(sale['amount_tendered']);
    final change = asDouble(sale['change_amount']);
    final customerName = asString(sale['customer_name']).isNotEmpty
        ? asString(sale['customer_name'])
        : 'Walk-in Customer';
    final payMethod = asString(sale['payment_method'], 'cash').replaceAll('_', ' ').toUpperCase();

    final contactLine = [
      if (widget.shopPhone != null && widget.shopPhone!.trim().isNotEmpty)
        'Tel: ${widget.shopPhone!.trim()}',
      if (widget.shopEmail != null && widget.shopEmail!.trim().isNotEmpty)
        widget.shopEmail!.trim(),
    ].join(' • ');

    return Scaffold(
      appBar: AppBar(
        title: Text(billNo),
        actions: [
          if (isCompleted && widget.onVoidRequested != null)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                widget.onVoidRequested?.call();
              },
              child: const Text('Void', style: TextStyle(color: BeeColors.rose)),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: const BoxDecoration(
            color: BeeColors.white,
            border: Border(top: BorderSide(color: BeeColors.border)),
          ),
          child: Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: BeeColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: BeeColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _FormatPill(
                      label: '80mm',
                      selected: _thermal80mm,
                      onTap: () => setState(() => _thermal80mm = true),
                    ),
                    _FormatPill(
                      label: 'A4',
                      selected: !_thermal80mm,
                      onTap: () => setState(() => _thermal80mm = false),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _printing ? null : _printOrSavePdf,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: BeeColors.navy,
                      foregroundColor: Colors.white,
                    ),
                    icon: _printing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: BeeColors.honey,
                            ),
                          )
                        : const Icon(Icons.print_rounded, color: BeeColors.honey, size: 19),
                    label: Text(_printing ? 'Preparing PDF...' : 'Print / Save PDF'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                decoration: BoxDecoration(
                  color: BeeColors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: BeeColors.border),
                  boxShadow: [
                    BoxShadow(
                      color: BeeColors.navy.withValues(alpha: 0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Navy -> Honey -> Navy Gradient Accent matching Web
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
                      child: Container(
                        height: 5,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [BeeColors.navy, BeeColors.honey, BeeColors.navy],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Centered Shop Logo + Name + Address + Contact
                          if (widget.shopLogoUrl != null && widget.shopLogoUrl!.isNotEmpty) ...[
                            Center(
                              child: BeeNetworkAvatar(
                                imageUrl: widget.shopLogoUrl,
                                fallbackText: widget.shopName,
                                size: 48,
                                radius: 10,
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          Text(
                            widget.shopName.isEmpty ? 'Bee2Bix Retail Shop' : widget.shopName,
                            textAlign: TextAlign.center,
                            style: BeeTypography.heading(size: 20),
                          ),
                          if (widget.shopLocation != null && widget.shopLocation!.isNotEmpty)
                            Text(
                              widget.shopLocation!,
                              textAlign: TextAlign.center,
                              style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                            ),
                          if (contactLine.isNotEmpty)
                            Text(
                              contactLine,
                              textAlign: TextAlign.center,
                              style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                            ),
                          if (status != 'completed') ...[
                            const SizedBox(height: 6),
                            Center(child: StatusBadge(status: status)),
                          ],
                          const Divider(height: 22),

                          // 2-Column Meta Grid matching Web
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text.rich(
                                      TextSpan(
                                        style: BeeTypography.body(size: 11.5, color: BeeColors.textMuted),
                                        children: [
                                          const TextSpan(text: 'Bill No: '),
                                          TextSpan(
                                            text: billNo,
                                            style: BeeTypography.heading(size: 12, color: BeeColors.navy),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text.rich(
                                      TextSpan(
                                        style: BeeTypography.body(size: 11.5, color: BeeColors.textMuted),
                                        children: [
                                          const TextSpan(text: 'Customer: '),
                                          TextSpan(
                                            text: customerName,
                                            style: BeeTypography.body(
                                              size: 11.5,
                                              weight: FontWeight.w700,
                                              color: BeeColors.navy,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text.rich(
                                      textAlign: TextAlign.right,
                                      TextSpan(
                                        style: BeeTypography.body(size: 11.5, color: BeeColors.textMuted),
                                        children: [
                                          const TextSpan(text: 'Date: '),
                                          TextSpan(
                                            text: asString(sale['sold_at_human']),
                                            style: BeeTypography.body(
                                              size: 11.5,
                                              weight: FontWeight.w700,
                                              color: BeeColors.navy,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text.rich(
                                      textAlign: TextAlign.right,
                                      TextSpan(
                                        style: BeeTypography.body(size: 11.5, color: BeeColors.textMuted),
                                        children: [
                                          const TextSpan(text: 'Payment: '),
                                          TextSpan(
                                            text: payMethod,
                                            style: BeeTypography.heading(size: 12, color: BeeColors.navy),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 22),

                          // Clean Light-Grey 4-Column Items Table Header (matching Web!)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                            decoration: BoxDecoration(
                              color: BeeColors.surface,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: Text('ITEM', style: BeeTypography.heading(size: 10.5)),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text('QTY', textAlign: TextAlign.right, style: BeeTypography.heading(size: 10.5)),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text('PRICE', textAlign: TextAlign.right, style: BeeTypography.heading(size: 10.5)),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Text('TOTAL', textAlign: TextAlign.right, style: BeeTypography.heading(size: 10.5)),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),

                          // Numbered Line Items
                          ...List.generate(items.length, (idx) {
                            final item = items[idx];
                            final qty = asDouble(item['quantity']);
                            final unit = asString(item['unit_label'], 'Unit');
                            final price = asDouble(item['unit_price']);
                            final disc = asDouble(item['discount_amount']);
                            final code = asString(item['product_code']);
                            final qtyText = unit.toLowerCase() == 'unit'
                                ? formatQty(qty)
                                : '${formatQty(qty)} $unit';

                            return Container(
                              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                              decoration: const BoxDecoration(
                                border: Border(bottom: BorderSide(color: BeeColors.lightGrey)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${idx + 1}. ${asString(item['product_name'])}',
                                          style: BeeTypography.body(size: 12.5, weight: FontWeight.w700),
                                        ),
                                        if (code.isNotEmpty)
                                          Text(
                                            'Code: $code',
                                            style: BeeTypography.body(size: 10.5, color: BeeColors.textMuted),
                                          ),
                                        if (disc > 0)
                                          Text(
                                            'Disc: -${formatLkr(disc)}',
                                            style: BeeTypography.body(size: 10.5, color: BeeColors.emerald),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      qtyText,
                                      textAlign: TextAlign.right,
                                      style: BeeTypography.body(size: 12),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      formatLkr(price).replaceFirst('LKR ', ''),
                                      textAlign: TextAlign.right,
                                      style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      formatLkr(asDouble(item['line_total'])).replaceFirst('LKR ', ''),
                                      textAlign: TextAlign.right,
                                      style: BeeTypography.heading(size: 12.5),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),

                          const SizedBox(height: 12),
                          _ReceiptSummaryRow(
                            'Subtotal (${items.length} ${items.length == 1 ? 'item' : 'items'})',
                            formatLkr(subtotal),
                          ),
                          if (discount > 0)
                            _ReceiptSummaryRow('Discount', '- ${formatLkr(discount)}', color: BeeColors.emerald),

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
                                Text('GRAND TOTAL', style: BeeTypography.heading(size: 14, color: Colors.white)),
                                Text(formatLkr(total), style: BeeTypography.heading(size: 17, color: BeeColors.honey)),
                              ],
                            ),
                          ),
                          if (tendered > 0) ...[
                            const SizedBox(height: 8),
                            _ReceiptSummaryRow('Cash Tendered', formatLkr(tendered)),
                            _ReceiptSummaryRow('Balance / Change', formatLkr(change), boldLabel: true),
                          ],

                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                            decoration: BoxDecoration(
                              color: BeeColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: BeeColors.border),
                            ),
                            child: Column(
                              children: [
                                const Icon(Icons.view_week_rounded, size: 30, color: BeeColors.navy),
                                const SizedBox(height: 4),
                                Text(
                                  billNo,
                                  style: BeeTypography.heading(size: 13.5, letterSpacing: 1.8),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Scan this barcode to verify bill or process returns',
                                  textAlign: TextAlign.center,
                                  style: BeeTypography.body(size: 10.5, color: BeeColors.textMuted),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),
                          const Divider(),
                          const SizedBox(height: 4),
                          Text(
                            'Thank you for shopping with us!',
                            textAlign: TextAlign.center,
                            style: BeeTypography.heading(size: 13),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Image.asset('assets/images/bee2bix-logo.png', height: 18),
                              const SizedBox(width: 8),
                              Text(
                                '© ${DateTime.now().year} Bee2Bix. All rights reserved.',
                                style: BeeTypography.body(size: 11, color: BeeColors.textMuted),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormatPill extends StatelessWidget {
  const _FormatPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? BeeColors.navy : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: BeeTypography.heading(
            size: 12,
            color: selected ? BeeColors.honey : BeeColors.navy,
          ),
        ),
      ),
    );
  }
}

class _ReceiptSummaryRow extends StatelessWidget {
  const _ReceiptSummaryRow(this.label, this.value, {this.color, this.boldLabel = false});

  final String label;
  final String value;
  final Color? color;
  final bool boldLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: BeeTypography.body(
              size: 12.5,
              weight: boldLabel ? FontWeight.w700 : FontWeight.w400,
              color: boldLabel ? BeeColors.navy : BeeColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: BeeTypography.heading(size: 13, color: color ?? BeeColors.navy),
          ),
        ],
      ),
    );
  }
}
