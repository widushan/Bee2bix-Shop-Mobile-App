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
  Map<String, dynamic> _data = {};
  Map<String, dynamic> _creditsData = {};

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
        Bee2BixApi.instance.shopAccounts(period: _period),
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
    final expenses = asMapList(_data['expenses']);
    final creditBills = asMapList(_creditsData['bills'])
        .where((b) => asDouble(b['balance_due']) > 0)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Shop Accounts & P&L')),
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
            child: SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ('today', 'Today'),
                  ('week', 'This Week'),
                  ('month', 'This Month'),
                  ('all', 'All Time'),
                ].map((p) {
                  final sel = _period == p.$1;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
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
                        setState(() => _period = p.$1);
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
                    : RefreshIndicator(
                        color: BeeColors.navy,
                        onRefresh: _load,
                        child: ListView(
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
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
