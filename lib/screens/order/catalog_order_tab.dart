import 'package:flutter/material.dart';

import '../../core/api/bee2bix_api.dart';
import '../../core/theme/bee2bix_theme.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/bee2bix_widgets.dart';

class _WholesaleCartItem {
  _WholesaleCartItem({
    required this.product,
    required this.unitQty,
    required this.packQty,
  });

  final Map<String, dynamic> product;
  int unitQty;
  int packQty;

  double get itemsPerPack => asDouble(product['items_per_pack'], 1).clamp(1, 100000);
  double get totalUnits => unitQty + (packQty * itemsPerPack);
  double get netUnitPrice => asDouble(product['net_wholesale_price'], asDouble(product['wholesale_price']));
  double get lineTotal => totalUnits * netUnitPrice;
}

class CatalogOrderTab extends StatefulWidget {
  const CatalogOrderTab({
    super.key,
    required this.onCartCountChanged,
    required this.onOrderPlaced,
  });

  final void Function(int count) onCartCountChanged;
  final VoidCallback onOrderPlaced;

  @override
  State<CatalogOrderTab> createState() => CatalogOrderTabState();
}

class CatalogOrderTabState extends State<CatalogOrderTab> {
  bool _loadingDistributors = true;
  bool _loadingCatalog = false;
  String? _error;

  List<Map<String, dynamic>> _distributors = [];
  int? _selectedDistributorId;
  Map<String, dynamic> _activeDistributor = {};
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _products = [];

  int? _selectedCategoryId;
  String _search = '';

  final Map<int, _WholesaleCartItem> _cart = {};
  int? _cartDistributorId;

  @override
  void initState() {
    super.initState();
    loadDistributors();
  }

  Future<void> openDistributor(int distributorId) async {
    if (_distributors.isEmpty) {
      await loadDistributors(selectId: distributorId);
    } else {
      await _selectDistributor(distributorId);
    }
  }

  Future<void> preloadFromOrder(Map<String, dynamic> order) async {
    final distId = asInt(order['distributor_id']);
    if (distId <= 0) return;

    await openDistributor(distId);
    if (!mounted) return;

    final orderItems = asMapList(order['items']);
    _cart.clear();
    _cartDistributorId = distId;

    int added = 0;
    for (final item in orderItems) {
      final pid = asInt(item['product_id']);
      final qty = asDouble(item['quantity']).round();
      if (qty <= 0) continue;
      final match = _products.where((p) => asInt(p['id']) == pid).firstOrNull;
      if (match != null && asDouble(match['stock_quantity']) > 0) {
        final maxQty = asDouble(match['stock_quantity']).floor();
        final finalQty = qty > maxQty ? maxQty : qty;
        if (finalQty > 0) {
          _cart[pid] = _WholesaleCartItem(product: match, unitQty: finalQty, packQty: 0);
          added++;
        }
      }
    }

    setState(() {});
    widget.onCartCountChanged(_cart.length);

    if (added > 0) {
      showBeeSnack(context, 'Loaded $added item(s) from ${asString(order['order_number'])} into your cart!');
      _openCartSheet();
    } else {
      showBeeSnack(context, 'Items from that order are currently out of stock.', isError: true);
    }
  }

