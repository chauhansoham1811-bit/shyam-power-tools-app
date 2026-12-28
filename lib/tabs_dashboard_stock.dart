import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

import 'core.dart';
import 'models.dart';
import 'pdf_engine.dart';

class DashboardTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  final Future<void> Function() onBackupNow;
  final Future<void> Function(JsonMap, String) onCancelInvoice;
  final Future<void> Function(JsonMap)? onReopenInvoice;
  final Future<void> Function(JsonMap) onDeleteCancelled;
  final Future<void> Function(JsonMap) onEditInvoice;
  final VoidCallback onOpenNewBill;
  final VoidCallback onOpenClosing;
  final void Function(int) onGoTab;

  const DashboardTab({
    super.key,
    required this.data,
    required this.onSave,
    required this.onBackupNow,
    required this.onCancelInvoice,
    this.onReopenInvoice,
    required this.onDeleteCancelled,
    required this.onEditInvoice,
    required this.onOpenNewBill,
    required this.onOpenClosing,
    required this.onGoTab,
  });

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  String _invQuery = '';
  bool _showCancelledOnly = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final mKey = d.currentMonthKey;
    final monthSales = d.monthSales(mKey);
    final monthCol = d.monthCollected(mKey);
    final monthPurchase = d.monthPurchaseTotal(mKey);
    final totalPending = d.parties.fold<double>(0, (s, p) {
      final b = d.partyBalance(p['id'].toString());
      return s + (b > 0 ? b : 0);
    });
    final totalAdvance = d.parties.fold<double>(0, (s, p) {
      final b = d.partyBalance(p['id'].toString());
      return s + (b < 0 ? b.abs() : 0);
    });
    final lowStockCount = d.stock
        .where((s) => ((s['qty'] as num?)?.toInt() ?? 0) <= kLowStockThreshold)
        .length;
    final overdueCount = d.overdueInvoices21Days().length;
    final salesTarget = d.salesTargetForMonth(mKey);
    final targetPct =
        salesTarget > 0 ? (monthSales / salesTarget).clamp(0.0, 1.0) : 0.0;

    final q = _invQuery.trim().toLowerCase();
    final filteredBills = d.invoices.where((inv) {
      final cancelled = BusinessData.isCancelled(inv);
      if (_showCancelledOnly && !cancelled) return false;
      if (q.isEmpty) return true;
      final billNo = inv['billNo']?.toString().toLowerCase() ?? '';
      final party = inv['partyName']?.toString().toLowerCase() ?? '';
      final bilty = inv['biltyNo']?.toString().toLowerCase() ?? '';
      return billNo.contains(q) || party.contains(q) || bilty.contains(q);
    }).toList();

    return ListView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 125),
      children: [
        if (d.needsWeeklyBackup)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              tintColor: const Color(0xFFFFFBEB),
              borderColor: const Color(0xFFFDE68A),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.backup_rounded, color: Color(0xFFB45309)),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Weekly JSON backup recommended.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onBackupNow,
                    child: const Text('Backup Now'),
                  ),
                ],
              ),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: BouncyTap(
                onTap: () => widget.onGoTab(3),
                child: GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Month Sales',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: kInkMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SmoothInrText(
                        value: monthSales,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: kSkyDark,
                        ),
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: targetPct,
                        backgroundColor: kSkyTint,
                        color: kSkyPrimary,
                        minHeight: 5,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Target: ${fmtINR(salesTarget)}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: kInkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: BouncyTap(
                onTap: () => widget.onGoTab(3),
                child: GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Month Collected',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: kInkMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SmoothInrText(
                        value: monthCol,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF047857),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Purchase: ${fmtINR(monthPurchase)}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: kInkMuted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: BouncyTap(
                onTap: () => widget.onGoTab(3),
                child: GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Total Pending',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: kInkMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SmoothInrText(
                        value: totalPending,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFB45309),
                        ),
                      ),
                      if (totalAdvance > 0)
                        Text(
                          'Advance: ${fmtINR(totalAdvance)}',
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: Color(0xFF047857),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: BouncyTap(
                onTap: () => widget.onGoTab(1),
                child: GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Low Stock / Overdue',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: kInkMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$lowStockCount SKU · $overdueCount Overdue',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: (lowStockCount > 0 || overdueCount > 0)
                              ? Colors.redAccent
                              : kInkDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        d.lastSyncTime.isEmpty
                            ? 'Sync: Ready'
                            : 'Last Sync: ${d.lastSyncTime}${d.pendingSyncCount > 0 ? ' (${d.pendingSyncCount} pend)' : ''}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: kInkMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: kSkyPrimary,
                  foregroundColor: Colors.white,
                ),
                onPressed: widget.onOpenNewBill,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New Bill'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: widget.onOpenClosing,
                icon: const Icon(Icons.nights_stay_rounded, size: 18),
                label: const Text('Daily Closing'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  labelText: 'Search Bill No., Party or LR No.',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _invQuery = v),
              ),
            ),
            const SizedBox(width: 8),
            FilterChip(
              selectedColor: const Color(0xFFFEF2F2),
              checkmarkColor: const Color(0xFFB91C1C),
              label: const Text('Cancelled', style: TextStyle(fontSize: 11.5)),
              selected: _showCancelledOnly,
              onSelected: (v) => setState(() => _showCancelledOnly = v),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (filteredBills.isEmpty)
          const GlassEmptyState(
            icon: Icons.receipt_long_rounded,
            title: 'No Bills Found',
            subtitle: 'Tap "New Bill" to create your first invoice.',
          )
        else
          ...filteredBills.take(40).map((inv) {
            final cancelled = BusinessData.isCancelled(inv);
            final isEstimate = inv['docType'] == 'estimate';
            final isWalkIn = inv['partyId'] == 'walk_in';
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: GlassCard(
                radius: 18,
                padding: const EdgeInsets.fromLTRB(12, 10, 6, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${inv['billNo']} · ${inv['partyName']}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: kInkDark,
                              decoration: cancelled
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (cancelled) StatusBadge.cancelled(),
                        if (!cancelled && isEstimate) StatusBadge.estimate(),
                        if (!cancelled && isWalkIn) ...[
                          const SizedBox(width: 4),
                          StatusBadge.walkIn(),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${inv['date']} | LR: ${inv['biltyNo'] ?? '-'} | ${fmtINR((inv['grandTotal'] as num?) ?? 0)}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: kInkMuted,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Preview PDF',
                          icon: const Icon(Icons.preview_rounded,
                              size: 20, color: kSkyDark),
                          onPressed: () =>
                              openInvoicePreviewDialog(context, inv),
                        ),
                        if (!cancelled)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Edit Bill',
                            icon: const Icon(Icons.edit_outlined,
                                size: 20, color: kSkyPrimary),
                            onPressed: () => widget.onEditInvoice(inv),
                          ),
                        if (cancelled && widget.onReopenInvoice != null)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Re-open Bill',
                            icon: const Icon(Icons.restore_rounded,
                                size: 20, color: Color(0xFF047857)),
                            onPressed: () => widget.onReopenInvoice!(inv),
                          ),
                        if (cancelled)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Delete Forever',
                            icon: const Icon(Icons.delete_forever_rounded,
                                size: 20, color: Colors.redAccent),
                            onPressed: () => widget.onDeleteCancelled(inv),
                          )
                        else
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Cancel Bill',
                            icon: const Icon(Icons.block_rounded,
                                size: 20, color: Colors.redAccent),
                            onPressed: () => _confirmCancelDialog(context, inv),
                          ),
                      ],
                    ),
                    if (cancelled &&
                        (inv['cancelReason']?.toString().isNotEmpty ?? false))
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Cancelled: ${inv['cancelReason']} (${inv['cancelledAt'] ?? ''})',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFFB91C1C),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Future<void> _confirmCancelDialog(BuildContext context, JsonMap inv) async {
    final reasonCtrl = TextEditingController(text: 'Wrong entry');
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Cancel ${inv['billNo']}?'),
        content: TextField(
          controller: reasonCtrl,
          decoration: const InputDecoration(labelText: 'Cancel Reason'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel Bill'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.onCancelInvoice(inv, reasonCtrl.text.trim());
    }
  }
}

class StockTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  final void Function(String, BusinessData) onUndo;

  const StockTab({
    super.key,
    required this.data,
    required this.onSave,
    required this.onUndo,
  });

  @override
  State<StockTab> createState() => _StockTabState();
}

class _StockTabState extends State<StockTab> {
  String _query = '';
  String _category = 'All';
  bool _lowOnly = false;
  bool _exportingPdf = false;

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final items = widget.data.stock.where((s) {
      final cat = s['category']?.toString() ?? 'Tools';
      final qty = (s['qty'] as num?)?.toInt() ?? 0;
      if (_category != 'All' && cat != _category) return false;
      if (_lowOnly && qty > kLowStockThreshold) return false;
      if (q.isEmpty) return true;
      final name = s['name']?.toString().toLowerCase() ?? '';
      final hsn = s['hsn']?.toString().toLowerCase() ?? '';
      return name.contains(q) || hsn.contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search Stock Item or HSN',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                style: IconButton.styleFrom(backgroundColor: kSkyTint),
                tooltip: 'Add Item',
                icon: const Icon(Icons.add_box_rounded, color: kSkyDark),
                onPressed: () => _stockDialog(context, null),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFECFDF5)),
                tooltip: 'Purchase / Stock Inward',
                icon: const Icon(Icons.move_to_inbox_rounded,
                    color: Color(0xFF047857)),
                onPressed: () => _purchaseInwardDialog(context),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                style: IconButton.styleFrom(backgroundColor: kSkyTint),
                tooltip: 'Export Stock PDF',
                icon: _exportingPdf
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.picture_as_pdf_rounded,
                        color: kSkyPrimary),
                onPressed: _exportingPdf
                    ? null
                    : () async {
                        setState(() => _exportingPdf = true);
                        try {
                          final bytes =
                              await buildFullStockPdfBytes(widget.data.stock);
                          await Printing.sharePdf(
                            bytes: bytes,
                            filename:
                                'stock_list_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
                          );
                        } finally {
                          if (mounted) setState(() => _exportingPdf = false);
                        }
                      },
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              ...['All', ...kFixedCategories].map((c) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      selectedColor: kSkyTint,
                      label: Text(c, style: const TextStyle(fontSize: 12)),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                  )),
              FilterChip(
                selectedColor: const Color(0xFFFEF2F2),
                checkmarkColor: const Color(0xFFB91C1C),
                label:
                    const Text('Low Stock', style: TextStyle(fontSize: 12)),
                selected: _lowOnly,
                onSelected: (v) => setState(() => _lowOnly = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const GlassEmptyState(
                  icon: Icons.inventory_2_rounded,
                  title: 'No Stock Items Found',
                  subtitle: 'Tap the "+" icon above to add your first item.',
                )
              : ListView.builder(
                  addAutomaticKeepAlives: false,
                  cacheExtent: 900,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 125),
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final s = items[i];
                    final qty = (s['qty'] as num?)?.toInt() ?? 0;
                    final rate = (s['rate'] as num?)?.toDouble() ?? 0;
                    final cost = (s['cost'] as num?)?.toDouble() ?? 0;
                    final low = qty <= kLowStockThreshold;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: GlassCard(
                        radius: 18,
                        borderColor: low ? const Color(0xFFFECACA) : null,
                        padding: const EdgeInsets.fromLTRB(12, 10, 6, 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s['name'].toString(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                      color: kInkDark,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${s['category'] ?? 'Tools'} | HSN: ${s['hsn'] ?? '-'} | Qty: $qty',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: low ? Colors.redAccent : kInkMuted,
                                      fontWeight: low
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    'Rate: ${fmtINR(rate)}${cost > 0 ? ' | Cost: ${fmtINR(cost)}' : ''}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: kSkyDark,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Edit Item',
                              icon: const Icon(Icons.edit_outlined,
                                  size: 20, color: kSkyDark),
                              onPressed: () => _stockDialog(context, s),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Remove Item',
                              icon: const Icon(Icons.delete_outline,
                                  size: 20, color: Colors.redAccent),
                              onPressed: () async {
                                final ok = await showGlassDialog<bool>(
                                  context: context,
                                  builder: (_) => AlertDialog(
                                    title: Text('Remove ${s['name']}?'),
                                    content: const Text(
                                        'You can Undo right after.'),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('Cancel'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('Remove'),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok != true) return;
                                CounterFeedback.warningMedium();
                                final prev = widget.data;
                                final next = widget.data.stock
                                    .where((e) => e['id'] != s['id'])
                                    .toList();
                                await widget.onSave(
                                  widget.data.copyWith(stock: next),
                                );
                                widget.onUndo('${s['name']}', prev);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _purchaseInwardDialog(BuildContext context) async {
    if (widget.data.stock.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a stock item first.')),
      );
      return;
    }
    String selectedId = widget.data.stock.first['id'].toString();
    final qtyCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final supplierCtrl = TextEditingController();
    final billNoCtrl = TextEditingController();
    DateTime selectedDate = todayDateOnly();

    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Purchase / Stock Inward'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Select Item'),
                  items: widget.data.stock
                      .map((s) => DropdownMenuItem(
                            value: s['id'].toString(),
                            child: Text(
                              '${s['name']} (Stk:${s['qty']})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (v) =>
                      setLocal(() => selectedId = v ?? selectedId),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Inward Qty'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: costCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration:
                            const InputDecoration(labelText: 'Purchase Rate'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: supplierCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Supplier Name'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: billNoCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Supplier Bill No. (Optional)'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today, size: 15),
                  label: Text(
                    'Date: ${DateFormat('dd-MM-yyyy').format(selectedDate)}',
                  ),
                  onPressed: () async {
                    final today = todayDateOnly();
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: selectedDate.isAfter(today)
                          ? today
                          : selectedDate,
                      firstDate: DateTime(2024, 1, 1),
                      lastDate: today,
                    );
                    if (picked != null && !isFutureDate(picked)) {
                      setLocal(() => selectedDate = picked);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save Inward'),
            ),
          ],
        ),
      ),
    );
    final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
    final cost = double.parse(
        (double.tryParse(costCtrl.text.trim()) ?? 0).toStringAsFixed(2));
    if (ok != true || qty <= 0) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    String itemName = '';
    final nextStock = widget.data.stock.map((s) {
      if (s['id'].toString() != selectedId) return s;
      itemName = s['name'].toString();
      final cur = (s['qty'] as num?)?.toInt() ?? 0;
      return {
        ...s,
        'qty': cur + qty,
        'cost': cost > 0 ? cost : s['cost'],
        'updatedAtMs': nowMs,
      };
    }).toList();

    final logEntry = <String, dynamic>{
      'id': 'pur_$nowMs',
      'createdAtMs': nowMs,
      'updatedAtMs': nowMs,
      'itemId': selectedId,
      'itemName': itemName,
      'qty': qty,
      'cost': cost,
      'total': double.parse((qty * cost).toStringAsFixed(2)),
      'supplier': supplierCtrl.text.trim(),
      'billNo': billNoCtrl.text.trim(),
      'date': DateFormat('yyyy-MM-dd').format(selectedDate),
    };

    CounterFeedback.billSaved();
    await widget.onSave(
      widget.data.copyWith(
        stock: nextStock,
        purchaseLogs: [logEntry, ...widget.data.purchaseLogs],
      ),
    );
  }

  Future<void> _stockDialog(BuildContext context, JsonMap? existing) async {
    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final hsnCtrl =
        TextEditingController(text: existing?['hsn']?.toString() ?? '');
    final qtyCtrl = TextEditingController(
      text: (existing?['qty'] ?? 0).toString(),
    );
    final rateCtrl = TextEditingController(
      text: (existing?['rate'] ?? 0).toString(),
    );
    final costCtrl = TextEditingController(
      text: (existing?['cost'] ?? 0).toString(),
    );
    String category = existing?['category']?.toString() ?? 'Tools';

    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existing == null ? 'Add Stock Item' : 'Edit Stock Item'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: existing == null,
                  decoration: const InputDecoration(labelText: 'Item Name'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: kFixedCategories.contains(category)
                      ? category
                      : kFixedCategories.first,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: kFixedCategories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setLocal(() => category = v ?? 'Tools'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: hsnCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Code / HSN (Optional)'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Qty'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: rateCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(labelText: 'Rate'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: costCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration:
                      const InputDecoration(labelText: 'Cost Rate (Optional)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final nextItem = <String, dynamic>{
      'id': existing?['id'] ?? 'item_$nowMs',
      'createdAtMs': existing?['createdAtMs'] ?? nowMs,
      'updatedAtMs': nowMs,
      'name': nameCtrl.text.trim(),
      'category': category,
      'hsn': hsnCtrl.text.trim(),
      'qty': (int.tryParse(qtyCtrl.text.trim()) ?? 0).clamp(0, 999999),
      'rate': double.parse(
          (double.tryParse(rateCtrl.text.trim()) ?? 0).toStringAsFixed(2)),
      'cost': double.parse(
          (double.tryParse(costCtrl.text.trim()) ?? 0).toStringAsFixed(2)),
    };

    final list = List<JsonMap>.from(widget.data.stock)
      ..removeWhere((e) => e['id'] == nextItem['id'])
      ..insert(0, nextItem);
    CounterFeedback.billSaved();
    await widget.onSave(widget.data.copyWith(stock: list));
  }
}
