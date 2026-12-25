import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/api/bee2bix_api.dart';
import '../../core/theme/bee2bix_theme.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/bee2bix_widgets.dart';

/// Reusable bottom sheet so Shop Owners can submit a Bank Slip / Cash / Cheque
/// payment from either PaymentsScreen OR directly from any Order card!
Future<bool> showShopPaymentModal(
  BuildContext context, {
  required List<Map<String, dynamic>> distributors,
  List<Map<String, dynamic>> orders = const [],
  int? initialDistributorId,
  int? initialOrderId,
  double? initialAmount,
}) async {
  if (distributors.isEmpty) {
    showBeeSnack(context, 'No connected distributors available.', isError: true);
    return false;
  }

  int distId = initialDistributorId ?? asInt(distributors.first['distributor_id']);
  if (!distributors.any((d) => asInt(d['distributor_id']) == distId)) {
    distId = asInt(distributors.first['distributor_id']);
  }

  int? selectedOrderId = initialOrderId;
  String method = 'bank_transfer';
  final amountCtrl = TextEditingController(
    text: (initialAmount != null && initialAmount > 0) ? formatQty(initialAmount) : '',
  );
  final refCtrl = TextEditingController();
  final notesCtrl = TextEditingController();
  final dateCtrl = TextEditingController(
    text: DateFormat('yyyy-MM-dd').format(DateTime.now()),
  );

  Uint8List? slipBytes;
  String? slipName;
  bool submitting = false;

  final submitted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: BeeColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final distOrders = orders
            .where((o) =>
                asInt(o['distributor_id']) == distId &&
                asString(o['status']) != 'cancelled' &&
                asString(o['payment_status']) != 'paid')
            .toList();

        if (selectedOrderId != null &&
            !distOrders.any((o) => asInt(o['id']) == selectedOrderId)) {
          selectedOrderId = null;
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.viewInsetsOf(ctx).bottom + 24,
          ),
          child: SingleChildScrollView(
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
                const SizedBox(height: 14),
                Text('Pay Distributor / Upload Slip', style: BeeTypography.heading(size: 18)),
                const SizedBox(height: 4),
                Text(
                  'Submit bank slip, cash, or cheque settlement. Your distributor approves it to reduce credit balance.',
                  style: BeeTypography.body(size: 12, color: BeeColors.textSecondary),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  initialValue: distId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Distributor *'),
                  items: distributors
                      .map((d) => DropdownMenuItem(
                            value: asInt(d['distributor_id']),
                            child: Text(
                              '${asString(d['business_name'])} (Due: ${formatLkr(asDouble(d['credit_balance']), compact: true)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setModalState(() {
                        distId = v;
                        selectedOrderId = null;
                      });
                    }
                  },
                ),
                if (distOrders.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    initialValue: selectedOrderId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Link to Unpaid Order (Optional)',
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('General Account Payment'),
                      ),
                      ...distOrders.map((o) => DropdownMenuItem<int?>(
                            value: asInt(o['id']),
                            child: Text(
                              '${asString(o['order_number'])} — ${formatLkr(asDouble(o['total_amount']))}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          )),
                    ],
                    onChanged: (v) {
                      setModalState(() {
                        selectedOrderId = v;
                        if (v != null) {
                          final match = distOrders.where((o) => asInt(o['id']) == v).firstOrNull;
                          if (match != null) {
                            amountCtrl.text = formatQty(asDouble(match['total_amount']));
                          }
                        }
                      });
                    },
                  ),
                ],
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
                        decoration: const InputDecoration(labelText: 'Method *'),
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
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: dateCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Payment Date *',
                          hintText: 'YYYY-MM-DD',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: refCtrl,
                        decoration: const InputDecoration(labelText: 'Slip / Ref No'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final picker = ImagePicker();
                      final picked = await picker.pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 80,
                      );
                      if (picked != null) {
                        final bytes = await picked.readAsBytes();
                        setModalState(() {
                          slipBytes = bytes;
                          slipName = picked.name;
                        });
                      }
                    },
                    icon: Icon(
                      slipBytes != null ? Icons.check_circle_rounded : Icons.upload_file_rounded,
                      size: 18,
                      color: slipBytes != null ? BeeColors.emerald : BeeColors.navy,
                    ),
                    label: Text(
                      slipName != null
                          ? 'Attached: $slipName'
                          : 'Attach Bank Slip Photo (PNG / JPG / WEBP)',
                      overflow: TextOverflow.ellipsis,
                    ),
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
                              showBeeSnack(context, 'Enter a valid payment amount.', isError: true);
                              return;
                            }
                            setModalState(() => submitting = true);
                            try {
                              final res = await Bee2BixApi.instance.submitPayment(
                                distributorId: distId,
                                orderId: selectedOrderId,
                                amount: amt,
                                paymentMethod: method,
                                paymentDate: dateCtrl.text.trim().isEmpty
                                    ? DateFormat('yyyy-MM-dd').format(DateTime.now())
                                    : dateCtrl.text.trim(),
                                paymentReference: refCtrl.text,
                                notes: notesCtrl.text,
                                bankSlipBytes: slipBytes,
                                bankSlipName: slipName,
                              );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx, true);
                              if (context.mounted) {
                                showBeeSnack(
                                  context,
                                  asString(res['message'], 'Payment submitted for distributor approval!'),
                                );
                              }
                            } catch (e) {
                              if (!ctx.mounted) return;
                              setModalState(() => submitting = false);
                              if (context.mounted) {
                                showBeeSnack(context, e.toString(), isError: true);
                              }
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
        );
      },
    ),
  );

  return submitted == true;
}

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
  List<Map<String, dynamic>> _orders = [];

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
        Bee2BixApi.instance.shopOrders(),
      ]);
      if (!mounted) return;
      setState(() {
        _payments = asMapList(results[0]['payments']);
        _distributors = asMapList(results[1]['distributors']);
        _orders = asMapList(results[2]['orders']);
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

  Future<void> _openUploadPaymentSheet({int? distId}) async {
    final ok = await showShopPaymentModal(
      context,
      distributors: _distributors,
      orders: _orders,
      initialDistributorId: distId,
    );
    if (ok) {
      widget.onDataChanged();
      _load();
    }
  }

  void _openBankSlipViewer(Map<String, dynamic> payment) {
    final slipUrl = asString(payment['bank_slip_url']);
    if (slipUrl.isEmpty) return;

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.88),
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              // Top bar
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                color: BeeColors.navyDark,
                child: Row(
                  children: [
                    const Icon(Icons.receipt_long_rounded, color: BeeColors.honey, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            asString(payment['payment_reference'], 'Bank Slip'),
                            style: BeeTypography.heading(size: 15, color: Colors.white),
                          ),
                          Text(
                            '${asString(payment['distributor_name'])} • ${formatLkr(asDouble(payment['amount']))}',
                            style: BeeTypography.body(size: 11.5, color: BeeColors.honeyLight),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
              // Pinch-to-zoom slip viewer
              Expanded(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4.5,
                  child: Center(
                    child: Image.network(
                      slipUrl,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return const Center(
                          child: CircularProgressIndicator(color: BeeColors.honey),
                        );
                      },
                      errorBuilder: (context, error, stack) => Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.broken_image_outlined, size: 48, color: Colors.white54),
                            const SizedBox(height: 10),
                            Text(
                              'Could not load bank slip image.',
                              style: BeeTypography.body(size: 13.5, color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Footer details
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                color: BeeColors.navyDark,
                child: Row(
                  children: [
                    const Icon(Icons.pinch_rounded, size: 16, color: BeeColors.honey),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Pinch to zoom • ${humanizeStatus(asString(payment['payment_method']))} • ${asString(payment['payment_date'])}',
                        style: BeeTypography.body(size: 11.5, color: BeeColors.lightGrey),
                      ),
                    ),
                    StatusBadge(status: asString(payment['status'])),
                  ],
                ),
              ),
            ],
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
        onPressed: () => _openUploadPaymentSheet(),
        icon: const Icon(Icons.add_rounded),
        label: Text('Pay / Upload Slip', style: BeeTypography.heading(size: 13.5, color: Colors.white)),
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
                                onTap: () => _openUploadPaymentSheet(distId: asInt(d['distributor_id'])),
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
                                            'Limit: ${formatLkr(asDouble(d['credit_limit']), compact: true)} • Tap to pay',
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
                          subtitle: 'Tap "Pay / Upload Slip" to submit a bank transfer receipt or cash settlement.',
                        )
                      else
                        ..._payments.map((p) {
                          final slipUrl = asString(p['bank_slip_url']);
                          final orderNo = asString(p['order_number']);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: BeeCard(
                              padding: const EdgeInsets.all(14),
                              onTap: slipUrl.isNotEmpty ? () => _openBankSlipViewer(p) : null,
                              child: Row(
                                children: [
                                  if (slipUrl.isNotEmpty) ...[
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        width: 44,
                                        height: 44,
                                        color: BeeColors.surface,
                                        child: Image.network(
                                          slipUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => const Icon(
                                            Icons.receipt_long_rounded,
                                            color: BeeColors.navy,
                                            size: 20,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                  ],
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                asString(p['payment_reference'], 'Payment'),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: BeeTypography.heading(size: 14),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            StatusBadge(status: asString(p['status'])),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${asString(p['distributor_name'])}${orderNo.isNotEmpty ? ' • $orderNo' : ''} • ${humanizeStatus(asString(p['payment_method']))} • ${asString(p['payment_date'])}',
                                          style: BeeTypography.body(size: 11.5, color: BeeColors.textSecondary),
                                        ),
                                        if (slipUrl.isNotEmpty) ...[
                                          const SizedBox(height: 5),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.zoom_in_rounded,
                                                  size: 14, color: BeeColors.navy),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Tap to view Bank Slip photo',
                                                style: BeeTypography.body(
                                                  size: 11,
                                                  weight: FontWeight.w600,
                                                  color: BeeColors.navy,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    formatLkr(asDouble(p['amount'])),
                                    style: BeeTypography.heading(size: 14.5, color: BeeColors.navy),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
    );
  }
}
