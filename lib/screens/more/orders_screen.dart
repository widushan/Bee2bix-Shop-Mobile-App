import 'package:flutter/material.dart';

import '../../core/api/bee2bix_api.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/theme/bee2bix_theme.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/bee_qr_widget.dart';
import '../../widgets/bee2bix_widgets.dart';
import '../shared/invoice_preview_screen.dart';
import 'payments_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({
    super.key,
    required this.authController,
    required this.onReorder,
    required this.onDataChanged,
  });

  final AuthController authController;
  final void Function(Map<String, dynamic> order) onReorder;
  final VoidCallback onDataChanged;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  bool _loading = true;
  String? _error;
  String _statusFilter = 'all';
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _distributors = [];

  static const _statuses = [
    ('all', 'All'),
    ('pending', 'Pending'),
    ('accepted', 'Accepted'),
    ('ready_for_delivery', 'Ready'),
    ('out_for_delivery', 'Out for Delivery'),
    ('delivered', 'Delivered'),
    ('cancelled', 'Cancelled'),
  ];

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
        Bee2BixApi.instance.shopOrders(status: _statusFilter),
        Bee2BixApi.instance.shopOverview(),
      ]);
      if (!mounted) return;
      setState(() {
        _orders = asMapList(results[0]['orders']);
        _distributors = asMapList(results[1]['distributors']);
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

  Future<void> _markReceived(int orderId, String orderNo) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Confirm Receipt — $orderNo'),
        content: const Text(
          'Confirm that all goods arrived safely? Delivered items will automatically be added into My Stock.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not Yet')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Mark as Received')),
        ],
      ),
    );
    if (ok != true) return;

    try {
      final res = await Bee2BixApi.instance.confirmOrderReceived(orderId);
      if (!mounted) return;
      showBeeSnack(context, asString(res['message'], 'Order received & synced to stock!'));
      widget.onDataChanged();
      _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      widget.onDataChanged();
      await _load();
      if (!mounted) return;
      final updated = _orders.where((o) => asInt(o['id']) == orderId).firstOrNull;
      if (updated != null && asString(updated['status']) == 'delivered') {
        showBeeSnack(
          context,
          'Order $orderNo was already confirmed as delivered and synced to your stock!',
        );
      } else {
        showBeeSnack(context, e.message, isError: true);
      }
    } catch (e) {
      if (!mounted) return;
      _load();
      showBeeSnack(context, e.toString(), isError: true);
    }
  }

  Future<void> _cancelOrder(int orderId, String orderNo) async {
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Cancel $orderNo?'),
        content: TextField(
          controller: reasonCtrl,
          decoration: const InputDecoration(
            labelText: 'Reason (Optional)',
            hintText: 'e.g. Ordered wrong quantity',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep Order')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: BeeColors.rose),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel Order'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      final res = await Bee2BixApi.instance.cancelOrder(orderId, reason: reasonCtrl.text);
      if (!mounted) return;
      showBeeSnack(context, asString(res['message'], 'Order cancelled.'));
      widget.onDataChanged();
      _load();
    } catch (e) {
      if (!mounted) return;
      showBeeSnack(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Wholesale Orders')),
      body: Column(
        children: [
          Container(
            color: BeeColors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: _statuses.map((entry) {
                  final sel = _statusFilter == entry.$1;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(
                        entry.$2,
                        style: BeeTypography.body(
                          size: 12,
                          weight: FontWeight.w600,
                          color: sel ? Colors.white : BeeColors.navy,
                        ),
                      ),
                      selected: sel,
                      selectedColor: BeeColors.navy,
                      backgroundColor: BeeColors.surface,
                      onSelected: (_) {
                        setState(() => _statusFilter = entry.$1);
                        _load();
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: BeeColors.navy))
                : _error != null
                    ? ErrorRetryView(message: _error!, onRetry: _load)
                    : _orders.isEmpty
                        ? const EmptyStateView(
                            icon: Icons.local_shipping_outlined,
                            title: 'No orders found',
                            subtitle: 'Orders placed with your connected distributors appear here.',
                          )
                        : RefreshIndicator(
                            color: BeeColors.navy,
                            onRefresh: _load,
                            child: ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: _orders.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final o = _orders[index];
                                final status = asString(o['status']);
                                final items = asMapList(o['items']);
                                final otp = asString(o['delivery_otp']);

                                return BeeCard(
                                  padding: const EdgeInsets.all(14),
                                  borderColor: status == 'out_for_delivery'
                                      ? BeeColors.honey
                                      : BeeColors.border,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              asString(o['order_number']),
                                              style: BeeTypography.heading(size: 15.5),
                                            ),
                                          ),
                                          StatusBadge(status: status),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${asString(o['distributor_name'])} • ${asString(o['payment_method']).toUpperCase()} • ${asString(o['created_at_human'])}',
                                        style: BeeTypography.body(size: 12, color: BeeColors.textSecondary),
                                      ),
                                      if (status == 'out_for_delivery' && otp.isNotEmpty) ...[
                                        const SizedBox(height: 10),
                                        Builder(
                                          builder: (_) {
                                            final qrPayload = asString(o['delivery_qr_payload']).isNotEmpty
                                                ? asString(o['delivery_qr_payload'])
                                                : 'BEE2BIX-DELIVERY|${asString(o['order_number'])}|$otp';
                                            return InkWell(
                                              onTap: () => showDeliveryQrDialog(
                                                context,
                                                orderNumber: asString(o['order_number']),
                                                otp: otp,
                                                payload: qrPayload,
                                                distributorName: asString(o['distributor_name']),
                                              ),
                                              borderRadius: BorderRadius.circular(14),
                                              child: Container(
                                                padding: const EdgeInsets.all(10),
                                                decoration: BoxDecoration(
                                                  color: BeeColors.honeySoft,
                                                  borderRadius: BorderRadius.circular(14),
                                                  border: Border.all(color: BeeColors.honey),
                                                ),
                                                child: Row(
                                                  children: [
                                                    BeeQrWidget(data: qrPayload, size: 68, padding: 5),
                                                    const SizedBox(width: 12),
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                        children: [
                                                          Text(
                                                            'DELIVERY OTP & QR CODE',
                                                            style: BeeTypography.heading(
                                                              size: 10,
                                                              color: BeeColors.honeyDark,
                                                              letterSpacing: 0.6,
                                                            ),
                                                          ),
                                                          const SizedBox(height: 2),
                                                          Text(
                                                            'OTP: $otp',
                                                            style: BeeTypography.heading(
                                                              size: 16,
                                                              color: BeeColors.navyDark,
                                                              letterSpacing: 1.4,
                                                            ),
                                                          ),
                                                          if (asString(o['sales_rep_name']).isNotEmpty)
                                                            Text(
                                                              'Driver: ${asString(o['sales_rep_name'])}',
                                                              style: BeeTypography.body(
                                                                size: 11.5,
                                                                color: BeeColors.textSecondary,
                                                              ),
                                                            ),
                                                          const SizedBox(height: 2),
                                                          Text(
                                                            'Tap to enlarge QR for driver scan →',
                                                            style: BeeTypography.body(
                                                              size: 11,
                                                              weight: FontWeight.w600,
                                                              color: BeeColors.navy,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                      const Divider(height: 18),
                                      ...items.map((item) => Padding(
                                            padding: const EdgeInsets.only(bottom: 4),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    '${asString(item['product_name'])} × ${formatQty(asDouble(item['quantity']))}',
                                                    style: BeeTypography.body(size: 12.5),
                                                  ),
                                                ),
                                                Text(
                                                  formatLkr(asDouble(item['line_total'])),
                                                  style: BeeTypography.body(size: 12.5, weight: FontWeight.w600),
                                                ),
                                              ],
                                            ),
                                          )),
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('Total Payable', style: BeeTypography.body(size: 12.5, color: BeeColors.textSecondary)),
                                          Text(
                                            formatLkr(asDouble(o['total_amount'])),
                                            style: BeeTypography.heading(size: 16),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          if (status == 'out_for_delivery')
                                            ElevatedButton.icon(
                                              onPressed: () => _markReceived(asInt(o['id']), asString(o['order_number'])),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: BeeColors.emerald,
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                minimumSize: Size.zero,
                                              ),
                                              icon: const Icon(Icons.check_circle_rounded, size: 16),
                                              label: const Text('Mark as Received'),
                                            ),
                                          if (status != 'cancelled' && asString(o['payment_status']) != 'paid')
                                            ElevatedButton.icon(
                                              onPressed: () async {
                                                final ok = await showShopPaymentModal(
                                                  context,
                                                  distributors: _distributors,
                                                  orders: _orders,
                                                  initialDistributorId: asInt(o['distributor_id']),
                                                  initialOrderId: asInt(o['id']),
                                                  initialAmount: asDouble(o['total_amount']),
                                                );
                                                if (ok) {
                                                  widget.onDataChanged();
                                                  _load();
                                                }
                                              },
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: BeeColors.navy,
                                                foregroundColor: Colors.white,
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                minimumSize: Size.zero,
                                              ),
                                              icon: const Icon(Icons.payments_rounded, size: 16, color: BeeColors.honey),
                                              label: const Text('Pay / Upload Slip'),
                                            ),
                                          if (asString(o['invoice_number']).isNotEmpty)
                                            OutlinedButton.icon(
                                              onPressed: () {
                                                final user = widget.authController.user;
                                                Navigator.of(context).push(
                                                  MaterialPageRoute<void>(
                                                    builder: (_) => InvoicePreviewScreen(
                                                      order: o,
                                                      shopName: user?.displayShopName ?? 'Retail Shop',
                                                      shopOwnerName: user?.name,
                                                      shopPhone: user?.phone,
                                                      shopEmail: user?.email,
                                                      shopLocation: user?.location,
                                                    ),
                                                  ),
                                                );
                                              },
                                              style: OutlinedButton.styleFrom(
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                minimumSize: Size.zero,
                                              ),
                                              icon: const Icon(Icons.description_outlined, size: 16),
                                              label: const Text('View Invoice'),
                                            ),
                                          if (status == 'pending')
                                            OutlinedButton.icon(
                                              onPressed: () => _cancelOrder(asInt(o['id']), asString(o['order_number'])),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: BeeColors.rose,
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                minimumSize: Size.zero,
                                              ),
                                              icon: const Icon(Icons.cancel_outlined, size: 16),
                                              label: const Text('Cancel'),
                                            ),
                                          OutlinedButton.icon(
                                            onPressed: () {
                                              Navigator.pop(context);
                                              widget.onReorder(o);
                                            },
                                            style: OutlinedButton.styleFrom(
                                              backgroundColor: BeeColors.honeySoft,
                                              side: const BorderSide(color: BeeColors.honey),
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                              minimumSize: Size.zero,
                                            ),
                                            icon: const Icon(Icons.replay_rounded, size: 16, color: BeeColors.navyDark),
                                            label: Text(
                                              'Re-order',
                                              style: BeeTypography.heading(size: 12, color: BeeColors.navyDark),
                                            ),
                                          ),
                                        ],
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
    );
  }
}
