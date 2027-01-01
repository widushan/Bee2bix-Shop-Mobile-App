import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api/bee2bix_api.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/theme/bee2bix_theme.dart';
import '../../core/utils/delivery_sound_player.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/bee2bix_widgets.dart';
import '../dashboard/dashboard_tab.dart';
import '../more/accounts_screen.dart';
import '../more/more_hub_tab.dart';
import '../more/order_payments_summary_screen.dart';
import '../more/orders_screen.dart';
import '../more/payments_screen.dart';
import '../more/profile_screen.dart';
import '../more/returns_screen.dart';
import '../order/catalog_order_tab.dart';
import '../pos/pos_tab.dart';
import '../shared/invoice_preview_screen.dart';
import '../shared/pos_receipt_screen.dart';
import '../stock/my_stock_tab.dart';

class ShopShell extends StatefulWidget {
  const ShopShell({super.key, required this.authController});

  final AuthController authController;

  @override
  State<ShopShell> createState() => _ShopShellState();
}

class _ShopShellState extends State<ShopShell> {
  int _tabIndex = 0;
  int _cartCount = 0;

  final _dashboardKey = GlobalKey<DashboardTabState>();
  final _catalogKey = GlobalKey<CatalogOrderTabState>();
  final _stockKey = GlobalKey<MyStockTabState>();
  final _posKey = GlobalKey<PosTabState>();

  Timer? _deliveryPulseTimer;
  Set<int> _knownDeliveryIds = {};
  bool _pulseInitialized = false;
  bool _soundAlertEnabled = true;

  static const _tabTitles = [
    'Dashboard',
    'Wholesale Order',
    'My Shelf Stock',
    'Counter POS',
    'More & Account',
  ];

  @override
  void initState() {
    super.initState();
    _initSoundAndPulse();
  }

