import 'package:flutter/material.dart';

import '../../core/api/bee2bix_api.dart';
import '../../core/theme/bee2bix_theme.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/bee2bix_widgets.dart';

class ReturnsScreen extends StatefulWidget {
  const ReturnsScreen({super.key});

  @override
  State<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends State<ReturnsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _returns = [];
  List<Map<String, dynamic>> _distributors = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        Bee2BixApi.instance.shopReturns(),
        Bee2BixApi.instance.shopOverview(),
      ]);
      if (!mounted) return;
      setState(() {
        _returns = asMapList(results[0]['returns']);
        _distributors = asMapList(results[1]['distributors'])
            .where((d) => asString(d['shop_status']) == 'approved')
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _openSubmitReturnSheet() async {
    if (_distributors.isEmpty) {
      showBeeSnack(context, 'No approved distributors available.', isError: true);
      return;
    }

    int distId = asInt(_distributors.first['distributor_id']);
    List<Map<String, dynamic>> products = [];
    int? productId;
    String condition = 'damaged';
    final qtyCtrl = TextEditingController(text: '1');
    final reasonCtrl = TextEditingController();
    bool loadingProds = true;
    bool submitting = false;

    Future<void> fetchProducts(StateSetter setModalState, int dId) async {
      setModalState(() => loadingProds = true);
      try {
        final res = await Bee2BixApi.instance.distributorCatalog(dId);
        final list = asMapList(res['products']);
        setModalState(() {
          products = list;
          productId = list.isNotEmpty ? asInt(list.first['id']) : null;
          loadingProds = false;
        });
      } catch (_) {
        setModalState(() => loadingProds = false);
      }
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeeColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        bool initialized = false;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            if (!initialized) {
              initialized = true;
              fetchProducts(setModalState, distId);
            }
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Submit Product Return', style: BeeTypography.heading(size: 18)),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<int>(
                      initialValue: distId,
                      decoration: const InputDecoration(labelText: 'Distributor'),
                      items: _distributors
                          .map((d) => DropdownMenuItem(
                                value: asInt(d['distributor_id']),
                                child: Text(asString(d['business_name'])),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setModalState(() => distId = v);
                          fetchProducts(setModalState, v);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    if (loadingProds)
                      const LinearProgressIndicator(color: BeeColors.navy)
                    else
                      DropdownButtonFormField<int>(
                        initialValue: productId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Product'),
                        items: products
                            .map((p) => DropdownMenuItem(
                                  value: asInt(p['id']),
                                  child: Text(asString(p['name']), overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (v) => setModalState(() => productId = v),
                      ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: qtyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Quantity *'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: condition,
                            decoration: const InputDecoration(labelText: 'Condition'),
                            items: const [
                              DropdownMenuItem(value: 'damaged', child: Text('Damaged')),
                              DropdownMenuItem(value: 'expired', child: Text('Expired')),
                              DropdownMenuItem(value: 'resellable', child: Text('Resellable')),
                            ],
                            onChanged: (v) => setModalState(() => condition = v ?? 'damaged'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reasonCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Reason for Return *',
                        hintText: 'e.g. Damaged packaging during delivery',
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: (submitting || productId == null)
                            ? null
                            : () async {
                                final qty = double.tryParse(qtyCtrl.text) ?? 0;
                                if (qty < 1 || reasonCtrl.text.trim().isEmpty) {
                                  showBeeSnack(context, 'Enter valid quantity and reason.', isError: true);
                                  return;
                                }
                                setModalState(() => submitting = true);
                                try {
                                  final res = await Bee2BixApi.instance.submitReturn(
                                    distributorId: distId,
                                    productId: productId!,
                                    quantity: qty,
                                    condition: condition,
                                    reason: reasonCtrl.text,
                                  );
                                  if (!mounted || !ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  showBeeSnack(context, asString(res['message'], 'Return submitted!'));
                                  _load();
                                } catch (e) {
                                  if (!mounted || !ctx.mounted) return;
                                  setModalState(() => submitting = false);
                                  showBeeSnack(context, e.toString(), isError: true);
                                }
                              },
                        child: const Text('Submit Return Request'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Shop Returns')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: BeeColors.navy,
        foregroundColor: BeeColors.honey,
        onPressed: _openSubmitReturnSheet,
        icon: const Icon(Icons.assignment_return_rounded),
        label: Text('New Return', style: BeeTypography.heading(size: 13.5, color: Colors.white)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: BeeColors.navy))
          : _error != null
              ? ErrorRetryView(message: _error!, onRetry: _load)
              : _returns.isEmpty
                  ? const EmptyStateView(
                      icon: Icons.assignment_return_outlined,
                      title: 'No return claims',
                      subtitle: 'Report damaged, expired, or wrong wholesale items here.',
                    )
                  : RefreshIndicator(
                      color: BeeColors.navy,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                        itemCount: _returns.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final r = _returns[index];
                          return BeeCard(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(asString(r['return_no']), style: BeeTypography.heading(size: 14)),
                                    ),
                                    StatusBadge(status: asString(r['status'])),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${asString(r['product_name'])} × ${formatQty(asDouble(r['quantity']))}',
                                  style: BeeTypography.body(size: 13.5, weight: FontWeight.w600),
                                ),
                                Text(
                                  '${asString(r['distributor_name'])} • ${humanizeStatus(asString(r['condition']))} • ${asString(r['return_date'])}',
                                  style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                                ),
                                if (asString(r['reason']).isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    asString(r['reason']),
                                    style: BeeTypography.body(size: 12, color: BeeColors.textMuted),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
