import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/api/bee2bix_api.dart';
import '../../core/theme/bee2bix_theme.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/bee2bix_widgets.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key, required this.onDataChanged});

  final VoidCallback onDataChanged;

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _payments = [];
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
        Bee2BixApi.instance.shopPayments(),
        Bee2BixApi.instance.shopOverview(),
      ]);
      if (!mounted) return;
      setState(() {
        _payments = asMapList(results[0]['payments']);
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

  void _openUploadPaymentSheet() {
    if (_distributors.isEmpty) {
      showBeeSnack(context, 'No connected distributors available.', isError: true);
      return;
    }

    int distId = asInt(_distributors.first['distributor_id']);
    String method = 'bank_transfer';
    final amountCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final dateStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    File? slipFile;
    bool submitting = false;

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
                Text('Submit Payment / Bank Slip', style: BeeTypography.heading(size: 18)),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  initialValue: distId,
                  decoration: const InputDecoration(labelText: 'Distributor'),
                  items: _distributors
                      .map((d) => DropdownMenuItem(
                            value: asInt(d['distributor_id']),
                            child: Text(
                              '${asString(d['business_name'])} (Due: ${formatLkr(asDouble(d['credit_balance']), compact: true)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => distId = v);
                  },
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
                        decoration: const InputDecoration(labelText: 'Method'),
                        items: const [
                          DropdownMenuItem(value: 'bank_transfer', child: Text('Bank Slip')),
                          DropdownMenuItem(value: 'cash', child: Text('Cash')),
                          DropdownMenuItem(value: 'cheque', child: Text('Cheque')),
                        ],
                        onChanged: (v) => setModalState(() => method = v ?? 'bank_transfer'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: refCtrl,
                  decoration: const InputDecoration(labelText: 'Reference / Slip No (Optional)'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picker = ImagePicker();
                    final picked = await picker.pickImage(
                      source: ImageSource.gallery,
                      imageQuality: 80,
                    );
                    if (picked != null) {
                      setModalState(() => slipFile = File(picked.path));
                    }
                  },
                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                  label: Text(
                    slipFile != null
                        ? 'Selected: ${slipFile!.path.split(Platform.pathSeparator).last}'
                        : 'Attach Bank Slip Photo (Optional)',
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
                  height: 50,
                  child: ElevatedButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            final amt = double.tryParse(amountCtrl.text) ?? 0;
                            if (amt < 1) {
                              showBeeSnack(context, 'Enter a valid amount.', isError: true);
                              return;
                            }
                            setModalState(() => submitting = true);
                            try {
                              final res = await Bee2BixApi.instance.submitPayment(
                                distributorId: distId,
                                amount: amt,
                                paymentMethod: method,
                                paymentDate: dateStr,
                                paymentReference: refCtrl.text,
                                notes: notesCtrl.text,
                                bankSlip: slipFile,
                              );
                              if (!mounted || !ctx.mounted) return;
                              Navigator.pop(ctx);
                              showBeeSnack(context, asString(res['message'], 'Payment submitted!'));
                              widget.onDataChanged();
                              _load();
                            } catch (e) {
                              if (!mounted || !ctx.mounted) return;
                              setModalState(() => submitting = false);
                              showBeeSnack(context, e.toString(), isError: true);
                            }
                          },
                    child: submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: BeeColors.honey),
                          )
                        : const Text('Submit Payment for Approval'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payments & Bank Slips')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: BeeColors.navy,
        foregroundColor: BeeColors.honey,
        onPressed: _openUploadPaymentSheet,
        icon: const Icon(Icons.add_rounded),
        label: Text('Upload Slip', style: BeeTypography.heading(size: 13.5, color: Colors.white)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: BeeColors.navy))
          : _error != null
              ? ErrorRetryView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  color: BeeColors.navy,
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                    children: [
                      if (_distributors.isNotEmpty) ...[
                        const SectionHeader(title: 'Credit Balances by Distributor'),
                        const SizedBox(height: 8),
                        ..._distributors.map((d) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: BeeCard(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    BeeNetworkAvatar(
                                      imageUrl: d['business_logo']?.toString(),
                                      fallbackText: asString(d['business_name']),
                                      size: 38,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(asString(d['business_name']), style: BeeTypography.heading(size: 14)),
                                          Text(
                                            'Limit: ${formatLkr(asDouble(d['credit_limit']), compact: true)}',
                                            style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text('Due', style: BeeTypography.body(size: 10.5, color: BeeColors.textMuted)),
                                        Text(
                                          formatLkr(asDouble(d['credit_balance'])),
                                          style: BeeTypography.heading(
                                            size: 14,
                                            color: asDouble(d['credit_balance']) > 0
                                                ? BeeColors.amber
                                                : BeeColors.emerald,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            )),
                        const SizedBox(height: 14),
                      ],
                      const SectionHeader(title: 'Submitted Payment History'),
                      const SizedBox(height: 8),
                      if (_payments.isEmpty)
                        const EmptyStateView(
                          icon: Icons.payments_outlined,
                          title: 'No payments submitted yet',
                          subtitle: 'Tap "Upload Slip" to submit a bank transfer receipt or cash settlement.',
                        )
                      else
                        ..._payments.map((p) => Padding(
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
                                                asString(p['payment_reference'], 'Payment'),
                                                style: BeeTypography.heading(size: 14),
                                              ),
                                              const SizedBox(width: 8),
                                              StatusBadge(status: asString(p['status'])),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${asString(p['distributor_name'])} • ${humanizeStatus(asString(p['payment_method']))} • ${asString(p['payment_date'])}',
                                            style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      formatLkr(asDouble(p['amount'])),
                                      style: BeeTypography.heading(size: 14.5, color: BeeColors.navy),
                                    ),
                                  ],
                                ),
                              ),
                            )),
                    ],
                  ),
                ),
    );
  }
}