  Future<void> _initSoundAndPulse() async {
    await DeliverySoundPlayer.instance.init();
    if (mounted) {
      setState(() => _soundAlertEnabled = DeliverySoundPlayer.instance.isEnabled);
    }
    _pollDeliveries();
    _deliveryPulseTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _pollDeliveries(),
    );
  }

  Future<void> _toggleSoundAlert() async {
    final next = !_soundAlertEnabled;
    await DeliverySoundPlayer.instance.setEnabled(next);
    if (!mounted) return;
    setState(() => _soundAlertEnabled = next);
    if (next) {
      await DeliverySoundPlayer.instance.playDeliveryAlert(force: true);
      if (mounted) showBeeSnack(context, 'Incoming delivery sound alerts enabled!');
    } else {
      showBeeSnack(context, 'Delivery sound alerts muted.');
    }
  }

  @override
  void dispose() {
    _deliveryPulseTimer?.cancel();
    super.dispose();
  }

  Future<void> _pollDeliveries() async {
    try {
      final res = await Bee2BixApi.instance.deliveriesPulse();
      final ids = (res['delivery_ids'] as List? ?? [])
          .map((e) => asInt(e))
          .where((id) => id > 0)
          .toSet();
      final latest = asMap(res['latest_delivery']);

      final newIds = ids.difference(_knownDeliveryIds);
      final completedIds = _knownDeliveryIds.difference(ids);

      if (_pulseInitialized && newIds.isNotEmpty && mounted) {
        final orderNo = asString(latest['order_number'], 'Wholesale Order');
        final dist = asString(latest['distributor_name'], 'Distributor');
        final otp = asString(latest['delivery_otp']);
        DeliverySoundPlayer.instance.playDeliveryAlert();
        showBeeSnack(
          context,
          'Incoming delivery from $dist ($orderNo)${otp.isNotEmpty ? ' • OTP: $otp' : ''}',
        );
        _dashboardKey.currentState?.refresh();
      } else if (_pulseInitialized && completedIds.isNotEmpty && mounted) {
        showBeeSnack(
          context,
          'Delivery confirmed! Your shelf stock has been updated.',
        );
        _dashboardKey.currentState?.refresh();
        _stockKey.currentState?.refresh();
      }
      _knownDeliveryIds = ids;
      _pulseInitialized = true;
    } catch (_) {
      // Quietly ignore background poll errors
    }
  }

  void _refreshActiveTab() {
    switch (_tabIndex) {
      case 0:
        _dashboardKey.currentState?.refresh();
      case 1:
        _catalogKey.currentState?.loadDistributors();
      case 2:
        _stockKey.currentState?.refresh();
      case 3:
        _posKey.currentState?.refresh();
      case 4:
        widget.authController.refreshProfile();
    }
  }

  void _openDistributorCatalog(int distributorId) {
    setState(() => _tabIndex = 1);
    _catalogKey.currentState?.openDistributor(distributorId);
  }

  void _handleReorder(Map<String, dynamic> order) {
    setState(() => _tabIndex = 1);
    _catalogKey.currentState?.preloadFromOrder(order);
  }

  void _openInvoicePreview(Map<String, dynamic> order) {
    final user = widget.authController.user;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InvoicePreviewScreen(
          order: order,
          shopName: user?.displayShopName ?? 'Retail Shop',
          shopOwnerName: user?.name,
          shopPhone: user?.phone,
          shopEmail: user?.email,
          shopLocation: user?.location,
        ),
      ),
    );
  }

  Future<void> _openPosBillByNumber(String billNumber) async {
    if (billNumber.trim().isEmpty) return;
    try {
      final res = await Bee2BixApi.instance.lookupPosBill(billNumber);
      if (!mounted) return;
      final user = widget.authController.user;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PosReceiptScreen(
            sale: asMap(res['sale']),
            shopName: user?.displayShopName ?? 'Retail Shop',
            shopLogoUrl: user?.shopLogoUrl,
            shopPhone: user?.phone,
            shopEmail: user?.email,
            shopLocation: user?.location,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      showBeeSnack(context, e.toString(), isError: true);
    }
  }

  void _openOrdersScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrdersScreen(
          authController: widget.authController,
          onReorder: _handleReorder,
          onDataChanged: () {
            _dashboardKey.currentState?.refresh();
            _stockKey.currentState?.refresh();
          },
        ),
      ),
    );
  }

  void _openPaymentsScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PaymentsScreen(
          onDataChanged: () => _dashboardKey.currentState?.refresh(),
        ),
      ),
    );
  }

  void _openPaymentsSummaryScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderPaymentsSummaryScreen(authController: widget.authController),
      ),
    );
  }

  void _openReturnsScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ReturnsScreen()),
    );
  }

  void _openAccountsScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AccountsScreen()),
    );
  }

  void _openProfileScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProfileScreen(authController: widget.authController),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.authController,
      builder: (context, _) {
        final user = widget.authController.user;

        return Scaffold(
          appBar: AppBar(
            backgroundColor: BeeColors.white,
            elevation: 0,
            titleSpacing: 16,
            title: Row(
              children: [
                BeeNetworkAvatar(
                  imageUrl: user?.shopLogoUrl,
                  fallbackText: user?.displayShopName ?? 'B2',
                  size: 34,
                  circular: true,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _tabIndex == 0
                            ? (user?.displayShopName ?? 'Bee2Bix Shop')
                            : _tabTitles[_tabIndex],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BeeTypography.heading(size: 16.5),
                      ),
                      Text(
                        _tabIndex == 0
                            ? 'Shop Owner Portal'
                            : (user?.displayShopName ?? 'Bee2Bix'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BeeTypography.body(
                          size: 11,
                          color: BeeColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: _soundAlertEnabled ? 'Delivery Sound Alert ON' : 'Delivery Sound Alert Muted',
                onPressed: _toggleSoundAlert,
                icon: Icon(
                  _soundAlertEnabled
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_off_outlined,
                  color: _soundAlertEnabled ? BeeColors.honeyDark : BeeColors.textMuted,
                  size: 22,
                ),
              ),
              IconButton(
                tooltip: 'My Orders',
                onPressed: _openOrdersScreen,
                icon: const Icon(Icons.local_shipping_outlined, color: BeeColors.navy, size: 22),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _refreshActiveTab,
                icon: const Icon(Icons.refresh_rounded, color: BeeColors.navy, size: 22),
              ),
              const SizedBox(width: 4),
            ],
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: BeeColors.border),
            ),
          ),
          body: IndexedStack(
            index: _tabIndex,
            children: [
              DashboardTab(
                key: _dashboardKey,
                onOpenDistributorCatalog: _openDistributorCatalog,
                onSwitchTab: (idx) {
                  if (idx == 2) {
                    _stockKey.currentState?.setFilter('all');
                  }
                  setState(() => _tabIndex = idx);
                },
                onInspectExpiringStock: () {
                  setState(() => _tabIndex = 2);
                  _stockKey.currentState?.setFilter('expiring');
                  _stockKey.currentState?.refresh();
                },
                onOpenOrders: _openOrdersScreen,
                onOpenPayments: _openPaymentsScreen,
                onOpenAccounts: _openAccountsScreen,
                onReorderOrder: _handleReorder,
                onViewInvoice: _openInvoicePreview,
                onViewPosBillNumber: _openPosBillByNumber,
              ),
              CatalogOrderTab(
                key: _catalogKey,
                onCartCountChanged: (count) => setState(() => _cartCount = count),
                onOrderPlaced: () => _dashboardKey.currentState?.refresh(),
              ),
              MyStockTab(
                key: _stockKey,
                onReorderFromDistributor: _openDistributorCatalog,
              ),
              PosTab(
                key: _posKey,
                authController: widget.authController,
                onSaleCompleted: () {
                  _dashboardKey.currentState?.refresh();
                  _stockKey.currentState?.refresh();
                },
              ),
              MoreHubTab(
                authController: widget.authController,
                onOpenOrders: _openOrdersScreen,
                onOpenPayments: _openPaymentsScreen,
                onOpenPaymentsSummary: _openPaymentsSummaryScreen,
                onOpenReturns: _openReturnsScreen,
                onOpenAccounts: _openAccountsScreen,
                onOpenProfile: _openProfileScreen,
              ),
            ],
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: BeeColors.white,
              border: const Border(top: BorderSide(color: BeeColors.border)),
              boxShadow: [
                BoxShadow(
                  color: BeeColors.navy.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: NavigationBar(
              selectedIndex: _tabIndex,
              backgroundColor: BeeColors.white,
              surfaceTintColor: Colors.transparent,
              indicatorColor: BeeColors.honey.withValues(alpha: 0.35),
              height: 68,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              onDestinationSelected: (index) => setState(() => _tabIndex = index),
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard_rounded, color: BeeColors.navy),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: _cartCount > 0,
                    backgroundColor: BeeColors.navy,
                    textColor: BeeColors.honey,
                    label: Text('$_cartCount'),
                    child: const Icon(Icons.shopping_bag_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: _cartCount > 0,
                    backgroundColor: BeeColors.navy,
                    textColor: BeeColors.honey,
                    label: Text('$_cartCount'),
                    child: const Icon(Icons.shopping_bag_rounded, color: BeeColors.navy),
                  ),
                  label: 'Order',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.inventory_2_outlined),
                  selectedIcon: Icon(Icons.inventory_2_rounded, color: BeeColors.navy),
                  label: 'Stock',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.point_of_sale_outlined),
                  selectedIcon: Icon(Icons.point_of_sale_rounded, color: BeeColors.navy),
                  label: 'POS',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.grid_view_outlined),
                  selectedIcon: Icon(Icons.grid_view_rounded, color: BeeColors.navy),
                  label: 'More',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
