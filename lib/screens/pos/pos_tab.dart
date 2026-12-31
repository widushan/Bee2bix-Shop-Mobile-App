import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api/bee2bix_api.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/theme/bee2bix_theme.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/barcode_scanner_sheet.dart';
import '../../widgets/bee2bix_widgets.dart';
import '../shared/pos_receipt_screen.dart';

class _PosCartLine {
  _PosCartLine({
    required this.product,
    required this.soldAsSubUnit,
    this.soldAsPack = false,
    required this.quantity,
    required this.unitPrice,
    required this.discountPerUnit,
  });

  final Map<String, dynamic> product;
  final bool soldAsSubUnit;
  final bool soldAsPack;
  double quantity;
  double unitPrice;
  double discountPerUnit;

  String get key => '${asInt(product['id'])}_${soldAsPack ? 'pack' : (soldAsSubUnit ? 'sub' : 'base')}';
  String get unitLabel => soldAsPack
      ? asString(product['pack_name'], 'Box')
      : (soldAsSubUnit
          ? asString(product['sub_unit_name'], 'Sub')
          : asString(product['base_unit_label'], 'Unit'));

  String get _unitLower => unitLabel.trim().toLowerCase();
  bool get isKgUnit => !soldAsSubUnit && !soldAsPack && _unitLower == 'kg';
  bool get isLitreUnit =>
      !soldAsSubUnit && !soldAsPack && (_unitLower == 'l' || _unitLower == 'ltr' || _unitLower == 'litre');
  bool get isFractionalUnit => isKgUnit || isLitreUnit;
  double get stepSize => isFractionalUnit ? 0.25 : 1.0;
  double get minQty => isFractionalUnit ? 0.05 : 1.0;

  List<({String label, double qty})> get quickPresets {
    if (isKgUnit) {
      return const [
        (label: '100g', qty: 0.1),
        (label: '250g', qty: 0.25),
        (label: '500g', qty: 0.5),
        (label: '1kg', qty: 1.0),
        (label: '2kg', qty: 2.0),
      ];
    }
    if (isLitreUnit) {
      return const [
        (label: '100ml', qty: 0.1),
        (label: '250ml', qty: 0.25),
        (label: '500ml', qty: 0.5),
        (label: '1L', qty: 1.0),
        (label: '2L', qty: 2.0),
      ];
    }
    return const [];
  }

  double get lineDiscount => discountPerUnit * quantity;
  double get lineTotal => ((unitPrice - discountPerUnit) * quantity).clamp(0, double.infinity);
}

class PosTab extends StatefulWidget {
  const PosTab({
    super.key,
    required this.authController,
    required this.onSaleCompleted,
  });

  final AuthController authController;
  final VoidCallback onSaleCompleted;

  @override
  State<PosTab> createState() => PosTabState();
}

class PosTabState extends State<PosTab> {
  int _mode = 0; // 0 = Billing, 1 = Sales History & Lookup
  bool _loading = true;
  String? _error;

  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _sales = [];
  Map<String, dynamic> _salesSummary = {};
  String _search = '';
  final _searchCtrl = TextEditingController();
  final _billLookupCtrl = TextEditingController();
  Timer? _autoScanTimer;
  String _lastScannedCode = '';
  DateTime? _lastScannedAt;