  Future<void> loadDistributors({int? selectId}) async {
    setState(() {
      _loadingDistributors = true;
      _error = null;
    });
    try {
      final overview = await Bee2BixApi.instance.shopOverview();
      final list = asMapList(overview['distributors']);
      if (!mounted) return;
      setState(() {
        _distributors = list;
        _loadingDistributors = false;
      });

      final targetId = selectId ??
          _selectedDistributorId ??
          list
              .where((d) => asString(d['shop_status']) == 'approved')
              .map((d) => asInt(d['distributor_id']))
              .firstOrNull;

      if (targetId != null) {
        await _selectDistributor(targetId);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingDistributors = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _selectDistributor(int distributorId) async {
    setState(() {
      _selectedDistributorId = distributorId;
      _selectedCategoryId = null;
      _loadingCatalog = true;
      _error = null;
    });

    try {
      final res = await Bee2BixApi.instance.distributorCatalog(distributorId);
      if (!mounted) return;
      setState(() {
        _activeDistributor = asMap(res['distributor']);
        _categories = asMapList(res['categories']);
        _products = asMapList(res['products']);
        _loadingCatalog = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingCatalog = false;
        _error = e.toString();
      });
    }
  }

  void _openAddToCartSheet(Map<String, dynamic> product) {
    final pid = asInt(product['id']);
    final distId = _selectedDistributorId;
    if (distId == null) return;

    if (_cartDistributorId != null && _cartDistributorId != distId && _cart.isNotEmpty) {
      showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Switch Distributor Cart?'),
          content: const Text(
            'Your cart currently holds items from another distributor. Clear it to order from this distributor?',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Clear & Add')),
          ],
        ),
      ).then((confirmed) {
        if (confirmed == true) {
          setState(() {
            _cart.clear();
            _cartDistributorId = distId;
          });
          widget.onCartCountChanged(0);
          _showQuantityPicker(product);
        }
      });
      return;
    }

    _cartDistributorId = distId;
    _showQuantityPicker(product, existing: _cart[pid]);
  }

  void _showQuantityPicker(Map<String, dynamic> product, {_WholesaleCartItem? existing}) {
    final pid = asInt(product['id']);
    final stock = asDouble(product['stock_quantity']).floor();
    final packType = asString(product['selling_packaging_type'], 'unit');
    final packLabel = asString(product['packaging_label'], 'Pack');
    final itemsPerPack = asDouble(product['items_per_pack'], 1).round();
    final hasPack = packType != 'unit' && itemsPerPack > 1;
    final unitPrice = asDouble(product['net_wholesale_price'], asDouble(product['wholesale_price']));

    int unitQty = existing?.unitQty ?? (hasPack ? 0 : 1);
    int packQty = existing?.packQty ?? (hasPack ? 1 : 0);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeeColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final totalUnits = unitQty + (packQty * itemsPerPack);
            final totalAmount = totalUnits * unitPrice;
            final exceedsStock = totalUnits > stock;

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.viewInsetsOf(ctx).bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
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
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      BeeNetworkAvatar(
                        imageUrl: product['primary_image']?.toString(),
                        fallbackText: asString(product['name']),
                        size: 52,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              asString(product['name']),
                              style: BeeTypography.heading(size: 16),
                            ),
                            Text(
                              '${formatLkr(unitPrice)} / unit • Stock: $stock',
                              style: BeeTypography.body(size: 12, color: BeeColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Dual Units + Packaging Pickers (e.g. 5 Units + 2 Cases)
                  _QtyStepperRow(
                    title: 'Single Units',
                    subtitle: '${formatLkr(unitPrice)} each',
                    value: unitQty,
                    onChanged: (v) => setModalState(() => unitQty = v),
                  ),
                  if (hasPack) ...[
                    const SizedBox(height: 12),
                    _QtyStepperRow(
                      title: '$packLabel ($itemsPerPack units / $packLabel)',
                      subtitle: '${formatLkr(unitPrice * itemsPerPack)} per $packLabel',
                      value: packQty,
                      onChanged: (v) => setModalState(() => packQty = v),
                    ),
                  ],

                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: exceedsStock ? BeeColors.roseSoft : BeeColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: exceedsStock ? BeeColors.rose : BeeColors.border,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total: $totalUnits unit(s)',
                              style: BeeTypography.heading(
                                size: 14,
                                color: exceedsStock ? BeeColors.rose : BeeColors.navy,
                              ),
                            ),
                            if (exceedsStock)
                              Text(
                                'Exceeds distributor stock ($stock available)',
                                style: BeeTypography.body(size: 11, color: BeeColors.rose),
                              ),
                          ],
                        ),
                        Text(
                          formatLkr(totalAmount),
                          style: BeeTypography.heading(size: 17, color: BeeColors.navy),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (existing != null) ...[
                        OutlinedButton(
                          onPressed: () {
                            setState(() => _cart.remove(pid));
                            widget.onCartCountChanged(_cart.length);
                            Navigator.pop(ctx);
                          },
                          style: OutlinedButton.styleFrom(foregroundColor: BeeColors.rose),
                          child: const Text('Remove'),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: ElevatedButton(
                          onPressed: (totalUnits <= 0 || exceedsStock)
                              ? null
                              : () {
                                  setState(() {
                                    _cart[pid] = _WholesaleCartItem(
                                      product: product,
                                      unitQty: unitQty,
                                      packQty: packQty,
                                    );
                                  });
                                  widget.onCartCountChanged(_cart.length);
                                  Navigator.pop(ctx);
                                  showBeeSnack(context, 'Added $totalUnits unit(s) to wholesale cart');
                                },
                          child: Text(existing != null ? 'Update Cart' : 'Add to Cart'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openCartSheet() {
    if (_cart.isEmpty) {
      showBeeSnack(context, 'Your wholesale cart is empty.');
      return;
    }

    String paymentMethod = 'cod';
    final notesCtrl = TextEditingController();
    bool submitting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BeeColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final items = _cart.values.toList();
            final grandTotal = items.fold<double>(0, (sum, i) => sum + i.lineTotal);
            final availCredit = asDouble(_activeDistributor['available_credit']);
            final creditLimit = asDouble(_activeDistributor['credit_limit']);
            final creditExceeded = paymentMethod == 'credit' && grandTotal > availCredit;

            return DraggableScrollableSheet(
              initialChildSize: 0.78,
              maxChildSize: 0.94,
              minChildSize: 0.5,
              expand: false,
              builder: (_, scrollController) {
                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    14,
                    20,
                    MediaQuery.viewInsetsOf(ctx).bottom + 20,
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
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Wholesale Cart', style: BeeTypography.heading(size: 19)),
                                Text(
                                  asString(_activeDistributor['business_name'], 'Distributor'),
                                  style: BeeTypography.body(size: 12.5, color: BeeColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setState(() => _cart.clear());
                              widget.onCartCountChanged(0);
                              Navigator.pop(ctx);
                            },
                            child: const Text('Clear', style: TextStyle(color: BeeColors.rose)),
                          ),
                        ],
                      ),
                      const Divider(),
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          children: [
                            ...items.map((item) {
                              final p = item.product;
                              final pid = asInt(p['id']);
                              final parts = <String>[];
                              if (item.unitQty > 0) parts.add('${item.unitQty} unit(s)');
                              if (item.packQty > 0) {
                                parts.add('${item.packQty} ${asString(p['packaging_label'], 'pack')}');
                              }
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  asString(p['name']),
                                  style: BeeTypography.body(size: 13.5, weight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  '${parts.join(' + ')} = ${formatQty(item.totalUnits)} units × ${formatLkr(item.netUnitPrice)}',
                                  style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      formatLkr(item.lineTotal),
                                      style: BeeTypography.heading(size: 13.5),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline_rounded, size: 19, color: BeeColors.rose),
                                      onPressed: () {
                                        setState(() => _cart.remove(pid));
                                        setModalState(() {});
                                        widget.onCartCountChanged(_cart.length);
                                        if (_cart.isEmpty) Navigator.pop(ctx);
                                      },
                                    ),
                                  ],
                                ),
                              );
                            }),
                            const SizedBox(height: 12),
                            Text(
                              'Payment Method',
                              style: BeeTypography.body(size: 12.5, weight: FontWeight.w600),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: ChoiceChip(
                                    label: const Text('Cash on Delivery (COD)'),
                                    selected: paymentMethod == 'cod',
                                    selectedColor: BeeColors.honey,
                                    onSelected: (_) => setModalState(() => paymentMethod = 'cod'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ChoiceChip(
                                    label: const Text('Credit Account'),
                                    selected: paymentMethod == 'credit',
                                    selectedColor: BeeColors.honey,
                                    onSelected: (_) => setModalState(() => paymentMethod = 'credit'),
                                  ),
                                ),
                              ],
                            ),
                            if (paymentMethod == 'credit') ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: creditExceeded ? BeeColors.roseSoft : BeeColors.emeraldSoft,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: creditExceeded ? BeeColors.rose : BeeColors.emerald,
                                  ),
                                ),
                                child: Text(
                                  creditExceeded
                                      ? 'Credit Limit Exceeded! Available credit is ${formatLkr(availCredit)} (Limit: ${formatLkr(creditLimit)}). Reduce order or choose COD.'
                                      : 'Available Credit: ${formatLkr(availCredit)} (Limit: ${formatLkr(creditLimit)})',
                                  style: BeeTypography.body(
                                    size: 12,
                                    weight: FontWeight.w600,
                                    color: creditExceeded ? BeeColors.rose : BeeColors.emerald,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            TextField(
                              controller: notesCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Delivery Notes (Optional)',
                                hintText: 'e.g. Deliver before 4 PM',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: BeeColors.navy,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Order Total',
                              style: BeeTypography.body(size: 13.5, color: BeeColors.lightGrey),
                            ),
                            Text(
                              formatLkr(grandTotal),
                              style: BeeTypography.heading(size: 19, color: BeeColors.honey),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: (submitting || creditExceeded || _cart.isEmpty)
                              ? null
                              : () async {
                                  setModalState(() => submitting = true);
                                  try {
                                    final res = await Bee2BixApi.instance.placeOrder(
                                      distributorId: _cartDistributorId!,
                                      paymentMethod: paymentMethod,
                                      notes: notesCtrl.text,
                                      items: items
                                          .map((i) => {
                                                'product_id': asInt(i.product['id']),
                                                'quantity': i.totalUnits,
                                              })
                                          .toList(),
                                    );
                                    if (!mounted || !ctx.mounted) return;
                                    setState(() => _cart.clear());
                                    widget.onCartCountChanged(0);
                                    Navigator.pop(ctx);
                                    showBeeSnack(
                                      context,
                                      asString(res['message'], 'Wholesale order placed!'),
                                    );
                                    widget.onOrderPlaced();
                                    if (_selectedDistributorId != null) {
                                      _selectDistributor(_selectedDistributorId!);
                                    }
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
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: BeeColors.honey,
                                  ),
                                )
                              : const Text('Submit Wholesale Order'),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingDistributors) {
      return const Center(child: CircularProgressIndicator(color: BeeColors.navy));
    }

    if (_error != null && _distributors.isEmpty) {
      return ErrorRetryView(message: _error!, onRetry: loadDistributors);
    }

    if (_distributors.isEmpty) {
      return const EmptyStateView(
        icon: Icons.storefront_outlined,
        title: 'No Connected Distributors',
        subtitle: 'When a wholesale distributor registers your shop, their live catalog will appear here.',
      );
    }

    final filteredProducts = _products.where((p) {
      if (_selectedCategoryId != null && asInt(p['category_id']) != _selectedCategoryId) {
        return false;
      }
      if (_search.trim().isNotEmpty) {
        final q = _search.trim().toLowerCase();
        final haystack = [
          asString(p['name']),
          asString(p['barcode']),
          asString(p['product_code']),
          asString(p['brand_name']),
          asString(p['category_name']),
        ].join(' ').toLowerCase();
        return haystack.contains(q);
      }
      return true;
    }).toList();

    final cartTotal = _cart.values.fold<double>(0, (s, i) => s + i.lineTotal);

    return Stack(
      children: [
        Column(
          children: [
            // Distributor Horizontal Selector
            Container(
              color: BeeColors.white,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _distributors.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final d = _distributors[index];
                        final id = asInt(d['distributor_id']);
                        final selected = id == _selectedDistributorId;
                        final approved = asString(d['shop_status']) == 'approved';
                        return ChoiceChip(
                          avatar: BeeNetworkAvatar(
                            imageUrl: d['business_logo']?.toString(),
                            fallbackText: asString(d['business_name']),
                            size: 24,
                            circular: true,
                          ),
                          label: Text(
                            asString(d['business_name']),
                            style: BeeTypography.body(
                              size: 12.5,
                              weight: FontWeight.w600,
                              color: selected ? Colors.white : BeeColors.navy,
                            ),
                          ),
                          selected: selected,
                          selectedColor: BeeColors.navy,
                          backgroundColor: BeeColors.surface,
                          onSelected: approved ? (_) => _selectDistributor(id) : null,
                        );
                      },
                    ),
                  ),
                  if (_activeDistributor.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Credit Avail: ${formatLkr(asDouble(_activeDistributor['available_credit']), compact: true)} / ${formatLkr(asDouble(_activeDistributor['credit_limit']), compact: true)}',
                            style: BeeTypography.body(
                              size: 11.5,
                              weight: FontWeight.w600,
                              color: BeeColors.emerald,
                            ),
                          ),
                        ),
                        Text(
                          'Due: ${formatLkr(asDouble(_activeDistributor['credit_balance']), compact: true)}',
                          style: BeeTypography.body(
                            size: 11.5,
                            weight: FontWeight.w600,
                            color: asDouble(_activeDistributor['credit_balance']) > 0
                                ? BeeColors.amber
                                : BeeColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    onChanged: (v) => setState(() => _search = v),
                    decoration: const InputDecoration(
                      hintText: 'Search wholesale products, brand, barcode...',
                      prefixIcon: Icon(Icons.search_rounded, size: 20),
                      isDense: true,
                    ),
                  ),
                  if (_categories.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 34,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: FilterChip(
                              label: const Text('All'),
                              selected: _selectedCategoryId == null,
                              selectedColor: BeeColors.honey,
                              onSelected: (_) => setState(() => _selectedCategoryId = null),
                            ),
                          ),
                          ..._categories.map((c) {
                            final cid = asInt(c['id']);
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: FilterChip(
                                label: Text(asString(c['name'])),
                                selected: _selectedCategoryId == cid,
                                selectedColor: BeeColors.honey,
                                onSelected: (_) => setState(() => _selectedCategoryId = cid),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Catalog Product List
            Expanded(
              child: _loadingCatalog
                  ? const Center(child: CircularProgressIndicator(color: BeeColors.navy))
                  : _error != null
                      ? ErrorRetryView(
                          message: _error!,
                          onRetry: () {
                            if (_selectedDistributorId != null) {
                              _selectDistributor(_selectedDistributorId!);
                            }
                          },
                        )
                      : filteredProducts.isEmpty
                          ? const EmptyStateView(
                              icon: Icons.inventory_2_outlined,
                              title: 'No matching products',
                              subtitle: 'Try clearing your search or switching category.',
                            )
                          : RefreshIndicator(
                              color: BeeColors.navy,
                              onRefresh: () async {
                                if (_selectedDistributorId != null) {
                                  await _selectDistributor(_selectedDistributorId!);
                                }
                              },
                              child: ListView.separated(
                                padding: EdgeInsets.fromLTRB(
                                  16,
                                  12,
                                  16,
                                  _cart.isNotEmpty ? 92 : 24,
                                ),
                                itemCount: filteredProducts.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final p = filteredProducts[index];
                                  final pid = asInt(p['id']);
                                  final stock = asDouble(p['stock_quantity']);
                                  final inCart = _cart[pid];
                                  final packType = asString(p['selling_packaging_type'], 'unit');
                                  final packLabel = asString(p['packaging_label'], 'Pack');
                                  final itemsPerPack = asDouble(p['items_per_pack'], 1).round();
                                  final netPrice = asDouble(p['net_wholesale_price'], asDouble(p['wholesale_price']));
                                  final discount = asDouble(p['discount_percentage']);

                                  return BeeCard(
                                    padding: const EdgeInsets.all(14),
                                    borderColor: inCart != null ? BeeColors.honey : BeeColors.border,
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        BeeNetworkAvatar(
                                          imageUrl: p['primary_image']?.toString(),
                                          fallbackText: asString(p['name']),
                                          size: 58,
                                          radius: 14,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                asString(p['name']),
                                                style: BeeTypography.heading(size: 15),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                [
                                                  asString(p['brand_name']),
                                                  asString(p['category_name']),
                                                  asString(p['size_with_dimension']),
                                                ].where((s) => s.isNotEmpty).join(' • '),
                                                style: BeeTypography.body(
                                                  size: 11.5,
                                                  color: BeeColors.textSecondary,
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                children: [
                                                  Text(
                                                    '${formatLkr(netPrice)} / unit',
                                                    style: BeeTypography.heading(
                                                      size: 14,
                                                      color: BeeColors.navy,
                                                    ),
                                                  ),
                                                  if (discount > 0)
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: BeeColors.emeraldSoft,
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(
                                                        '-${formatQty(discount)}%',
                                                        style: BeeTypography.body(
                                                          size: 10.5,
                                                          weight: FontWeight.w700,
                                                          color: BeeColors.emerald,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              if (packType != 'unit' && itemsPerPack > 1)
                                                Text(
                                                  '$packLabel ($itemsPerPack units): ${formatLkr(netPrice * itemsPerPack)}',
                                                  style: BeeTypography.body(
                                                    size: 11.5,
                                                    color: BeeColors.honeyDark,
                                                    weight: FontWeight.w600,
                                                  ),
                                                ),
                                              const SizedBox(height: 8),
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  StatusBadge(
                                                    status: stock > 0 ? 'active' : 'rejected',
                                                    label: stock > 0
                                                        ? '${formatQty(stock)} in stock'
                                                        : 'Out of Stock',
                                                  ),
                                                  ElevatedButton.icon(
                                                    onPressed: stock > 0
                                                        ? () => _openAddToCartSheet(p)
                                                        : null,
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor: inCart != null
                                                          ? BeeColors.honey
                                                          : BeeColors.navy,
                                                      foregroundColor: inCart != null
                                                          ? BeeColors.navyDark
                                                          : Colors.white,
                                                      padding: const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                        vertical: 8,
                                                      ),
                                                      minimumSize: Size.zero,
                                                    ),
                                                    icon: Icon(
                                                      inCart != null
                                                          ? Icons.edit_rounded
                                                          : Icons.add_shopping_cart_rounded,
                                                      size: 15,
                                                    ),
                                                    label: Text(
                                                      inCart != null
                                                          ? '${formatQty(inCart.totalUnits)} in Cart'
                                                          : 'Add',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
            ),
          ],
        ),

        // Floating Wholesale Cart Bar
        if (_cart.isNotEmpty)
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: InkWell(
              onTap: _openCartSheet,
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
                        '${_cart.length} item(s)',
                        style: BeeTypography.heading(size: 12, color: BeeColors.navyDark),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        formatLkr(cartTotal),
                        style: BeeTypography.heading(size: 16.5, color: Colors.white),
                      ),
                    ),
                    Text(
                      'Checkout →',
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

class _QtyStepperRow extends StatelessWidget {
  const _QtyStepperRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final int value;
  final void Function(int) onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: BeeColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BeeColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: BeeTypography.body(size: 13, weight: FontWeight.w600)),
                Text(subtitle, style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary)),
              ],
            ),
          ),
          IconButton(
            onPressed: value > 0 ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove_circle_outline_rounded),
            color: BeeColors.navy,
          ),
          SizedBox(
            width: 34,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: BeeTypography.heading(size: 16),
            ),
          ),
          IconButton(
            onPressed: () => onChanged(value + 1),
            icon: const Icon(Icons.add_circle_rounded),
            color: BeeColors.navy,
          ),
        ],
      ),
    );
  }
}
