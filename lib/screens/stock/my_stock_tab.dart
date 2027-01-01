import 'package:flutter/material.dart';

import '../../core/api/bee2bix_api.dart';
import '../../core/theme/bee2bix_theme.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/barcode_scanner_sheet.dart';
import '../../widgets/bee2bix_widgets.dart';

class MyStockTab extends StatefulWidget {
  const MyStockTab({
    super.key,
    required this.onReorderFromDistributor,
  });

  final void Function(int distributorId) onReorderFromDistributor;

  @override
  State<MyStockTab> createState() => MyStockTabState();
}

class MyStockTabState extends State<MyStockTab> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _products = [];

  final _searchCtrl = TextEditingController();
  String _search = '';
  String _filter = 'all'; // all, expiring, low, multi, no_barcode

  void setFilter(String nextFilter) {
    if (!mounted) return;
    setState(() => _filter = nextFilter);
  }

  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanBarcodeToSearch() async {
    final code = await openCameraBarcodeScanner(
      context,
      title: 'Scan Stock Barcode',
    );
    if (code == null || code.trim().isEmpty || !mounted) return;
    final cleaned = cleanBarcode(code);
    _searchCtrl.text = cleaned;
    setState(() {
      _search = cleaned;
      _filter = 'all';
    });
  }

  Color _expiryBgColor(String bucket) {
    switch (bucket) {
      case 'expired':
      case '1_week':
        return BeeColors.roseSoft;
      case '2_weeks':
        return const Color(0xFFFFEDD5);
      case '1_month':
        return BeeColors.amberSoft;
      case '2_months':
        return BeeColors.skySoft;
      case 'safe':
        return BeeColors.emeraldSoft;
      default:
        return BeeColors.lightGrey;
    }
  }

  Color _expiryFgColor(String bucket) {
    switch (bucket) {
      case 'expired':
      case '1_week':
        return BeeColors.rose;
      case '2_weeks':
        return const Color(0xFFC2410C);
      case '1_month':
        return BeeColors.amber;
      case '2_months':
        return BeeColors.sky;
      case 'safe':
        return BeeColors.emerald;
      default:
        return BeeColors.textSecondary;
    }
  }

  Future<void> refresh() async {
    if (_products.isEmpty) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await Bee2BixApi.instance.shopStock();
      if (!mounted) return;
      setState(() {
        _summary = asMap(res['summary']);
        _products = asMapList(res['products']);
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

  void _openEditProductSheet(Map<String, dynamic> p) {
    final nameCtrl = TextEditingController(text: asString(p['name']));
    final codeCtrl = TextEditingController(text: asString(p['product_code']));
    final barcodeCtrl = TextEditingController(text: asString(p['barcode']));
    final baseUnitCtrl = TextEditingController(text: asString(p['base_unit_label'], 'Unit'));
    final retailCtrl = TextEditingController(text: formatQty(asDouble(p['retail_price'])));
    final discCtrl = TextEditingController(text: formatQty(asDouble(p['discount_per_item'])));
    final alertCtrl = TextEditingController(text: formatQty(asDouble(p['low_stock_alert'])));
    final subNameCtrl = TextEditingController(text: asString(p['sub_unit_name']));
    final subPerCtrl = TextEditingController(
      text: asDouble(p['sub_units_per_unit']) > 0 ? formatQty(asDouble(p['sub_units_per_unit'])) : '',
    );
    final subPriceCtrl = TextEditingController(
      text: asDouble(p['sub_unit_retail_price']) > 0 ? formatQty(asDouble(p['sub_unit_retail_price'])) : '',
    );
    bool allowSubUnit = asBool(p['allow_sub_unit_sale']);
    bool allowPack = asBool(p['allow_pack_sale']);
    final packNameCtrl = TextEditingController(
      text: asString(p['pack_name']).isNotEmpty ? asString(p['pack_name']) : 'Box',
    );
    final packPerCtrl = TextEditingController(
      text: asDouble(p['units_per_pack']) > 1 ? formatQty(asDouble(p['units_per_pack'])) : '30',
    );
    final packPriceCtrl = TextEditingController(
      text: asDouble(p['pack_retail_price']) > 0 ? formatQty(asDouble(p['pack_retail_price'])) : '',
    );
    final packDiscCtrl = TextEditingController(
      text: asDouble(p['pack_discount']) > 0 ? formatQty(asDouble(p['pack_discount'])) : '0',
    );
    bool saving = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeeColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return DraggableScrollableSheet(
            initialChildSize: 0.82,
            maxChildSize: 0.94,
            minChildSize: 0.5,
            expand: false,
            builder: (_, scrollCtrl) => Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.viewInsetsOf(ctx).bottom + 20,
              ),
              child: ListView(
                controller: scrollCtrl,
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
                  const SizedBox(height: 14),
                  Text('Edit Price, Alert & Sub-Unit', style: BeeTypography.heading(size: 18)),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Product Display Name'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: codeCtrl,
                          decoration: const InputDecoration(labelText: 'Shop Code (e.g. SHP-0001)'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: barcodeCtrl,
                          decoration: const InputDecoration(labelText: 'Barcode'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: retailCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Retail Price (LKR)'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: discCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Discount / Item (LKR)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: baseUnitCtrl,
                          decoration: const InputDecoration(labelText: 'Base Unit (e.g. Unit, Card, kg)'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: alertCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Low Stock Alert'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Enable Loose / Sub-Unit Selling',
                      style: BeeTypography.body(size: 13.5, weight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'e.g. Sell Panadol Card as Tablets, or 1 kg as Grams on POS',
                      style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                    ),
                    activeTrackColor: BeeColors.navy,
                    value: allowSubUnit,
                    onChanged: (v) => setModalState(() {
                      allowSubUnit = v;
                      if (v) allowPack = false;
                    }),
                  ),
                  if (allowSubUnit) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: subNameCtrl,
                      decoration: const InputDecoration(labelText: 'Sub-Unit Name (e.g. Tablet, g)'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: subPerCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Sub-Units per Base Unit'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: subPriceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Sub-Unit Price (LKR)'),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Sell by Full Box / Pack at POS',
                      style: BeeTypography.body(size: 13.5, weight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'e.g. Sell Refined Camphor per Unit OR full Box (30 units)',
                      style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                    ),
                    activeTrackColor: BeeColors.honeyDark,
                    value: allowPack,
                    onChanged: (v) => setModalState(() {
                      allowPack = v;
                      if (v) {
                        allowSubUnit = false;
                        if (baseUnitCtrl.text.trim().isEmpty ||
                            baseUnitCtrl.text.trim().toLowerCase() ==
                                packNameCtrl.text.trim().toLowerCase()) {
                          baseUnitCtrl.text = 'Unit';
                        }
                      }
                    }),
                  ),
                  if (allowPack) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: packNameCtrl,
                            decoration: const InputDecoration(labelText: 'Pack Name (e.g. Box, Case)'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: packPerCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Units per Pack'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: packPriceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Price / Pack (LKR)',
                              hintText: 'Auto (Unit × Qty)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: packDiscCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Discount / Pack (LKR)'),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: saving
                          ? null
                          : () async {
                              setModalState(() => saving = true);
                              try {
                                final payload = <String, dynamic>{
                                  'name': nameCtrl.text.trim(),
                                  'product_code': codeCtrl.text.trim().isEmpty ? null : codeCtrl.text.trim(),
                                  'barcode': barcodeCtrl.text.trim().isEmpty ? null : barcodeCtrl.text.trim(),
                                  'base_unit_label': baseUnitCtrl.text.trim().isEmpty ? 'Unit' : baseUnitCtrl.text.trim(),
                                  'retail_price': double.tryParse(retailCtrl.text) ?? 0,
                                  'discount_per_item': double.tryParse(discCtrl.text) ?? 0,
                                  'low_stock_alert': double.tryParse(alertCtrl.text) ?? 0,
                                  'allow_sub_unit_sale': allowSubUnit,
                                  if (allowSubUnit) ...{
                                    'sub_unit_name': subNameCtrl.text.trim(),
                                    'sub_units_per_unit': double.tryParse(subPerCtrl.text) ?? 1,
                                    'sub_unit_retail_price': double.tryParse(subPriceCtrl.text) ?? 0,
                                  },
                                  'allow_pack_sale': allowPack,
                                  if (allowPack) ...{
                                    'pack_name': packNameCtrl.text.trim(),
                                    'units_per_pack': double.tryParse(packPerCtrl.text) ?? 1,
                                    'pack_retail_price': double.tryParse(packPriceCtrl.text) ?? 0,
                                    'pack_discount': double.tryParse(packDiscCtrl.text) ?? 0,
                                  },
                                };
                                final res = await Bee2BixApi.instance.updateStockProduct(asInt(p['id']), payload);
                                if (!mounted || !ctx.mounted) return;
                                Navigator.pop(ctx);
                                showBeeSnack(context, asString(res['message'], 'Product updated!'));
                                refresh();
                              } catch (e) {
                                if (!mounted || !ctx.mounted) return;
                                setModalState(() => saving = false);
                                showBeeSnack(context, e.toString(), isError: true);
                              }
                            },
                      child: saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: BeeColors.honey),
                            )
                          : const Text('Save Changes'),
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

  void _openMovementSheet(Map<String, dynamic> p) {
    String type = 'sale';
    final qtyCtrl = TextEditingController(text: '1');
    final notesCtrl = TextEditingController();
    bool saving = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeeColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Stock Movement — ${asString(p['name'])}', style: BeeTypography.heading(size: 16.5)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Movement Type'),
                items: const [
                  DropdownMenuItem(value: 'sale', child: Text('Manual Sale / Stock Out')),
                  DropdownMenuItem(value: 'damage', child: Text('Damaged / Expired Write-off')),
                  DropdownMenuItem(value: 'stock_in', child: Text('Manual Stock In')),
                  DropdownMenuItem(value: 'adjustment', child: Text('Stock Adjustment')),
                ],
                onChanged: (v) => setModalState(() => type = v ?? 'sale'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Quantity (${asString(p['base_unit_label'], 'Unit')})',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes (Optional)'),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final qty = double.tryParse(qtyCtrl.text) ?? 0;
                          if (qty <= 0) {
                            showBeeSnack(context, 'Enter a quantity greater than 0.', isError: true);
                            return;
                          }
                          setModalState(() => saving = true);
                          try {
                            final res = await Bee2BixApi.instance.recordStockMovement(
                              asInt(p['id']),
                              type: type,
                              quantity: qty,
                              notes: notesCtrl.text,
                            );
                            if (!mounted || !ctx.mounted) return;
                            Navigator.pop(ctx);
                            showBeeSnack(context, asString(res['message'], 'Stock updated!'));
                            refresh();
                          } catch (e) {
                            if (!mounted || !ctx.mounted) return;
                            setModalState(() => saving = false);
                            showBeeSnack(context, e.toString(), isError: true);
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: BeeColors.honey),
                        )
                      : const Text('Update Shelf Stock'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openMergeSheet(Map<String, dynamic> source) {
    final sourceId = asInt(source['id']);
    final candidates = _products.where((item) => asInt(item['id']) != sourceId).toList();
    if (candidates.isEmpty) {
      showBeeSnack(context, 'You need at least 2 products in stock to merge.');
      return;
    }

    int targetId = asInt(candidates.first['id']);
    bool merging = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeeColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Merge Duplicate Product', style: BeeTypography.heading(size: 17)),
              const SizedBox(height: 6),
              Text(
                'Combine "${asString(source['name'])}" into a primary product so batches and future distributor deliveries auto-merge.',
                style: BeeTypography.body(size: 12.5, color: BeeColors.textSecondary),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<int>(
                initialValue: targetId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Merge Into (Keep Product)'),
                items: candidates
                    .map((c) => DropdownMenuItem(
                          value: asInt(c['id']),
                          child: Text(
                            '${asString(c['name'])} (${asString(c['product_code'])})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModalState(() => targetId = v);
                },
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: merging
                      ? null
                      : () async {
                          setModalState(() => merging = true);
                          try {
                            final res = await Bee2BixApi.instance.mergeStockProducts(
                              sourceProductId: sourceId,
                              targetProductId: targetId,
                            );
                            if (!mounted || !ctx.mounted) return;
                            Navigator.pop(ctx);
                            showBeeSnack(context, asString(res['message'], 'Products merged!'));
                            refresh();
                          } catch (e) {
                            if (!mounted || !ctx.mounted) return;
                            setModalState(() => merging = false);
                            showBeeSnack(context, e.toString(), isError: true);
                          }
                        },
                  child: const Text('Merge Products'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openBatchesSheet(Map<String, dynamic> p) {
    final batches = asMapList(p['batches']);
    final movements = asMapList(p['recent_movements']);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeeColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        minChildSize: 0.45,
        expand: false,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            Text(asString(p['name']), style: BeeTypography.heading(size: 18)),
            Text(
              'FIFO Batches & Recent Stock History',
              style: BeeTypography.body(size: 12.5, color: BeeColors.textSecondary),
            ),
            const SizedBox(height: 16),
            Text('Active FIFO Batches (${batches.length})', style: BeeTypography.heading(size: 14.5)),
            const SizedBox(height: 8),
            if (batches.isEmpty)
              Text('No batches recorded.', style: BeeTypography.body(size: 12.5, color: BeeColors.textMuted))
            else
              ...batches.map((b) {
                final expDate = asString(b['expiry_date']);
                final expIso = asString(b['expiry_date_iso']);
                final expBucket = asString(b['expiry_bucket'], 'none');
                final expLabel = asString(b['expiry_label']);
                final remQty = asDouble(b['remaining_quantity']);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: BeeCard(
                    padding: const EdgeInsets.all(12),
                    color: BeeColors.surface,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${asString(b['order_number'])} • ${asString(b['distributor_name'])}',
                                    style: BeeTypography.body(size: 12.5, weight: FontWeight.w600),
                                  ),
                                  Text(
                                    'Received: ${asString(b['received_date'])} • Cost: ${formatLkr(asDouble(b['unit_cost']))}',
                                    style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${formatQty(remQty)} / ${formatQty(asDouble(b['received_quantity']))}',
                              style: BeeTypography.heading(size: 13.5, color: BeeColors.emerald),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: _expiryBgColor(expBucket),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.schedule_rounded,
                                    size: 12,
                                    color: _expiryFgColor(expBucket),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    expDate.isNotEmpty
                                        ? 'Exp: $expDate${remQty > 0 && expLabel.isNotEmpty ? ' • $expLabel' : ''}'
                                        : 'No Expiry Set',
                                    style: BeeTypography.body(
                                      size: 10.5,
                                      weight: FontWeight.w700,
                                      color: _expiryFgColor(expBucket),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            TextButton.icon(
                              onPressed: () async {
                                final initial = DateTime.tryParse(expIso) ??
                                    DateTime.now().add(const Duration(days: 60));
                                final picked = await showDatePicker(
                                  context: ctx,
                                  initialDate: initial,
                                  firstDate: DateTime(2024),
                                  lastDate: DateTime(2035),
                                );
                                if (picked == null) return;
                                final iso =
                                    '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                                try {
                                  await Bee2BixApi.instance.updateStockBatchExpiry(asInt(b['id']), iso);
                                  if (!mounted || !ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  showBeeSnack(context, 'Batch expiry updated to $iso');
                                  refresh();
                                } catch (e) {
                                  if (!mounted) return;
                                  showBeeSnack(context, e.toString(), isError: true);
                                }
                              },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: const Icon(Icons.edit_calendar_rounded, size: 14, color: BeeColors.navy),
                              label: Text(
                                expDate.isNotEmpty ? 'Edit' : 'Set Expiry',
                                style: BeeTypography.heading(size: 11, color: BeeColors.navy),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 16),
            Text('Recent Movements (${movements.length})', style: BeeTypography.heading(size: 14.5)),
            const SizedBox(height: 8),
            ...movements.map((m) {
              final delta = asDouble(m['quantity_change']);
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${humanizeStatus(asString(m['type']))} • ${asString(m['reference'], 'Manual')}',
                  style: BeeTypography.body(size: 12.5, weight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${asString(m['created_at'])}${asString(m['notes']).isNotEmpty ? ' • ${asString(m['notes'])}' : ''}',
                  style: BeeTypography.body(size: 11, color: BeeColors.textSecondary),
                ),
                trailing: Text(
                  '${delta >= 0 ? '+' : ''}${formatQty(delta)}',
                  style: BeeTypography.heading(
                    size: 13.5,
                    color: delta >= 0 ? BeeColors.emerald : BeeColors.rose,
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _products.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: BeeColors.navy));
    }
    if (_error != null && _products.isEmpty) {
      return ErrorRetryView(message: _error!, onRetry: refresh);
    }

    final filtered = _products.where((p) {
      if (_filter == 'expiring' && !asBool(p['is_expiring_soon'])) return false;
      if (_filter == 'low' && !asBool(p['is_low_stock'])) return false;
      if (_filter == 'multi' && asMapList(p['linked_distributors']).length < 2) return false;
      if (_filter == 'no_barcode' && asString(p['barcode']).trim().isNotEmpty) return false;
      if (_search.trim().isNotEmpty) {
        final q = _search.trim().toLowerCase();
        final cleanedQ = cleanBarcode(_search);
        if (cleanedQ.length >= 4 && matchesBarcode(asString(p['barcode']), cleanedQ)) {
          return true;
        }
        final text = [
          asString(p['name']),
          asString(p['product_code']),
          asString(p['barcode']),
          asString(p['brand_name']),
        ].join(' ').toLowerCase();
        return text.contains(q);
      }
      return true;
    }).toList();

    return RefreshIndicator(
      color: BeeColors.navy,
      onRefresh: refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Summary Strip
          Row(
            children: [
              Expanded(
                child: KpiTile(
                  label: 'Shelf SKUs',
                  value: '${asInt(_summary['total_products'])}',
                  subtitle: '${formatQty(asDouble(_summary['total_units']))} units',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: KpiTile(
                  label: 'Stock Value',
                  value: formatLkr(asDouble(_summary['stock_value_cost']), compact: true),
                  subtitle: '${asInt(_summary['low_stock_count'])} low alert',
                  valueColor: BeeColors.emerald,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Search + Camera Scan + Filters
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _search = v),
                  decoration: InputDecoration(
                    hintText: 'Search product name, SHP code, barcode...',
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
                width: 46,
                child: IconButton(
                  tooltip: 'Scan Product Barcode',
                  onPressed: _scanBarcodeToSearch,
                  style: IconButton.styleFrom(
                    backgroundColor: BeeColors.navy,
                    foregroundColor: BeeColors.honey,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 21),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _FilterPill('All', _filter == 'all', () => setState(() => _filter = 'all')),
                _FilterPill(
                  'Expiring Soon (${asInt(_summary['expiring_soon_count'])})',
                  _filter == 'expiring',
                  () => setState(() => _filter = 'expiring'),
                ),
                _FilterPill('Low Stock', _filter == 'low', () => setState(() => _filter = 'low')),
                _FilterPill('Multi-Distributor', _filter == 'multi', () => setState(() => _filter = 'multi')),
                _FilterPill('No Barcode', _filter == 'no_barcode', () => setState(() => _filter = 'no_barcode')),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (filtered.isEmpty)
            const EmptyStateView(
              icon: Icons.inventory_2_outlined,
              title: 'No shelf stock items',
              subtitle: 'Delivered wholesale orders will automatically appear here.',
            )
          else
            ...filtered.map((p) {
              final isLow = asBool(p['is_low_stock']);
              final links = asMapList(p['linked_distributors']);
              final bestLink = links.where((l) => asBool(l['can_order'])).firstOrNull;
              final margin = p['profit_per_unit'] != null ? asDouble(p['profit_per_unit']) : null;

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: BeeCard(
                  padding: const EdgeInsets.all(14),
                  borderColor: isLow ? BeeColors.amber : BeeColors.border,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BeeNetworkAvatar(
                            imageUrl: p['image']?.toString(),
                            fallbackText: asString(p['name']),
                            size: 48,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(asString(p['name']), style: BeeTypography.heading(size: 15)),
                                const SizedBox(height: 3),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    if (asString(p['product_code']).isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: BeeColors.navy,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          asString(p['product_code']),
                                          style: BeeTypography.heading(size: 10.5, color: BeeColors.honey),
                                        ),
                                      ),
                                    if (asString(p['barcode']).isNotEmpty)
                                      Text(
                                        asString(p['barcode']),
                                        style: BeeTypography.body(size: 11, color: BeeColors.textMuted),
                                      ),
                                    if (asString(p['nearest_expiry_date']).isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: _expiryBgColor(asString(p['nearest_expiry_bucket'], 'safe')),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          'Exp: ${asString(p['nearest_expiry_date'])}${asBool(p['is_expiring_soon']) ? ' • ${asString(p['nearest_expiry_label'])}' : ''}',
                                          style: BeeTypography.body(
                                            size: 10,
                                            weight: FontWeight.w700,
                                            color: _expiryFgColor(asString(p['nearest_expiry_bucket'], 'safe')),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: isLow ? BeeColors.roseSoft : BeeColors.emeraldSoft,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: (isLow ? BeeColors.rose : BeeColors.emerald).withValues(alpha: 0.3),
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  formatQty(asDouble(p['stock_quantity'])),
                                  style: BeeTypography.heading(
                                    size: 16,
                                    color: isLow ? BeeColors.rose : BeeColors.emerald,
                                  ),
                                ),
                                Text(
                                  asString(p['base_unit_label'], 'Unit'),
                                  style: BeeTypography.body(
                                    size: 9.5,
                                    weight: FontWeight.w700,
                                    color: isLow ? BeeColors.rose : BeeColors.emerald,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Cost: ${formatLkr(asDouble(p['last_buying_cost']))}  •  MRP: ${formatLkr(asDouble(p['retail_price']))}',
                              style: BeeTypography.body(size: 12, weight: FontWeight.w600),
                            ),
                          ),
                          if (margin != null)
                            Text(
                              'Margin: ${margin >= 0 ? '+' : ''}${formatLkr(margin, compact: true)}',
                              style: BeeTypography.body(
                                size: 11.5,
                                weight: FontWeight.w700,
                                color: margin >= 0 ? BeeColors.emerald : BeeColors.rose,
                              ),
                            ),
                        ],
                      ),
                      if (asBool(p['allow_sub_unit_sale'])) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Loose Sale: ${asString(p['stock_breakdown'])} (${formatLkr(asDouble(p['sub_unit_retail_price']))} / ${asString(p['sub_unit_name'])})',
                          style: BeeTypography.body(
                            size: 11.5,
                            weight: FontWeight.w600,
                            color: BeeColors.sky,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _MiniActionChip(
                            icon: Icons.swap_vert_rounded,
                            label: 'Stock Out',
                            filled: true,
                            onTap: () => _openMovementSheet(p),
                          ),
                          _MiniActionChip(
                            icon: Icons.edit_rounded,
                            label: 'Edit Price',
                            onTap: () => _openEditProductSheet(p),
                          ),
                          _MiniActionChip(
                            icon: Icons.call_merge_rounded,
                            label: 'Merge',
                            onTap: () => _openMergeSheet(p),
                          ),
                          _MiniActionChip(
                            icon: Icons.layers_outlined,
                            label: 'Batches',
                            onTap: () => _openBatchesSheet(p),
                          ),
                          if (bestLink != null)
                            _MiniActionChip(
                              icon: Icons.shopping_cart_checkout_rounded,
                              label: 'Re-order',
                              honey: true,
                              onTap: () => widget.onReorderFromDistributor(asInt(bestLink['distributor_id'])),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill(this.label, this.selected, this.onTap);

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(
          label,
          style: BeeTypography.body(
            size: 12,
            weight: FontWeight.w600,
            color: selected ? Colors.white : BeeColors.navy,
          ),
        ),
        selected: selected,
        selectedColor: BeeColors.navy,
        backgroundColor: BeeColors.white,
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _MiniActionChip extends StatelessWidget {
  const _MiniActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
    this.honey = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;
  final bool honey;

  @override
  Widget build(BuildContext context) {
    final bg = honey
        ? BeeColors.honey
        : (filled ? BeeColors.navy : BeeColors.surface);
    final fg = honey
        ? BeeColors.navyDark
        : (filled ? Colors.white : BeeColors.navy);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: (!filled && !honey) ? Border.all(color: BeeColors.border) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: BeeTypography.body(size: 11.5, weight: FontWeight.w600, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}