  final Map<String, _PosCartLine> _billLines = {};

  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void dispose() {
    _autoScanTimer?.cancel();
    _searchCtrl.dispose();
    _billLookupCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    setState(() => _search = raw);
    _autoScanTimer?.cancel();

    final cleaned = cleanBarcode(raw);
    if (cleaned.length < 6) return;

    // Support No-Enter Bluetooth/USB-OTG barcode scanners: if cleaned input matches
    // an exact product barcode (handles spaces, AIM prefix, GS1-128, UPC-A/EAN-13),
    // auto-add to bill after a brief 180ms settle pause.
    final exactMatch = _products
        .where((p) => matchesBarcode(asString(p['barcode']), cleaned))
        .firstOrNull;
    if (exactMatch == null) return;

    _autoScanTimer = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      _quickAddByScanOrEnter(raw, allowSinglePartial: false);
    });
  }

  void _quickAddByScanOrEnter(String rawQuery, {bool allowSinglePartial = true}) {
    _autoScanTimer?.cancel();
    final cleaned = cleanBarcode(rawQuery);
    if (cleaned.isEmpty) return;

    final now = DateTime.now();
    // Guard against hardware scanner double-firing the exact same barcode within 450ms
    if (_lastScannedCode == cleaned.toLowerCase() &&
        _lastScannedAt != null &&
        now.difference(_lastScannedAt!).inMilliseconds < 450) {
      _searchCtrl.clear();
      setState(() => _search = '');
      return;
    }

    final q = cleaned.toLowerCase();

    Map<String, dynamic>? match = _products.where((p) {
      final code = asString(p['product_code']).trim().toLowerCase();
      return matchesBarcode(asString(p['barcode']), cleaned) ||
          (code.isNotEmpty && code == q);
    }).firstOrNull;

    if (match == null && allowSinglePartial) {
      final rawLower = rawQuery.trim().toLowerCase();
      final partial = _products.where((p) {
        return [
          asString(p['name']),
          asString(p['product_code']),
          asString(p['barcode']),
        ].join(' ').toLowerCase().contains(rawLower);
      }).toList();
      if (partial.length == 1) {
        match = partial.first;
      }
    }

    if (match == null) {
      if (allowSinglePartial) {
        showBeeSnack(context, 'No exact product found for "$cleaned".', isError: true);
      }
      return;
    }

    if (asDouble(match['stock_quantity']) <= 0) {
      showBeeSnack(context, '${asString(match['name'])} is out of stock.', isError: true);
      return;
    }

    _lastScannedCode = q;
    _lastScannedAt = now;
    _addToBill(match, subUnit: false);
    HapticFeedback.lightImpact();
    _searchCtrl.clear();
    setState(() => _search = '');
    showBeeSnack(context, 'Added ${asString(match['name'])} to bill!');
  }

  Future<void> _scanProductBarcode() async {
    final scanned = await openCameraBarcodeScanner(
      context,
      title: 'Scan Product Barcode',
    );
    if (!mounted || scanned == null || scanned.trim().isEmpty) return;
    _quickAddByScanOrEnter(scanned);
  }

  Future<void> _scanBillBarcode() async {
    final scanned = await openCameraBarcodeScanner(
      context,
      title: 'Scan POS Bill Barcode',
    );
    if (!mounted || scanned == null || scanned.trim().isEmpty) return;
    _billLookupCtrl.text = cleanBarcode(scanned);
    await _lookupBill();
  }

  Future<void> refresh() async {
    if (_products.isEmpty) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait([
        Bee2BixApi.instance.posProducts(),
        Bee2BixApi.instance.posSales(),
      ]);
      if (!mounted) return;
      setState(() {
        _products = asMapList(results[0]['products']);
        _sales = asMapList(results[1]['sales']);
        _salesSummary = asMap(results[1]['summary']);
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  void _addToBill(
    Map<String, dynamic> product, {
    required bool subUnit,
    bool packSale = false,
  }) {
    final pid = asInt(product['id']);
    final key = '${pid}_${packSale ? 'pack' : (subUnit ? 'sub' : 'base')}';
    final existing = _billLines[key];

    if (existing != null) {
      setState(() => existing.quantity += 1);
      return;
    }

    final basePrice = asDouble(product['retail_price']) > 0
        ? asDouble(product['retail_price'])
        : asDouble(product['last_buying_cost']);
    final packUnits = asDouble(product['units_per_pack'], 1) > 1
        ? asDouble(product['units_per_pack'], 1)
        : 1.0;

    final price = packSale
        ? (asDouble(product['pack_retail_price']) > 0
            ? asDouble(product['pack_retail_price'])
            : double.parse((basePrice * packUnits).toStringAsFixed(2)))
        : (subUnit ? asDouble(product['sub_unit_retail_price']) : basePrice);
    final disc = packSale
        ? asDouble(product['pack_discount'])
        : (subUnit ? asDouble(product['sub_unit_discount']) : asDouble(product['discount_per_item']));

    setState(() {
      _billLines[key] = _PosCartLine(
        product: product,
        soldAsSubUnit: subUnit && !packSale,
        soldAsPack: packSale,
        quantity: 1,
        unitPrice: price,
        discountPerUnit: disc,
      );
    });
  }

  void _openCheckoutSheet() {
    if (_billLines.isEmpty) return;

    String paymentMethod = 'cash';
    final customerNameCtrl = TextEditingController();
    final customerPhoneCtrl = TextEditingController();
    final billDiscCtrl = TextEditingController(text: '0');
    final cashTenderedCtrl = TextEditingController();
    final qtyCtrls = <String, TextEditingController>{
      for (final entry in _billLines.entries)
        entry.key: TextEditingController(text: formatQty(entry.value.quantity)),
    };
    bool submitting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeeColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final lines = _billLines.values.toList();
          final linesSubtotal = lines.fold<double>(0, (s, l) => s + l.lineTotal);
          final extraDisc = (double.tryParse(billDiscCtrl.text) ?? 0).clamp(0, linesSubtotal);
          final grandTotal = (linesSubtotal - extraDisc).clamp(0, double.infinity);
          final tendered = double.tryParse(cashTenderedCtrl.text) ?? grandTotal;
          final change = (tendered - grandTotal).clamp(0, double.infinity);

          void setLineQty(_PosCartLine line, double newQty) {
            final clean = double.parse(newQty.clamp(line.minQty, 999999).toStringAsFixed(3));
            line.quantity = clean;
            final ctrl = qtyCtrls[line.key];
            final formatted = formatQty(clean);
            if (ctrl != null && ctrl.text != formatted) {
              ctrl.value = TextEditingValue(
                text: formatted,
                selection: TextSelection.collapsed(offset: formatted.length),
              );
            }
            setState(() {});
            setModalState(() {});
          }

          return DraggableScrollableSheet(
            initialChildSize: 0.85,
            maxChildSize: 0.95,
            minChildSize: 0.55,
            expand: false,
            builder: (_, scrollCtrl) => Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                14,
                18,
                MediaQuery.viewInsetsOf(ctx).bottom + 18,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: BeeColors.border,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Current Customer Bill (${lines.length})',
                          style: BeeTypography.heading(size: 18),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() => _billLines.clear());
                          Navigator.pop(ctx);
                        },
                        child: const Text('Clear', style: TextStyle(color: BeeColors.rose)),
                      ),
                    ],
                  ),
                  const Divider(),
                  Expanded(
                    child: ListView(
                      controller: scrollCtrl,
                      children: [
                        ...lines.map((line) {
                          final qCtrl = qtyCtrls.putIfAbsent(
                            line.key,
                            () => TextEditingController(text: formatQty(line.quantity)),
                          );
                          final presets = line.quickPresets;
                          final shelfStock = asDouble(line.product['stock_quantity']);
                          final shopCode = asString(line.product['product_code']);
                          final shelfText = asBool(line.product['allow_sub_unit_sale']) &&
                                  asString(line.product['stock_breakdown']).isNotEmpty
                              ? asString(line.product['stock_breakdown'])
                              : '${formatQty(shelfStock)} ${asString(line.product['base_unit_label'], 'units')}';

                          return BeeCard(
                            padding: const EdgeInsets.all(12),
                            color: BeeColors.surface,
                            borderRadius: 14,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  asString(line.product['name']),
                                                  style: BeeTypography.heading(size: 13.5),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: line.soldAsSubUnit
                                                      ? BeeColors.honey
                                                      : BeeColors.lightGrey,
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  line.unitLabel.toUpperCase(),
                                                  style: BeeTypography.heading(
                                                    size: 9.5,
                                                    color: BeeColors.navy,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${shopCode.isNotEmpty ? '$shopCode • ' : ''}Shelf: $shelfText',
                                            style: BeeTypography.body(
                                              size: 11,
                                              color: BeeColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 19,
                                        color: BeeColors.rose,
                                      ),
                                      onPressed: () {
                                        setState(() => _billLines.remove(line.key));
                                        setModalState(() {});
                                        if (_billLines.isEmpty) Navigator.pop(ctx);
                                      },
                                    ),
                                  ],
                                ),

                                // Quick Weight / Volume Preset Chips (100g, 250g, 500g, 1kg, 2kg)
                                if (presets.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: presets.map((preset) {
                                      final active = (line.quantity - preset.qty).abs() < 0.001;
                                      return InkWell(
                                        onTap: () => setLineQty(line, preset.qty),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: active ? BeeColors.navy : BeeColors.white,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: active ? BeeColors.navy : BeeColors.border,
                                            ),
                                          ),
                                          child: Text(
                                            preset.label,
                                            style: BeeTypography.heading(
                                              size: 11.5,
                                              color: active ? BeeColors.white : BeeColors.navy,
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],

                                const SizedBox(height: 10),
                                // Row 1: Editable Qty Stepper + Line Total
                                Row(
                                  children: [
                                    Container(
                                      decoration: BoxDecoration(
                                        color: BeeColors.white,
                                        borderRadius: BorderRadius.circular(11),
                                        border: Border.all(color: BeeColors.border),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            visualDensity: VisualDensity.compact,
                                            onPressed: line.quantity > line.minQty
                                                ? () => setLineQty(
                                                      line,
                                                      (line.quantity - line.stepSize)
                                                          .clamp(line.minQty, 999999),
                                                    )
                                                : null,
                                            icon: const Icon(Icons.remove_rounded, size: 18),
                                          ),
                                          SizedBox(
                                            width: 58,
                                            child: TextField(
                                              controller: qCtrl,
                                              textAlign: TextAlign.center,
                                              keyboardType: const TextInputType.numberWithOptions(
                                                decimal: true,
                                              ),
                                              style: BeeTypography.heading(size: 14),
                                              decoration: const InputDecoration(
                                                isDense: true,
                                                border: InputBorder.none,
                                                enabledBorder: InputBorder.none,
                                                focusedBorder: InputBorder.none,
                                                filled: false,
                                                contentPadding: EdgeInsets.symmetric(vertical: 6),
                                              ),
                                              onChanged: (v) {
                                                final parsed = double.tryParse(v);
                                                if (parsed != null && parsed > 0) {
                                                  line.quantity = parsed;
                                                  setState(() {});
                                                  setModalState(() {});
                                                }
                                              },
                                            ),
                                          ),
                                          IconButton(
                                            visualDensity: VisualDensity.compact,
                                            onPressed: () =>
                                                setLineQty(line, line.quantity + line.stepSize),
                                            icon: const Icon(
                                              Icons.add_rounded,
                                              size: 18,
                                              color: BeeColors.navy,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Spacer(),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          'LINE TOTAL',
                                          style: BeeTypography.heading(
                                            size: 9,
                                            color: BeeColors.textMuted,
                                          ),
                                        ),
                                        Text(
                                          formatLkr(line.lineTotal),
                                          style: BeeTypography.heading(
                                            size: 14.5,
                                            color: BeeColors.navy,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 8),
                                // Row 2: Editable Price & Discount per Unit
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        initialValue: formatQty(line.unitPrice),
                                        keyboardType: const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: 'Price / ${line.unitLabel} (LKR)',
                                          isDense: true,
                                          contentPadding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 9,
                                          ),
                                        ),
                                        onChanged: (v) {
                                          line.unitPrice = double.tryParse(v) ?? 0;
                                          setState(() {});
                                          setModalState(() {});
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextFormField(
                                        initialValue: formatQty(line.discountPerUnit),
                                        keyboardType: const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: 'Disc / ${line.unitLabel} (LKR)',
                                          isDense: true,
                                          contentPadding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 9,
                                          ),
                                        ),
                                        onChanged: (v) {
                                          line.discountPerUnit = double.tryParse(v) ?? 0;
                                          setState(() {});
                                          setModalState(() {});
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        }).map((w) => Padding(padding: const EdgeInsets.only(bottom: 10), child: w)),

                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: customerNameCtrl,
                                decoration: InputDecoration(
                                  labelText: paymentMethod == 'credit'
                                      ? 'Customer Name *'
                                      : 'Customer (Optional)',
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: customerPhoneCtrl,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  labelText: 'Phone (Optional)',
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          children: [
                            ('cash', 'Cash'),
                            ('card', 'Card'),
                            ('bank_transfer', 'Bank / QR'),
                            ('credit', 'Credit'),
                          ].map((entry) {
                            final sel = paymentMethod == entry.$1;
                            return ChoiceChip(
                              label: Text(entry.$2),
                              selected: sel,
                              selectedColor: BeeColors.navy,
                              labelStyle: BeeTypography.body(
                                size: 12,
                                weight: FontWeight.w600,
                                color: sel ? Colors.white : BeeColors.navy,
                              ),
                              onSelected: (_) => setModalState(() => paymentMethod = entry.$1),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: billDiscCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                onChanged: (_) => setModalState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Bill Discount (LKR)',
                                  isDense: true,
                                ),
                              ),
                            ),
                            if (paymentMethod == 'cash') ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: cashTenderedCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  onChanged: (_) => setModalState(() {}),
                                  decoration: InputDecoration(
                                    labelText: 'Cash Given (LKR)',
                                    hintText: formatQty(grandTotal),
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (paymentMethod == 'cash') ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ('Exact', grandTotal),
                              ('LKR 500', 500.0),
                              ('LKR 1,000', 1000.0),
                              ('LKR 2,000', 2000.0),
                              ('LKR 5,000', 5000.0),
                            ].map((chip) {
                              return ActionChip(
                                label: Text(
                                  chip.$1,
                                  style: BeeTypography.heading(size: 11, color: BeeColors.navy),
                                ),
                                backgroundColor: BeeColors.surface,
                                side: const BorderSide(color: BeeColors.border),
                                onPressed: () {
                                  cashTenderedCtrl.text = formatQty(chip.$2);
                                  setModalState(() {});
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: BeeColors.navy,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'GRAND TOTAL',
                              style: BeeTypography.heading(size: 11, color: BeeColors.lightGrey),
                            ),
                            if (paymentMethod == 'cash' && change > 0)
                              Text(
                                'Change: ${formatLkr(change)}',
                                style: BeeTypography.body(size: 12, color: BeeColors.honeyLight),
                              ),
                          ],
                        ),
                        Text(
                          formatLkr(grandTotal),
                          style: BeeTypography.heading(size: 20, color: BeeColors.honey),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: submitting
                          ? null
                          : () async {
                              if (paymentMethod == 'credit' && customerNameCtrl.text.trim().isEmpty) {
                                showBeeSnack(
                                  context,
                                  'Enter customer name for Credit bills.',
                                  isError: true,
                                );
                                return;
                              }
                              setModalState(() => submitting = true);
                              try {
                                final payload = {
                                  'customer_name': customerNameCtrl.text.trim(),
                                  'customer_phone': customerPhoneCtrl.text.trim(),
                                  'payment_method': paymentMethod,
                                  'discount_amount': extraDisc,
                                  if (paymentMethod == 'cash') 'amount_tendered': tendered,
                                  'items': lines
                                      .map((l) => {
                                            'shop_product_id': asInt(l.product['id']),
                                            'sold_as_sub_unit': l.soldAsSubUnit,
                                            'sold_as_pack': l.soldAsPack,
                                            'quantity': l.quantity,
                                            'unit_price': l.unitPrice,
                                            'discount_amount': l.lineDiscount,
                                          })
                                      .toList(),
                                };
                                final res = await Bee2BixApi.instance.storePosSale(payload);
                                if (!mounted || !ctx.mounted) return;
                                setState(() => _billLines.clear());
                                Navigator.pop(ctx);
                                showBeeSnack(context, asString(res['message'], 'POS Bill completed!'));
                                _showReceiptDialog(asMap(res['sale']));
                                refresh();
                                widget.onSaleCompleted();
                              } catch (e) {
                                if (!mounted || !ctx.mounted) return;
                                setModalState(() => submitting = false);
                                showBeeSnack(context, e.toString(), isError: true);
                              }
                            },
                      child: submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: BeeColors.honey),
                            )
                          : const Text('Complete Bill & Generate Receipt'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showReceiptDialog(Map<String, dynamic> sale) {
    final user = widget.authController.user;
    final isCompleted = asString(sale['status']) == 'completed';
    final saleId = asInt(sale['id']);
    final billNo = asString(sale['bill_number']);

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PosReceiptScreen(
          sale: sale,
          shopName: user?.displayShopName ?? 'Bee2Bix Retail Shop',
          shopLogoUrl: user?.shopLogoUrl,
          shopPhone: user?.phone,
          shopEmail: user?.email,
          shopLocation: user?.location,
          onVoidRequested: (isCompleted && saleId > 0)
              ? () => _voidSale(saleId, billNo)
              : null,
        ),
      ),
    );
  }

  Future<void> _voidSale(int saleId, String billNo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Void $billNo?'),
        content: const Text('This will void the bill and automatically restock all sold items back to your shelf.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: BeeColors.rose),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Void & Restock'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final res = await Bee2BixApi.instance.voidPosSale(saleId, restock: true);
      if (!mounted) return;
      showBeeSnack(context, asString(res['message'], 'Bill voided!'));
      refresh();
      widget.onSaleCompleted();
    } catch (e) {
      if (!mounted) return;
      showBeeSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _lookupBill() async {
    final code = _billLookupCtrl.text.trim();
    if (code.isEmpty) return;
    try {
      final res = await Bee2BixApi.instance.lookupPosBill(code);
      if (!mounted) return;
      _showReceiptDialog(asMap(res['sale']));
    } catch (e) {
      if (!mounted) return;
      showBeeSnack(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _products.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: BeeColors.navy));
    }
    if (_error != null && _products.isEmpty) {
      return ErrorRetryView(message: _error!, onRetry: refresh);
    }

    final filteredProducts = _products.where((p) {
      if (_search.trim().isEmpty) return true;
      final q = _search.trim().toLowerCase();
      return [
        asString(p['name']),
        asString(p['product_code']),
        asString(p['barcode']),
      ].join(' ').toLowerCase().contains(q);
    }).toList();

    final billTotal = _billLines.values.fold<double>(0, (s, l) => s + l.lineTotal);

    return Stack(
      children: [
        Column(
          children: [
            // Mode Switcher Header
            Container(
              color: BeeColors.white,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _SegmentButton(
                          label: 'POS Billing',
                          icon: Icons.point_of_sale_rounded,
                          active: _mode == 0,
                          onTap: () => setState(() => _mode = 0),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SegmentButton(
                          label: 'Sales & Lookup',
                          icon: Icons.receipt_long_rounded,
                          active: _mode == 1,
                          onTap: () => setState(() => _mode = 1),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_mode == 0)
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            textInputAction: TextInputAction.search,
                            onChanged: _onSearchChanged,
                            onSubmitted: (v) => _quickAddByScanOrEnter(v),
                            decoration: InputDecoration(
                              hintText: 'Scan barcode, SHP code, or search (Enter to add)...',
                              prefixIcon: const Icon(Icons.search_rounded, size: 20),
                              suffixIcon: _search.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close_rounded, size: 18),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() => _search = '');
                                      },
                                    )
                                  : null,
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 46,
                          child: ElevatedButton(
                            onPressed: _scanProductBarcode,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: BeeColors.honey,
                              foregroundColor: BeeColors.navyDark,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Icon(Icons.qr_code_scanner_rounded, size: 22),
                          ),
                        ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _billLookupCtrl,
                            onChanged: (v) {
                              final cleaned = cleanBarcode(v);
                              if (RegExp(r'^POS-\d{6}-\d{4,}$', caseSensitive: false)
                                  .hasMatch(cleaned)) {
                                _billLookupCtrl.text = cleaned;
                                _lookupBill();
                              }
                            },
                            onSubmitted: (v) {
                              _billLookupCtrl.text = cleanBarcode(v);
                              _lookupBill();
                            },
                            decoration: const InputDecoration(
                              hintText: 'Lookup Bill No (e.g. POS-261224-0001)',
                              prefixIcon: Icon(Icons.search_rounded, size: 20),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          height: 46,
                          child: ElevatedButton(
                            onPressed: _scanBillBarcode,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: BeeColors.honey,
                              foregroundColor: BeeColors.navyDark,
                              padding: const EdgeInsets.symmetric(horizontal: 11),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Icon(Icons.qr_code_scanner_rounded, size: 21),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ElevatedButton(
                          onPressed: _lookupBill,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                          ),
                          child: const Text('Find'),
                        ),
                      ],
                    ),
                ],
              ),
            ),

            Expanded(
              child: _mode == 0
                  ? RefreshIndicator(
                      color: BeeColors.navy,
                      onRefresh: refresh,
                      child: filteredProducts.isEmpty
                          ? const EmptyStateView(
                              icon: Icons.point_of_sale_outlined,
                              title: 'No sellable products',
                              subtitle: 'Receive stock from distributors to start POS counter billing.',
                            )
                          : GridView.builder(
                              padding: EdgeInsets.fromLTRB(
                                14,
                                12,
                                14,
                                _billLines.isNotEmpty ? 92 : 24,
                              ),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                mainAxisExtent: 210,
                              ),
                              itemCount: filteredProducts.length,
                              itemBuilder: (context, index) {
                                final p = filteredProducts[index];
                                final pid = asInt(p['id']);
                                final stock = asDouble(p['stock_quantity']);
                                final allowSub = asBool(p['allow_sub_unit_sale']) &&
                                    asString(p['sub_unit_name']).isNotEmpty;
                                final allowPack = !allowSub &&
                                    asBool(p['allow_pack_sale']) &&
                                    asString(p['pack_name']).isNotEmpty &&
                                    asDouble(p['units_per_pack']) > 1;
                                final dualOption = allowSub || allowPack;
                                final baseLabel = asString(p['base_unit_label'], 'Unit');
                                final subLabel = asString(p['sub_unit_name'], 'Sub');
                                final packLabel = asString(p['pack_name'], 'Box');
                                final packUnits = asDouble(p['units_per_pack'], 1);
                                final basePrice = asDouble(p['retail_price']) > 0
                                    ? asDouble(p['retail_price'])
                                    : asDouble(p['last_buying_cost']);
                                final packPrice = asDouble(p['pack_retail_price']) > 0
                                    ? asDouble(p['pack_retail_price'])
                                    : basePrice * packUnits;
                                final canSellPack = stock + 0.0005 >= packUnits;
                                final discPerItem = asDouble(p['discount_per_item']);
                                final inBillBase = _billLines['${pid}_base'];
                                final inBillSub = _billLines['${pid}_sub'];
                                final inBillPack = _billLines['${pid}_pack'];
                                final isInBill =
                                    inBillBase != null || inBillSub != null || inBillPack != null;
                                final baseLower = baseLabel.trim().toLowerCase();
                                final isBulkUnit = baseLower == 'kg' || baseLower == 'l' || baseLower == 'ltr' || baseLower == 'litre';
                                final breakdown = asString(p['stock_breakdown']);
                                final stockBadgeText = dualOption && breakdown.isNotEmpty
                                    ? breakdown
                                    : (isBulkUnit
                                        ? '${formatQty(stock)} $baseLabel'
                                        : 'Qty: ${formatQty(stock)}');

                                return BeeCard(
                                  padding: const EdgeInsets.all(12),
                                  borderRadius: 16,
                                  borderColor: isInBill ? BeeColors.honey : BeeColors.border,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(3),
                                            decoration: BoxDecoration(
                                              color: BeeColors.surface,
                                              borderRadius: BorderRadius.circular(11),
                                              border: Border.all(color: BeeColors.lightGrey),
                                            ),
                                            child: BeeNetworkAvatar(
                                              imageUrl: p['image']?.toString(),
                                              fallbackText: asString(p['name']),
                                              size: 38,
                                              radius: 8,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Align(
                                              alignment: Alignment.topRight,
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: stock > 0 ? BeeColors.emeraldSoft : BeeColors.roseSoft,
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  stockBadgeText,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: BeeTypography.body(
                                                    size: 10,
                                                    weight: FontWeight.w700,
                                                    color: stock > 0 ? BeeColors.emerald : BeeColors.rose,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      if (asString(p['product_code']).isNotEmpty)
                                        Text(
                                          asString(p['product_code']),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: BeeTypography.heading(
                                            size: 10,
                                            color: BeeColors.honeyDark,
                                            letterSpacing: 0.4,
                                          ),
                                        ),
                                      Text(
                                        asString(p['name']),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: BeeTypography.heading(size: 13.5, height: 1.18),
                                      ),
                                      const Spacer(),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${formatLkr(asDouble(p['retail_price']))}${baseLower != 'unit' ? ' / $baseLabel' : ''}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: BeeTypography.heading(size: 14.5, color: BeeColors.navy),
                                            ),
                                          ),
                                          if (discPerItem > 0)
                                            Text(
                                              '-${formatQty(discPerItem)}',
                                              style: BeeTypography.body(
                                                size: 10.5,
                                                weight: FontWeight.w700,
                                                color: BeeColors.emerald,
                                              ),
                                            ),
                                        ],
                                      ),
                                      if (allowSub)
                                        Text(
                                          '${formatLkr(asDouble(p['sub_unit_retail_price']))} / $subLabel',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: BeeTypography.body(
                                            size: 10.5,
                                            weight: FontWeight.w600,
                                            color: BeeColors.sky,
                                          ),
                                        )
                                      else if (allowPack)
                                        Text(
                                          '${formatLkr(packPrice)} / $packLabel (${formatQty(packUnits)})',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: BeeTypography.body(
                                            size: 10.5,
                                            weight: FontWeight.w600,
                                            color: BeeColors.amber,
                                          ),
                                        ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: SizedBox(
                                              height: 38,
                                              child: ElevatedButton(
                                                onPressed: stock > 0
                                                    ? () => _addToBill(p, subUnit: false)
                                                    : null,
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: BeeColors.navy,
                                                  foregroundColor: Colors.white,
                                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius: BorderRadius.circular(11),
                                                  ),
                                                  textStyle: BeeTypography.heading(size: 12.5),
                                                ),
                                                child: Text(
                                                  dualOption
                                                      ? '+ $baseLabel'
                                                      : (inBillBase != null
                                                          ? '+ Add (${formatQty(inBillBase.quantity)})'
                                                          : '+ Add'),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ),
                                          ),
                                          if (allowSub) ...[
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: SizedBox(
                                                height: 38,
                                                child: ElevatedButton(
                                                  onPressed: stock > 0
                                                      ? () => _addToBill(p, subUnit: true)
                                                      : null,
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: BeeColors.honey,
                                                    foregroundColor: BeeColors.navyDark,
                                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius: BorderRadius.circular(11),
                                                    ),
                                                    textStyle: BeeTypography.heading(size: 12),
                                                  ),
                                                  child: Text(
                                                    '+ $subLabel',
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ] else if (allowPack) ...[
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: SizedBox(
                                                height: 38,
                                                child: ElevatedButton(
                                                  onPressed: canSellPack
                                                      ? () => _addToBill(
                                                            p,
                                                            subUnit: false,
                                                            packSale: true,
                                                          )
                                                      : null,
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: BeeColors.honey,
                                                    foregroundColor: BeeColors.navyDark,
                                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius: BorderRadius.circular(11),
                                                    ),
                                                    textStyle: BeeTypography.heading(size: 12),
                                                  ),
                                                  child: Text(
                                                    '+ $packLabel',
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    )
                  : RefreshIndicator(
                      color: BeeColors.navy,
                      onRefresh: refresh,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: KpiTile(
                                  label: 'Today Sales',
                                  value: formatLkr(asDouble(_salesSummary['today_revenue']), compact: true),
                                  subtitle: '${asInt(_salesSummary['today_bills'])} bill(s)',
                                  valueColor: BeeColors.emerald,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: KpiTile(
                                  label: 'Total POS Profit',
                                  value: formatLkr(asDouble(_salesSummary['total_profit']), compact: true),
                                  subtitle: '${asInt(_salesSummary['total_bills'])} total bills',
                                  valueColor: BeeColors.navy,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          if (_sales.isEmpty)
                            const EmptyStateView(
                              icon: Icons.receipt_outlined,
                              title: 'No POS bills yet',
                              subtitle: 'Completed customer bills will appear here.',
                            )
                          else
                            ..._sales.map((s) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: BeeCard(
                                    onTap: () => _showReceiptDialog(s),
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Text(asString(s['bill_number']), style: BeeTypography.heading(size: 14)),
                                                  const SizedBox(width: 8),
                                                  StatusBadge(status: asString(s['status'])),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                '${asString(s['customer_name'], 'Walk-in')} • ${humanizeStatus(asString(s['payment_method']))} • ${asString(s['sold_at_human'])}',
                                                style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              formatLkr(asDouble(s['total_amount'])),
                                              style: BeeTypography.heading(size: 14),
                                            ),
                                            Text(
                                              '+${formatLkr(asDouble(s['profit_total']), compact: true)} profit',
                                              style: BeeTypography.body(
                                                size: 11,
                                                weight: FontWeight.w600,
                                                color: BeeColors.emerald,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                )),
                        ],
                      ),
                    ),
            ),
          ],
        ),

        if (_mode == 0 && _billLines.isNotEmpty)
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: InkWell(
              onTap: _openCheckoutSheet,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                decoration: BoxDecoration(
                  color: BeeColors.navy,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: BeeColors.honey, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: BeeColors.navy.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: BeeColors.honey,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${_billLines.length} line(s)',
                        style: BeeTypography.heading(size: 12, color: BeeColors.navyDark),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        formatLkr(billTotal),
                        style: BeeTypography.heading(size: 16.5, color: Colors.white),
                      ),
                    ),
                    Text(
                      'Bill Now →',
                      style: BeeTypography.heading(size: 14, color: BeeColors.honey),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? BeeColors.navy : BeeColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? BeeColors.navy : BeeColors.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: active ? BeeColors.honey : BeeColors.navy),
            const SizedBox(width: 6),
            Text(
              label,
              style: BeeTypography.heading(
                size: 13,
                color: active ? Colors.white : BeeColors.navy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
