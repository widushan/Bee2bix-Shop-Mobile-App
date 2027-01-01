import 'package:flutter/material.dart';

import '../../core/api/bee2bix_api.dart';
import '../../core/theme/bee2bix_theme.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/bee2bix_widgets.dart';
import '../../widgets/bee_qr_widget.dart';

class DashboardTab extends StatefulWidget {
  const DashboardTab({
    super.key,
    required this.onOpenDistributorCatalog,
    required this.onSwitchTab,
    required this.onInspectExpiringStock,
    required this.onOpenOrders,
    required this.onOpenPayments,
    required this.onOpenAccounts,
    required this.onReorderOrder,
    required this.onViewInvoice,
    required this.onViewPosBillNumber,
  });

  final void Function(int distributorId) onOpenDistributorCatalog;
  final void Function(int tabIndex) onSwitchTab;
  final VoidCallback onInspectExpiringStock;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenPayments;
  final VoidCallback onOpenAccounts;
  final void Function(Map<String, dynamic> order) onReorderOrder;
  final void Function(Map<String, dynamic> order) onViewInvoice;
  final void Function(String billNumber) onViewPosBillNumber;

  @override
  State<DashboardTab> createState() => DashboardTabState();
}

class DashboardTabState extends State<DashboardTab> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = {};

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    if (_data.isEmpty) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await Bee2BixApi.instance.shopOverview();
      if (!mounted) return;
      setState(() {
        _data = res;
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

  Future<void> _confirmReceived(int orderId) async {
    try {
      final res = await Bee2BixApi.instance.confirmOrderReceived(orderId);
      if (!mounted) return;
      showBeeSnack(context, asString(res['message'], 'Order marked as received!'));
      refresh();
    } on ApiException catch (e) {
      if (!mounted) return;
      await refresh();
      if (!mounted) return;
      final stillIncoming = asMapList(_data['deliveries_today'])
          .any((d) => asInt(d['id']) == orderId);
      if (!stillIncoming && e.statusCode == 422) {
        showBeeSnack(
          context,
          'Delivery was already confirmed by the Sales Rep and synced to your stock!',
        );
      } else {
        showBeeSnack(context, e.message, isError: true);
      }
    } catch (e) {
      if (!mounted) return;
      refresh();
      showBeeSnack(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _data.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: BeeColors.navy),
      );
    }

    if (_error != null && _data.isEmpty) {
      return ErrorRetryView(message: _error!, onRetry: refresh);
    }

    final summary = asMap(_data['summary']);
    final distributors = asMapList(_data['distributors']);
    final deliveriesToday = asMapList(_data['deliveries_today']);
    final expiryAlerts = asMap(_data['expiry_alerts']);
    final posTrend = asMapList(_data['pos_7day_trend']);
    final recentOrders = asMapList(_data['recent_orders']);
    final watchlist = asMapList(_data['stock_watchlist']);
    final recentPos = asMapList(_data['recent_pos_sales']);

    return RefreshIndicator(
      color: BeeColors.navy,
      backgroundColor: BeeColors.white,
      onRefresh: refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          // Incoming Wholesale Deliveries Today Alert Banner
          if (deliveriesToday.isNotEmpty) ...[
            _IncomingDeliveriesCard(
              deliveries: deliveriesToday,
              onMarkReceived: _confirmReceived,
              onViewOrders: widget.onOpenOrders,
            ),
            const SizedBox(height: 16),
          ],

          // Shelf Stock Expiry Alert Banner (<= 2 Months)
          if (asInt(expiryAlerts['total_alert_count']) > 0) ...[
            _ShelfExpiryAlertCard(
              expiryAlerts: expiryAlerts,
              onInspectExpiring: widget.onInspectExpiringStock,
            ),
            const SizedBox(height: 16),
          ],

          // Quick Actions Row
          Row(
            children: [
              _QuickActionTile(
                icon: Icons.point_of_sale_rounded,
                label: 'POS Bill',
                bg: BeeColors.honey,
                fg: BeeColors.navyDark,
                onTap: () => widget.onSwitchTab(3),
              ),
              const SizedBox(width: 10),
              _QuickActionTile(
                icon: Icons.shopping_bag_rounded,
                label: 'Order',
                bg: BeeColors.navy,
                fg: Colors.white,
                onTap: () => widget.onSwitchTab(1),
              ),
              const SizedBox(width: 10),
              _QuickActionTile(
                icon: Icons.receipt_long_rounded,
                label: 'Pay Slip',
                bg: BeeColors.white,
                fg: BeeColors.navy,
                bordered: true,
                onTap: widget.onOpenPayments,
              ),
              const SizedBox(width: 10),
              _QuickActionTile(
                icon: Icons.account_balance_wallet_rounded,
                label: 'Accounts',
                bg: BeeColors.white,
                fg: BeeColors.navy,
                bordered: true,
                onTap: widget.onOpenAccounts,
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 2x2 KPI Grid
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.38,
            children: [
              KpiTile(
                label: "Today's POS Sales",
                value: formatLkr(asDouble(summary['today_pos_revenue']), compact: true),
                subtitle:
                    '${asInt(summary['today_pos_bills'])} bill(s) • Profit ${formatLkr(asDouble(summary['today_pos_profit']), compact: true)}',
                valueColor: BeeColors.emerald,
                icon: Icons.point_of_sale_rounded,
                iconBg: BeeColors.emeraldSoft,
                iconColor: BeeColors.emerald,
                onTap: () => widget.onSwitchTab(3),
              ),
              KpiTile(
                label: 'Available Credit',
                value: formatLkr(asDouble(summary['total_available_credit']), compact: true),
                subtitle:
                    'Used: ${formatLkr(asDouble(summary['total_credit_used']), compact: true)}',
                valueColor: BeeColors.navy,
                icon: Icons.credit_score_rounded,
                iconBg: BeeColors.honeySoft,
                iconColor: BeeColors.honeyDark,
                onTap: widget.onOpenPayments,
              ),
              KpiTile(
                label: 'Shelf Stock SKUs',
                value: '${asInt(summary['shop_products_count'])} items',
                subtitle: asInt(summary['low_stock_count']) > 0
                    ? '${asInt(summary['low_stock_count'])} low stock alert'
                    : '${formatQty(asDouble(summary['total_shelf_units']))} total units',
                valueColor: asInt(summary['low_stock_count']) > 0 ? BeeColors.amber : BeeColors.navy,
                icon: Icons.inventory_2_rounded,
                iconBg: asInt(summary['low_stock_count']) > 0 ? BeeColors.amberSoft : BeeColors.lightGrey,
                iconColor: asInt(summary['low_stock_count']) > 0 ? BeeColors.amber : BeeColors.navy,
                onTap: () => widget.onSwitchTab(2),
              ),
              KpiTile(
                label: 'Month Net Profit',
                value: formatLkr(asDouble(summary['month_net_profit']), compact: true),
                subtitle:
                    'Rev ${formatLkr(asDouble(summary['month_pos_revenue']), compact: true)}',
                valueColor: asDouble(summary['month_net_profit']) >= 0
                    ? BeeColors.emerald
                    : BeeColors.rose,
                icon: Icons.trending_up_rounded,
                iconBg: BeeColors.skySoft,
                iconColor: BeeColors.sky,
                onTap: widget.onOpenAccounts,
              ),
            ],
          ),

          if (posTrend.isNotEmpty) ...[
            const SizedBox(height: 16),
            _Pos7DayTrendCard(
              trend: posTrend,
              onOpenPos: () => widget.onSwitchTab(3),
            ),
          ],

          const SizedBox(height: 22),

          // Connected Distributors Strip
          SectionHeader(
            title: 'Connected Distributors (${distributors.length})',
            actionLabel: 'Browse All',
            onAction: () => widget.onSwitchTab(1),
          ),
          const SizedBox(height: 10),
          if (distributors.isEmpty)
            BeeCard(
              child: Text(
                'No distributors linked yet. Once a distributor adds your shop email, they will appear here.',
                style: BeeTypography.body(size: 13, color: BeeColors.textSecondary),
              ),
            )
          else
            SizedBox(
              height: 138,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: distributors.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final d = distributors[index];
                  final approved = asString(d['shop_status']) == 'approved';
                  return SizedBox(
                    width: 245,
                    child: BeeCard(
                      padding: const EdgeInsets.all(14),
                      onTap: approved
                          ? () => widget.onOpenDistributorCatalog(asInt(d['distributor_id']))
                          : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              BeeNetworkAvatar(
                                imageUrl: d['business_logo']?.toString(),
                                fallbackText: asString(d['business_name'], 'DT'),
                                size: 40,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      asString(d['business_name']),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: BeeTypography.heading(size: 14.5),
                                    ),
                                    Text(
                                      '${asInt(d['in_stock_count'])} in-stock items',
                                      style: BeeTypography.body(
                                        size: 11,
                                        color: BeeColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              StatusBadge(status: asString(d['shop_status'])),
                            ],
                          ),
                          const Spacer(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Available Credit',
                                    style: BeeTypography.body(size: 10.5, color: BeeColors.textMuted),
                                  ),
                                  Text(
                                    formatLkr(asDouble(d['available_credit']), compact: true),
                                    style: BeeTypography.heading(
                                      size: 14,
                                      color: BeeColors.emerald,
                                    ),
                                  ),
                                ],
                              ),
                              if (approved)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: BeeColors.navy,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'Order →',
                                    style: BeeTypography.heading(
                                      size: 11.5,
                                      color: BeeColors.honey,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

          // Low Stock Watchlist
          if (watchlist.isNotEmpty) ...[
            const SizedBox(height: 22),
            SectionHeader(
              title: 'Shelf Stock Watchlist',
              actionLabel: 'My Stock',
              onAction: () => widget.onSwitchTab(2),
            ),
            const SizedBox(height: 10),
            BeeCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: watchlist.take(4).map((item) {
                  final isLow = asBool(item['is_low_stock']);
                  final bestDist = asMap(item['best_distributor']);
                  return ListTile(
                    dense: true,
                    leading: BeeNetworkAvatar(
                      imageUrl: item['image']?.toString(),
                      fallbackText: asString(item['name'], 'PR'),
                      size: 38,
                      radius: 10,
                    ),
                    title: Text(
                      asString(item['name']),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BeeTypography.body(size: 13, weight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      bestDist.isNotEmpty
                          ? 'Best: ${asString(bestDist['distributor_name'])} • ${formatLkr(asDouble(bestDist['wholesale_price']))}'
                          : 'Retail: ${formatLkr(asDouble(item['retail_price']))}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isLow ? BeeColors.roseSoft : BeeColors.emeraldSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        asString(
                          item['stock_breakdown'],
                          '${formatQty(asDouble(item['stock_quantity']))} left',
                        ),
                        style: BeeTypography.heading(
                          size: 11.5,
                          color: isLow ? BeeColors.rose : BeeColors.emerald,
                        ),
                      ),
                    ),
                    onTap: () => widget.onSwitchTab(2),
                  );
                }).toList(),
              ),
            ),
          ],

          // Recent Wholesale Orders + 1-Click Re-order
          const SizedBox(height: 22),
          SectionHeader(
            title: 'Recent Wholesale Orders',
            actionLabel: 'View All',
            onAction: widget.onOpenOrders,
          ),
          const SizedBox(height: 10),
          if (recentOrders.isEmpty)
            BeeCard(
              child: Text(
                'No wholesale orders yet. Tap "Order" below to browse your distributors.',
                style: BeeTypography.body(size: 13, color: BeeColors.textSecondary),
              ),
            )
          else
            ...recentOrders.map((order) {
              final items = asMapList(order['items']);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: BeeCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  asString(order['order_number']),
                                  style: BeeTypography.heading(size: 14),
                                ),
                                const SizedBox(width: 8),
                                StatusBadge(status: asString(order['status'])),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${asString(order['distributor_name'])} • ${items.length} item(s) • ${asString(order['payment_method']).toUpperCase()}',
                              style: BeeTypography.body(size: 12, color: BeeColors.textSecondary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${formatLkr(asDouble(order['total_amount']))} • ${asString(order['created_at_human'])}',
                              style: BeeTypography.body(
                                size: 12,
                                weight: FontWeight.w600,
                                color: BeeColors.navy,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (asString(order['invoice_number']).isNotEmpty) ...[
                            OutlinedButton.icon(
                              onPressed: () => widget.onViewInvoice(order),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: Size.zero,
                              ),
                              icon: const Icon(Icons.description_outlined, size: 15),
                              label: Text('Invoice', style: BeeTypography.heading(size: 11.5)),
                            ),
                            const SizedBox(height: 6),
                          ],
                          OutlinedButton.icon(
                            onPressed: () => widget.onReorderOrder(order),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: BeeColors.honeySoft,
                              side: const BorderSide(color: BeeColors.honey),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              minimumSize: Size.zero,
                            ),
                            icon: const Icon(Icons.replay_rounded, size: 15, color: BeeColors.navyDark),
                            label: Text(
                              'Re-order',
                              style: BeeTypography.heading(size: 11.5, color: BeeColors.navyDark),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),

          // Recent POS Bills
          if (recentPos.isNotEmpty) ...[
            const SizedBox(height: 12),
            SectionHeader(
              title: 'Recent POS Bills',
              actionLabel: 'Open POS',
              onAction: () => widget.onSwitchTab(3),
            ),
            const SizedBox(height: 10),
            BeeCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: recentPos.take(4).map((bill) {
                  return ListTile(
                    dense: true,
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: BeeColors.lightGrey,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.receipt_rounded, color: BeeColors.navy, size: 20),
                    ),
                    title: Text(
                      asString(bill['bill_number']),
                      style: BeeTypography.heading(size: 13.5),
                    ),
                    subtitle: Text(
                      '${asString(bill['customer_name'], 'Walk-in')} • ${asInt(bill['items_count'])} item(s) • ${asString(bill['sold_at_human'])}',
                      style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatLkr(asDouble(bill['total_amount'])),
                          style: BeeTypography.heading(size: 13, color: BeeColors.navy),
                        ),
                        Text(
                          '+${formatLkr(asDouble(bill['profit_total']), compact: true)}',
                          style: BeeTypography.body(
                            size: 10.5,
                            weight: FontWeight.w600,
                            color: BeeColors.emerald,
                          ),
                        ),
                      ],
                    ),
                    onTap: () => widget.onViewPosBillNumber(asString(bill['bill_number'])),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
    required this.onTap,
    this.bordered = false,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: bordered ? Border.all(color: BeeColors.border) : null,
            boxShadow: [
              BoxShadow(
                color: BeeColors.navy.withValues(alpha: 0.06),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: fg),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BeeTypography.heading(size: 11.5, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IncomingDeliveriesCard extends StatelessWidget {
  const _IncomingDeliveriesCard({
    required this.deliveries,
    required this.onMarkReceived,
    required this.onViewOrders,
  });

  final List<Map<String, dynamic>> deliveries;
  final void Function(int orderId) onMarkReceived;
  final VoidCallback onViewOrders;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [BeeColors.navyDark, BeeColors.navy],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: BeeColors.honey, width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: BeeColors.honey,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.local_shipping_rounded, color: BeeColors.navyDark, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Incoming Wholesale Deliveries Today',
                      style: BeeTypography.heading(size: 14.5, color: Colors.white),
                    ),
                    Text(
                      '${deliveries.length} lorry order(s) out for delivery',
                      style: BeeTypography.body(size: 11.5, color: BeeColors.honeyLight),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...deliveries.take(2).map((o) {
            final otp = asString(o['delivery_otp']);
            return Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${asString(o['order_number'])} • ${asString(o['distributor_name'])}',
                          style: BeeTypography.heading(size: 13, color: Colors.white),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${formatLkr(asDouble(o['total_amount']))}${otp.isNotEmpty ? ' • OTP: $otp' : ''}',
                          style: BeeTypography.body(
                            size: 12,
                            weight: FontWeight.w600,
                            color: BeeColors.honey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (otp.isNotEmpty) ...[
                    OutlinedButton(
                      onPressed: () {
                        final orderNo = asString(o['order_number']);
                        showDeliveryQrDialog(
                          context,
                          orderNumber: orderNo,
                          otp: otp,
                          payload: 'BEE2BIX-DELIVERY|$orderNo|$otp',
                          distributorName: asString(o['distributor_name']),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: BeeColors.honey,
                        side: const BorderSide(color: BeeColors.honey),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        minimumSize: Size.zero,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.qr_code_2_rounded, size: 16),
                          SizedBox(width: 4),
                          Text('QR'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  ElevatedButton(
                    onPressed: () => onMarkReceived(asInt(o['id'])),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: BeeColors.honey,
                      foregroundColor: BeeColors.navyDark,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      minimumSize: Size.zero,
                    ),
                    child: const Text('Received'),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _Pos7DayTrendCard extends StatefulWidget {
  const _Pos7DayTrendCard({
    required this.trend,
    required this.onOpenPos,
  });

  final List<Map<String, dynamic>> trend;
  final VoidCallback onOpenPos;

  @override
  State<_Pos7DayTrendCard> createState() => _Pos7DayTrendCardState();
}

class _Pos7DayTrendCardState extends State<_Pos7DayTrendCard> {
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.trend.isNotEmpty ? widget.trend.length - 1 : 0;
  }

  @override
  void didUpdateWidget(covariant _Pos7DayTrendCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedIndex >= widget.trend.length) {
      _selectedIndex = widget.trend.isNotEmpty ? widget.trend.length - 1 : 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final total7dRev = widget.trend.fold<double>(0, (s, d) => s + asDouble(d['revenue']));
    final total7dProfit = widget.trend.fold<double>(0, (s, d) => s + asDouble(d['profit']));
    final maxRev = widget.trend.fold<double>(
      1,
      (m, d) => asDouble(d['revenue']) > m ? asDouble(d['revenue']) : m,
    );
    final selected = widget.trend[_selectedIndex];

    return BeeCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: BeeColors.honeySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.bar_chart_rounded, size: 18, color: BeeColors.navy),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('7-Day POS Sales Trend', style: BeeTypography.heading(size: 14)),
                    Text(
                      '7d Rev ${formatLkr(total7dRev, compact: true)} • Profit ${formatLkr(total7dProfit, compact: true)}',
                      style: BeeTypography.body(size: 11, color: BeeColors.textSecondary),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: widget.onOpenPos,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                ),
                child: Text(
                  'POS →',
                  style: BeeTypography.heading(size: 12, color: BeeColors.navy),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 108,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(widget.trend.length, (i) {
                final day = widget.trend[i];
                final rev = asDouble(day['revenue']);
                final ratio = rev <= 0 ? 0.0 : (rev / maxRev).clamp(0.08, 1.0);
                final barHeight = rev <= 0 ? 6.0 : (ratio * 72.0);
                final isSelected = i == _selectedIndex;
                final rawLabel = asString(day['label']);
                final shortLabel = rawLabel.split(' ').first;

                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _selectedIndex = i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (rev > 0)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              formatLkr(rev, compact: true).replaceAll('LKR ', ''),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: BeeTypography.body(
                                size: 9,
                                weight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected ? BeeColors.navyDark : BeeColors.textMuted,
                              ),
                            ),
                          ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: isSelected ? 22 : 16,
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: rev <= 0
                                ? BeeColors.lightGrey
                                : isSelected
                                    ? BeeColors.honey
                                    : BeeColors.navy,
                            borderRadius: BorderRadius.circular(6),
                            border: isSelected && rev > 0
                                ? Border.all(color: BeeColors.navy, width: 1.2)
                                : null,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          shortLabel,
                          style: BeeTypography.body(
                            size: 10,
                            weight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected ? BeeColors.navyDark : BeeColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: BeeColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BeeColors.border),
            ),
            child: Row(
              children: [
                Text(
                  asString(selected['label']),
                  style: BeeTypography.heading(size: 12, color: BeeColors.navy),
                ),
                const SizedBox(width: 8),
                Text(
                  '• ${asInt(selected['bills'])} bill(s)',
                  style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                ),
                const Spacer(),
                Text(
                  formatLkr(asDouble(selected['revenue'])),
                  style: BeeTypography.heading(size: 12.5, color: BeeColors.navy),
                ),
                const SizedBox(width: 8),
                Text(
                  '+${formatLkr(asDouble(selected['profit']), compact: true)}',
                  style: BeeTypography.heading(size: 11.5, color: BeeColors.emerald),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShelfExpiryAlertCard extends StatelessWidget {
  const _ShelfExpiryAlertCard({
    required this.expiryAlerts,
    required this.onInspectExpiring,
  });

  final Map<String, dynamic> expiryAlerts;
  final VoidCallback onInspectExpiring;

  @override
  Widget build(BuildContext context) {
    final total = asInt(expiryAlerts['total_alert_count']);
    final critical = asInt(expiryAlerts['critical_count']);
    final expired = asInt(expiryAlerts['expired_count']);
    final w1 = asInt(expiryAlerts['within_1_week']);
    final w2 = asInt(expiryAlerts['within_2_weeks']);
    final m1 = asInt(expiryAlerts['within_1_month']);
    final m2 = asInt(expiryAlerts['within_2_months']);
    final atRisk = asDouble(expiryAlerts['at_risk_value']);
    final urgent = asMapList(expiryAlerts['urgent_batches']);
    final isCrit = critical > 0;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isCrit
              ? const [BeeColors.navyDark, Color(0xFF4C1427)]
              : const [BeeColors.navyDark, BeeColors.navyLight],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isCrit ? BeeColors.rose : BeeColors.honey,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: BeeColors.navy.withValues(alpha: 0.16),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: isCrit ? BeeColors.rose : BeeColors.honey,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 13,
                      color: isCrit ? Colors.white : BeeColors.navyDark,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'SHELF EXPIRY ALERT',
                      style: BeeTypography.heading(
                        size: 10,
                        color: isCrit ? Colors.white : BeeColors.navyDark,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                '$total batch${total == 1 ? '' : 'es'} • ${formatLkr(atRisk, compact: true)}',
                style: BeeTypography.heading(size: 11.5, color: BeeColors.honey),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (expired > 0) _tierPill('Expired: $expired', const Color(0xFFFDA4AF)),
              if (w1 > 0) _tierPill('≤ 1 Week: $w1', const Color(0xFFFDA4AF)),
              if (w2 > 0) _tierPill('≤ 2 Weeks: $w2', const Color(0xFFFDBA74)),
              if (m1 > 0) _tierPill('≤ 1 Month: $m1', BeeColors.honey),
              if (m2 > 0) _tierPill('≤ 2 Months: $m2', const Color(0xFF7DD3FC)),
            ],
          ),
          if (urgent.isNotEmpty) ...[
            const SizedBox(height: 10),
            ...urgent.take(3).map((b) {
              final bucket = asString(b['bucket']);
              final accent = (bucket == 'expired' || bucket == '1_week')
                  ? const Color(0xFFFDA4AF)
                  : bucket == '2_weeks'
                      ? const Color(0xFFFDBA74)
                      : BeeColors.honey;
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            asString(b['product_name']),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: BeeTypography.heading(size: 12.5, color: Colors.white),
                          ),
                          Text(
                            '${asString(b['order_number'])} • Qty: ${formatQty(asDouble(b['remaining_quantity']))}',
                            style: BeeTypography.body(
                              size: 10.5,
                              color: BeeColors.lightGrey.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          asString(b['expiry_date']),
                          style: BeeTypography.heading(size: 11.5, color: accent),
                        ),
                        Text(
                          asString(b['short_label']),
                          style: BeeTypography.body(
                            size: 10,
                            weight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ],
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onInspectExpiring,
              style: ElevatedButton.styleFrom(
                backgroundColor: BeeColors.honey,
                foregroundColor: BeeColors.navyDark,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.inventory_2_rounded, size: 17),
              label: Text(
                'Inspect Expiring Stock',
                style: BeeTypography.heading(size: 12.5, color: BeeColors.navyDark),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tierPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.65)),
      ),
      child: Text(
        text,
        style: BeeTypography.heading(size: 10.5, color: color),
      ),
    );
  }
}
