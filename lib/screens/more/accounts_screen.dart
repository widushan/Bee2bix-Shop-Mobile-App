import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api/bee2bix_api.dart';
import '../../core/theme/bee2bix_theme.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/bee2bix_widgets.dart';

class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key});

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  bool _loading = true;
  String? _error;
  String _period = 'month';
  DateTimeRange? _customRange;
  int _viewIndex = 0; // 0 = P&L & Credits, 1 = Cashbook Ledger
  String _ledgerFilter = 'all'; // all | in | out
  Map<String, dynamic> _data = {};
  Map<String, dynamic> _creditsData = {};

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
      helpText: 'Select Accounts Date Range',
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
      final results = await Future.wait([
        Bee2BixApi.instance.shopAccounts(
          period: _period,
          from: _period == 'custom' && _customRange != null
              ? fmt.format(_customRange!.start)
              : null,
          to: _period == 'custom' && _customRange != null
              ? fmt.format(_customRange!.end)
              : null,
        ),
        Bee2BixApi.instance.posCredits(),
      ]);
      if (!mounted) return;
      setState(() {
        _data = results[0];
        _creditsData = results[1];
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

  void _openAddExpenseSheet() {
    String category = 'utilities';
    String method = 'cash';
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final dateStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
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
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Record Shop Expense', style: BeeTypography.heading(size: 18)),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const [
                    DropdownMenuItem(value: 'rent', child: Text('Shop Rent')),
                    DropdownMenuItem(value: 'utilities', child: Text('Utilities (Electricity / Water)')),
                    DropdownMenuItem(value: 'salary', child: Text('Staff Salary')),
                    DropdownMenuItem(value: 'transport', child: Text('Transport / Fuel')),
                    DropdownMenuItem(value: 'packaging', child: Text('Packaging / Bags')),
                    DropdownMenuItem(value: 'maintenance', child: Text('Maintenance')),
                    DropdownMenuItem(value: 'other', child: Text('Other Expense')),
                  ],
                  onChanged: (v) => setModalState(() => category = v ?? 'utilities'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Expense Title *', hintText: 'e.g. CEB Electricity Bill'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Amount (LKR) *'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: method,
                        decoration: const InputDecoration(labelText: 'Paid Via'),
                        items: const [
                          DropdownMenuItem(value: 'cash', child: Text('Cash')),
                          DropdownMenuItem(value: 'bank_transfer', child: Text('Bank Transfer')),
                          DropdownMenuItem(value: 'card', child: Text('Card')),
                        ],
                        onChanged: (v) => setModalState(() => method = v ?? 'cash'),
                      ),
                    ),
                  ],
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
                            final amt = double.tryParse(amountCtrl.text) ?? 0;
                            if (titleCtrl.text.trim().isEmpty || amt <= 0) {
                              showBeeSnack(context, 'Enter title and valid amount.', isError: true);
                              return;
                            }
                            setModalState(() => saving = true);
                            try {
                              final res = await Bee2BixApi.instance.storeExpense(
                                category: category,
                                title: titleCtrl.text,
                                amount: amt,
                                paymentMethod: method,
                                expenseDate: dateStr,
                                notes: notesCtrl.text,
                              );
                              if (!mounted || !ctx.mounted) return;
                              Navigator.pop(ctx);
                              showBeeSnack(context, asString(res['message'], 'Expense recorded!'));
                              _load();
                            } catch (e) {
                              if (!mounted || !ctx.mounted) return;
                              setModalState(() => saving = false);
                              showBeeSnack(context, e.toString(), isError: true);
                            }
                          },
                    child: const Text('Save Expense'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteExpense(int id) async {
    try {
      await Bee2BixApi.instance.deleteExpense(id);
      if (!mounted) return;
      showBeeSnack(context, 'Expense deleted.');
      _load();
    } catch (err) {
      if (!mounted) return;
      showBeeSnack(context, err.toString(), isError: true);
    }
  }

  Future<void> _settleCredit(Map<String, dynamic> bill) async {
    final due = asDouble(bill['balance_due']);
    final amtCtrl = TextEditingController(text: formatQty(due));
    String method = 'cash';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text('Settle ${asString(bill['bill_number'])}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Customer: ${asString(bill['customer_name'], 'Walk-in')} • Due: ${formatLkr(due)}'),
              const SizedBox(height: 12),
              TextField(
                controller: amtCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount Received (LKR)'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: method,
                decoration: const InputDecoration(labelText: 'Payment Method'),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('Cash')),
                  DropdownMenuItem(value: 'bank_transfer', child: Text('Bank / QR')),
                  DropdownMenuItem(value: 'card', child: Text('Card')),
                ],
                onChanged: (v) => setDlgState(() => method = v ?? 'cash'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Record Payment')),
          ],
        ),
      ),
    );
    if (ok != true) return;

    try {
      final res = await Bee2BixApi.instance.settlePosCredit(
        asInt(bill['id']),
        amount: double.tryParse(amtCtrl.text),
        paymentMethod: method,
      );
      if (!mounted) return;
      showBeeSnack(context, asString(res['message'], 'Credit updated!'));
      _load();
    } catch (e) {
      if (!mounted) return;
      showBeeSnack(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pnl = asMap(_data['pnl']);
    final cashflow = asMap(_data['cashflow']);
    final wholesale = asMap(_data['wholesale']);
    final expenses = asMapList(_data['expenses']);
    final allLedger = asMapList(_data['ledger']);
    final filteredLedger = allLedger.where((row) {
      if (_ledgerFilter == 'in') return asString(row['direction']) == 'in';
      if (_ledgerFilter == 'out') return asString(row['direction']) == 'out';
      return true;
    }).toList();
    final creditBills = asMapList(_creditsData['bills'])
        .where((b) => asDouble(b['balance_due']) > 0)
        .toList();

    final cashInTotal = asDouble(cashflow['cash_sales']) +
        asDouble(cashflow['card_sales']) +
        asDouble(cashflow['bank_sales']);
    final cashOutTotal = asDouble(cashflow['cash_expenses']) +
        asDouble(cashflow['cash_distributor_payments']);

    return Scaffold(
      appBar: AppBar(title: const Text('Shop Accounts & Cashbook')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: BeeColors.navy,
        foregroundColor: BeeColors.honey,
        onPressed: _openAddExpenseSheet,
        icon: const Icon(Icons.add_rounded),
        label: Text('Add Expense', style: BeeTypography.heading(size: 13.5, color: Colors.white)),
      ),
      body: Column(
        children: [
          Container(
            color: BeeColors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Column(
              children: [
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      ('today', 'Today'),
                      ('week', 'This Week'),
                      ('month', 'This Month'),
                      ('all', 'All Time'),
                      ('custom', 'Custom'),
                    ].map((p) {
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
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _AccountModeButton(
                        active: _viewIndex == 0,
                        icon: Icons.analytics_outlined,
                        label: 'P&L & Credits',
                        onTap: () => setState(() => _viewIndex = 0),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _AccountModeButton(
                        active: _viewIndex == 1,
                        icon: Icons.menu_book_rounded,
                        label: 'Cashbook (${allLedger.length})',
                        onTap: () => setState(() => _viewIndex = 1),
                      ),
                    ),
                  ],
                ),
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
                        child: _viewIndex == 0
                            ? ListView(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                                children: [
                                  GridView.count(
                                    crossAxisCount: 2,
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    mainAxisSpacing: 10,
                                    crossAxisSpacing: 10,
                                    childAspectRatio: 1.45,
                                    children: [
                                      KpiTile(
                                        label: 'POS Revenue',
                                        value: formatLkr(asDouble(pnl['pos_revenue']), compact: true),
                                        subtitle: '${asInt(pnl['bills_count'])} bills',
                                      ),
                                      KpiTile(
                                        label: 'FIFO COGS',
                                        value: formatLkr(asDouble(pnl['cogs']), compact: true),
                                        subtitle: 'Margin ${formatQty(asDouble(pnl['gross_margin_pct']))}%',
                                        valueColor: BeeColors.rose,
                                      ),
                                      KpiTile(
                                        label: 'Operating Expenses',
                                        value: formatLkr(asDouble(pnl['total_expenses']), compact: true),
                                        valueColor: BeeColors.amber,
                                      ),
                                      KpiTile(
                                        label: 'Net Profit',
                                        value: formatLkr(asDouble(pnl['net_profit']), compact: true),
                                        valueColor: asDouble(pnl['net_profit']) >= 0
                                            ? BeeColors.emerald
                                            : BeeColors.rose,
                                      ),
                                    ],
                                  ),

                                  // Cashflow Breakdown Card
                                  const SizedBox(height: 14),
                                  BeeCard(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(Icons.account_balance_wallet_outlined,
                                                size: 18, color: BeeColors.navy),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                'Cashflow Summary (${asString(_data['period_label'], 'Period')})',
                                                style: BeeTypography.heading(size: 14),
                                              ),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: asDouble(cashflow['net_cash_flow']) >= 0
                                                    ? BeeColors.emeraldSoft
                                                    : BeeColors.roseSoft,
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                'Net ${formatLkr(asDouble(cashflow['net_cash_flow']), compact: true)}',
                                                style: BeeTypography.heading(
                                                  size: 11.5,
                                                  color: asDouble(cashflow['net_cash_flow']) >= 0
                                                      ? BeeColors.emerald
                                                      : BeeColors.rose,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        _CashflowRow(
                                          label: 'Cash Sales (In)',
                                          value: formatLkr(asDouble(cashflow['cash_sales'])),
                                          color: BeeColors.emerald,
                                        ),
                                        _CashflowRow(
                                          label: 'Card & Bank / QR Sales',
                                          value: formatLkr(asDouble(cashflow['card_sales']) + asDouble(cashflow['bank_sales'])),
                                          color: BeeColors.sky,
                                        ),
                                        _CashflowRow(
                                          label: 'Credit Sales (Receivable)',
                                          value: formatLkr(asDouble(cashflow['credit_sales'])),
                                          color: BeeColors.amber,
                                        ),
                                        const Divider(height: 14, color: BeeColors.border),
                                        _CashflowRow(
                                          label: 'Cash Expenses (Out)',
                                          value: '- ${formatLkr(asDouble(cashflow['cash_expenses']))}',
                                          color: BeeColors.rose,
                                        ),
                                        _CashflowRow(
                                          label: 'Distributor Cash Paid (Out)',
                                          value: '- ${formatLkr(asDouble(cashflow['cash_distributor_payments']))}',
                                          color: BeeColors.rose,
                                        ),
                                        if (asDouble(wholesale['outstanding_payable']) > 0) ...[
                                          const Divider(height: 14, color: BeeColors.border),
                                          _CashflowRow(
                                            label: 'Wholesale Payable Balance',
                                            value: formatLkr(asDouble(wholesale['outstanding_payable'])),
                                            color: BeeColors.navy,
                                            bold: true,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),

                                  if (creditBills.isNotEmpty) ...[
                                    const SizedBox(height: 20),
                                    SectionHeader(
                                      title:
                                          'Customer Credit Dues (${formatLkr(asDouble(_creditsData['total_receivable']), compact: true)})',
                                    ),
                                    const SizedBox(height: 8),
                                    ...creditBills.map((b) => Padding(
                                          padding: const EdgeInsets.only(bottom: 8),
                                          child: BeeCard(
                                            padding: const EdgeInsets.all(12),
                                            borderColor: BeeColors.amber,
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        '${asString(b['customer_name'], 'Walk-in')} • ${asString(b['bill_number'])}',
                                                        style: BeeTypography.heading(size: 13.5),
                                                      ),
                                                      Text(
                                                        'Due: ${formatLkr(asDouble(b['balance_due']))} of ${formatLkr(asDouble(b['total_amount']))}',
                                                        style: BeeTypography.body(size: 11.5, color: BeeColors.amber, weight: FontWeight.w600),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                ElevatedButton(
                                                  onPressed: () => _settleCredit(b),
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: BeeColors.emerald,
                                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                    minimumSize: Size.zero,
                                                  ),
                                                  child: const Text('Settle'),
                                                ),
                                              ],
                                            ),
                                          ),
                                        )),
                                  ],

                                  const SizedBox(height: 20),
                                  SectionHeader(title: 'Operating Expenses (${expenses.length})'),
                                  const SizedBox(height: 8),
                                  if (expenses.isEmpty)
                                    BeeCard(
                                      child: Text(
                                        'No shop expenses logged for this period.',
                                        style: BeeTypography.body(size: 13, color: BeeColors.textSecondary),
                                      ),
                                    )
                                  else
                                    ...expenses.map((e) => Padding(
                                          padding: const EdgeInsets.only(bottom: 8),
                                          child: BeeCard(
                                            padding: const EdgeInsets.all(12),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(asString(e['title']), style: BeeTypography.heading(size: 14)),
                                                      Text(
                                                        '${asString(e['category_label'])} • ${asString(e['expense_date_human'])}',
                                                        style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Text(
                                                  formatLkr(asDouble(e['amount'])),
                                                  style: BeeTypography.heading(size: 14, color: BeeColors.rose),
                                                ),
                                                IconButton(
                                                  icon: const Icon(Icons.delete_outline_rounded, size: 18, color: BeeColors.textMuted),
                                                  onPressed: () => _deleteExpense(asInt(e['id'])),
                                                ),
                                              ],
                                            ),
                                          ),
                                        )),
                                ],
                              )
                            : ListView(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                                children: [
                                  // Cashbook Summary Banner
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [BeeColors.navyDark, BeeColors.navy],
                                      ),
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Cashbook • ${asString(_data['period_label'], 'Selected Period')}',
                                          style: BeeTypography.body(size: 11.5, color: BeeColors.honeyLight),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          formatLkr(asDouble(cashflow['net_cash_flow'])),
                                          style: BeeTypography.heading(size: 22, color: Colors.white),
                                        ),
                                        Text(
                                          'Net Cash Flow (Cash Sales minus Cash Outflows)',
                                          style: BeeTypography.body(size: 11, color: BeeColors.lightGrey),
                                        ),
                                        const SizedBox(height: 12),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                                decoration: BoxDecoration(
                                                  color: Colors.white.withValues(alpha: 0.08),
                                                  borderRadius: BorderRadius.circular(12),
                                                ),
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text('POS Collections', style: BeeTypography.body(size: 10.5, color: BeeColors.lightGrey)),
                                                    Text(
                                                      '+${formatLkr(cashInTotal, compact: true)}',
                                                      style: BeeTypography.heading(size: 13.5, color: BeeColors.honey),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                                decoration: BoxDecoration(
                                                  color: Colors.white.withValues(alpha: 0.08),
                                                  borderRadius: BorderRadius.circular(12),
                                                ),
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text('Cash Outflows', style: BeeTypography.body(size: 10.5, color: BeeColors.lightGrey)),
                                                    Text(
                                                      '-${formatLkr(cashOutTotal, compact: true)}',
                                                      style: BeeTypography.heading(size: 13.5, color: Colors.white),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      ('all', 'All (${allLedger.length})'),
                                      ('in', 'Money In'),
                                      ('out', 'Money Out'),
                                    ].map((f) {
                                      final sel = _ledgerFilter == f.$1;
                                      return Padding(
                                        padding: const EdgeInsets.only(right: 8),
                                        child: ChoiceChip(
                                          label: Text(
                                            f.$2,
                                            style: BeeTypography.body(
                                              size: 11.5,
                                              weight: FontWeight.w600,
                                              color: sel ? Colors.white : BeeColors.navy,
                                            ),
                                          ),
                                          selected: sel,
                                          selectedColor: BeeColors.navy,
                                          backgroundColor: BeeColors.white,
                                          onSelected: (_) => setState(() => _ledgerFilter = f.$1),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                  const SizedBox(height: 10),
                                  if (filteredLedger.isEmpty)
                                    const EmptyStateView(
                                      icon: Icons.menu_book_outlined,
                                      title: 'No ledger entries',
                                      subtitle: 'POS sales, expenses, and approved distributor payments for this period appear here.',
                                    )
                                  else
                                    ...filteredLedger.map((entry) {
                                      final isIn = asString(entry['direction']) == 'in';
                                      return Padding(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        child: BeeCard(
                                          padding: const EdgeInsets.all(12),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 38,
                                                height: 38,
                                                decoration: BoxDecoration(
                                                  color: isIn ? BeeColors.emeraldSoft : BeeColors.roseSoft,
                                                  borderRadius: BorderRadius.circular(11),
                                                ),
                                                child: Icon(
                                                  isIn ? Icons.south_west_rounded : Icons.north_east_rounded,
                                                  size: 18,
                                                  color: isIn ? BeeColors.emerald : BeeColors.rose,
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      asString(entry['description'], asString(entry['category'])),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: BeeTypography.heading(size: 13.5),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      '${asString(entry['category'])} • ${asString(entry['reference'])}',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: BeeTypography.body(size: 11, color: BeeColors.textSecondary),
                                                    ),
                                                    Text(
                                                      '${asString(entry['date'])} • ${humanizeStatus(asString(entry['payment_method']))}',
                                                      style: BeeTypography.body(size: 10.5, color: BeeColors.textMuted),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                '${isIn ? '+' : '-'}${formatLkr(asDouble(entry['amount']), compact: true)}',
                                                style: BeeTypography.heading(
                                                  size: 13.5,
                                                  color: isIn ? BeeColors.emerald : BeeColors.rose,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }),
                                ],
                              ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _AccountModeButton extends StatelessWidget {
  const _AccountModeButton({
    required this.active,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool active;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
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
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BeeTypography.heading(
                  size: 12,
                  color: active ? Colors.white : BeeColors.navy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CashflowRow extends StatelessWidget {
  const _CashflowRow({
    required this.label,
    required this.value,
    required this.color,
    this.bold = false,
  });

  final String label;
  final String value;
  final Color color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: BeeTypography.body(
                size: 12,
                weight: bold ? FontWeight.w700 : FontWeight.w500,
                color: BeeColors.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: BeeTypography.heading(size: 12.5, color: color),
          ),
        ],
      ),
    );
  }
}
