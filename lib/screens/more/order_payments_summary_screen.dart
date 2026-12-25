import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api/bee2bix_api.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/theme/bee2bix_theme.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/bee2bix_widgets.dart';
import '../shared/invoice_preview_screen.dart';

class OrderPaymentsSummaryScreen extends StatefulWidget {
  const OrderPaymentsSummaryScreen({super.key, required this.authController});

  final AuthController authController;

  @override
  State<OrderPaymentsSummaryScreen> createState() => _OrderPaymentsSummaryScreenState();
}

class _OrderPaymentsSummaryScreenState extends State<OrderPaymentsSummaryScreen> {
  bool _loading = true;
  String? _error;
  String _distributorId = 'all';
  String _period = 'all';
  DateTimeRange? _customRange;
  Map<String, dynamic> _data = {};

  static const _periods = [
    ('all', 'All Time'),
    ('today', 'Today'),
    ('week', 'Weekly'),
    ('month', 'Monthly'),
    ('year', 'Annually'),
    ('custom', 'Custom'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final initial = _customRange ??
        DateTimeRange(
          start: now.subtract(const Duration(days: 29)),
          end: now,
        );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024, 1, 1),
      lastDate: now.add(const Duration(days: 1)),
      initialDateRange: initial,
      helpText: 'Select Date Range',
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: BeeColors.navy,
            onPrimary: Colors.white,
            secondary: BeeColors.honey,
            surface: BeeColors.white,
            onSurface: BeeColors.navyDark,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _customRange = picked;
      _period = 'custom';
    });
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final fmt = DateFormat('yyyy-MM-dd');
      final res = await Bee2BixApi.instance.orderPaymentsSummary(
        distributorId: _distributorId,
        period: _period,
        from: _period == 'custom' && _customRange != null
            ? fmt.format(_customRange!.start)
            : null,
        to: _period == 'custom' && _customRange != null
            ? fmt.format(_customRange!.end)
            : null,
      );
      if (!mounted) return;
      setState(() {
        _data = res;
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

  Future<void> _openOrderInvoice(Map<String, dynamic> summaryOrder) async {
    final orderId = asInt(summaryOrder['id']);
    Map<String, dynamic> fullOrder = summaryOrder;
    try {
      final res = await Bee2BixApi.instance.shopOrders();
      final match = asMapList(res['orders'])
          .where((o) => asInt(o['id']) == orderId)
          .firstOrNull;
      if (match != null) fullOrder = match;
    } catch (_) {}

    if (!mounted) return;
    final user = widget.authController.user;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InvoicePreviewScreen(
          order: fullOrder,
          shopName: user?.displayShopName ?? 'Retail Shop',
          shopOwnerName: user?.name,
          shopPhone: user?.phone,
          shopEmail: user?.email,
          shopLocation: user?.location,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = asMap(_data['summary']);
    final distributors = asMapList(_data['distributors']);
    final breakdown = asMapList(_data['distributor_breakdown']);
    final orders = asMapList(_data['orders']);

    return Scaffold(
      appBar: AppBar(title: const Text('Order Payments Summary')),
      body: Column(
        children: [
          Container(
            color: BeeColors.white,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              children: [
                if (distributors.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: _distributorId,
                    decoration: const InputDecoration(
                      labelText: 'Distributor Scope',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(value: 'all', child: Text('All Distributors')),
                      ...distributors.map((d) => DropdownMenuItem(
                            value: asInt(d['distributor_id']).toString(),
                            child: Text(asString(d['business_name'])),
                          )),
                    ],
                    onChanged: (v) {
                      setState(() => _distributorId = v ?? 'all');
                      _load();
                    },
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: _periods.map((p) {
                      final sel = _period == p.$1;
                      final isCustom = p.$1 == 'custom';
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          avatar: isCustom
                              ? Icon(
                                  Icons.date_range_rounded,
                                  size: 15,
                                  color: sel ? BeeColors.honey : BeeColors.navy,
                                )
                              : null,
                          label: Text(
                            p.$2,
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
                            if (isCustom) {
                              _pickCustomRange();
                            } else {
                              setState(() => _period = p.$1);
                              _load();
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                if (_period == 'custom' && _customRange != null) ...[
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _pickCustomRange,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: BeeColors.honeySoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: BeeColors.honey),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today_rounded, size: 14, color: BeeColors.navyDark),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${DateFormat('MMM d, yyyy').format(_customRange!.start)}  –  ${DateFormat('MMM d, yyyy').format(_customRange!.end)}',
                              style: BeeTypography.heading(size: 12, color: BeeColors.navyDark),
                            ),
                          ),
                          Text(
                            'Change',
                            style: BeeTypography.body(
                              size: 11.5,
                              weight: FontWeight.w700,
                              color: BeeColors.navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: BeeColors.navy))
                : _error != null
                    ? ErrorRetryView(message: _error!, onRetry: _load)
                    : RefreshIndicator(
                        color: BeeColors.navy,
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            // Highlight Settlement Banner
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [BeeColors.navyDark, BeeColors.navy],
                                ),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${asString(_data['selected_distributor_name'], 'All Distributors')} • ${asString(_data['period_label'], 'All Time')}',
                                          style: BeeTypography.body(size: 11.5, color: BeeColors.honeyLight),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          formatLkr(asDouble(summary['total_ordered_amount'])),
                                          style: BeeTypography.heading(size: 22, color: Colors.white),
                                        ),
                                        Text(
                                          '${asInt(summary['total_orders'])} order(s) • Paid ${formatLkr(asDouble(summary['total_paid_amount']))}',
                                          style: BeeTypography.body(size: 12, color: BeeColors.lightGrey),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: BeeColors.honey,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          '${formatQty(asDouble(summary['settlement_rate_pct']))}%',
                                          style: BeeTypography.heading(size: 18, color: BeeColors.navyDark),
                                        ),
                                        Text(
                                          'Settled',
                                          style: BeeTypography.body(size: 10, weight: FontWeight.w700, color: BeeColors.navyDark),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: KpiTile(
                                    label: 'Approved Paid',
                                    value: formatLkr(asDouble(summary['total_paid_amount']), compact: true),
                                    valueColor: BeeColors.emerald,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: KpiTile(
                                    label: 'Outstanding Due',
                                    value: formatLkr(asDouble(summary['outstanding_credit_balance']), compact: true),
                                    valueColor: BeeColors.amber,
                                  ),
                                ),
                              ],
                            ),

                            if (breakdown.isNotEmpty) ...[
                              const SizedBox(height: 18),
                              const SectionHeader(title: 'Distributor Breakdown'),
                              const SizedBox(height: 8),
                              ...breakdown.map((b) => Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: BeeCard(
                                      padding: const EdgeInsets.all(12),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(asString(b['business_name']), style: BeeTypography.heading(size: 14)),
                                                Text(
                                                  '${asInt(b['orders_count'])} orders • Ordered ${formatLkr(asDouble(b['total_ordered']), compact: true)}',
                                                  style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                'Due ${formatLkr(asDouble(b['credit_balance']), compact: true)}',
                                                style: BeeTypography.heading(size: 13, color: BeeColors.amber),
                                              ),
                                              Text(
                                                'Slips ${formatLkr(asDouble(b['approved_payments']), compact: true)}',
                                                style: BeeTypography.body(size: 11, color: BeeColors.emerald),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  )),
                            ],

                            const SizedBox(height: 18),
                            SectionHeader(title: 'Order-wise Payment Details (${orders.length})'),
                            const SizedBox(height: 8),
                            ...orders.map((o) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: BeeCard(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(asString(o['order_number']), style: BeeTypography.heading(size: 14)),
                                            ),
                                            StatusBadge(status: asString(o['payment_status'])),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${asString(o['distributor_name'])} • ${asString(o['payment_method']).toUpperCase()} • ${asString(o['created_at_human'])}',
                                          style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text('Total: ${formatLkr(asDouble(o['total_amount']), compact: true)}', style: BeeTypography.body(size: 12, weight: FontWeight.w600)),
                                            Text('Paid: ${formatLkr(asDouble(o['paid_amount']), compact: true)}', style: BeeTypography.body(size: 12, weight: FontWeight.w600, color: BeeColors.emerald)),
                                            Text('Due: ${formatLkr(asDouble(o['balance_due']), compact: true)}', style: BeeTypography.body(size: 12, weight: FontWeight.w600, color: BeeColors.amber)),
                                          ],
                                        ),
                                        if (asString(o['invoice_number']).isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Align(
                                            alignment: Alignment.centerRight,
                                            child: OutlinedButton.icon(
                                              onPressed: () => _openOrderInvoice(o),
                                              style: OutlinedButton.styleFrom(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                                minimumSize: Size.zero,
                                              ),
                                              icon: const Icon(Icons.description_outlined, size: 15),
                                              label: Text(
                                                'Invoice (${asString(o['invoice_number'])})',
                                                style: BeeTypography.heading(size: 11.5),
                                              ),
                                            ),
                                          ),
                                        ],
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
    );
  }
}
