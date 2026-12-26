import 'dart:math' as math;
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
  final VoidCallback onBackupNow;
  final Future<void> Function(JsonMap, String) onCancelInvoice;
  final Future<void> Function(JsonMap) onDeleteCancelled;
  final Future<void> Function(JsonMap) onEditInvoice;
  final VoidCallback onOpenNewBill;
  final VoidCallback onOpenClosing;
  final ValueChanged<int> onGoTab;

  const DashboardTab({
    super.key,
    required this.data,
    required this.onSave,
    required this.onBackupNow,
    required this.onCancelInvoice,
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
  String _search = '';
  String _statusFilter = 'all';
  DateTimeRange? _range;
  bool _showAnalytics = false;

  Widget _kpiCard(
    String title,
    double numericValue,
    String sub,
    Color accent, {
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: BouncyTap(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: GlassCard(
          radius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  color: kInkMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              SmoothInrText(
                value: numericValue,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
              const SizedBox(height: 2),
              Text(sub, style: const TextStyle(fontSize: 11, color: kInkMuted)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool primary = false,
  }) {
    return BouncyTap(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        CounterFeedback.tapLight();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: primary
              ? const LinearGradient(colors: [Color(0xFF38BDF8), kSkyPrimary])
              : LinearGradient(
                  colors: [
                    Colors.white.withOpacity(0.92),
                    kSkyLight.withOpacity(0.82),
                  ],
                ),
          border: Border.all(
            color: primary ? kSkyPrimary : Colors.white.withOpacity(0.95),
          ),
          boxShadow: [
            BoxShadow(
              color: (primary ? kSkyPrimary : kSkyDark).withOpacity(0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: primary ? Colors.white : kSkyDark),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: primary ? Colors.white : kInkDark,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final todayBills = data.invoices
        .where((i) => !BusinessData.isCancelled(i) && i['date'] == today)
        .toList();
    final todaySales = todayBills.fold<double>(
      0,
      (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0),
    );
    final mKey = data.currentMonthKey;
    final pKey = data.prevMonthKey;
    final salesTarget = data.salesTargetForMonth(mKey);
    final colTarget = data.collectionTargetForMonth(mKey);
    final salesDone = data.monthSales(mKey);
    final colDone = data.monthCollected(mKey);
    final prevSales = data.monthSales(pKey);
    final overdue = data.overdueInvoices21Days();

    final lowCount = data.stock
        .where((s) => ((s['qty'] as num?)?.toInt() ?? 0) <= kLowStockThreshold)
        .length;
    final stockValue = data.stock.fold<double>(
      0,
      (s, item) =>
          s +
          (((item['qty'] as num?)?.toInt() ?? 0) *
              ((item['rate'] as num?)?.toDouble() ?? 0)),
    );

    final diffPct =
        prevSales <= 0 ? 100.0 : (((salesDone - prevSales) / prevSales) * 100);

    final totalPending = data.parties.fold<double>(
      0,
      (s, p) {
        final b = data.partyBalance(p['id'].toString());
        return s + (b > 0 ? b : 0);
      },
    );

    final q = _search.trim().toLowerCase();
    final filteredBills = data.invoices.where((inv) {
      final cancelled = BusinessData.isCancelled(inv);
      if (_statusFilter == 'active' && cancelled) return false;
      if (_statusFilter == 'cancelled' && !cancelled) return false;
      if (_range != null) {
        final d = DateTime.tryParse(inv['date']?.toString() ?? '');
        if (d == null || d.isBefore(_range!.start) || d.isAfter(_range!.end)) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        final hay =
            '${inv['billNo']} ${inv['partyName']} ${inv['biltyNo'] ?? ''}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return ListView.builder(
      addAutomaticKeepAlives: false,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      cacheExtent: 900,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 125),
      itemCount: filteredBills.isEmpty ? 2 : filteredBills.length + 1,
      itemBuilder: (context, idx) {
        if (idx == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (data.needsWeeklyBackup)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: BouncyTap(
                    onTap: widget.onBackupNow,
                    child: const GlassCard(
                      tintColor: Color(0xFFFFFBEB),
                      borderColor: Color(0xFFFDE68A),
                      padding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(Icons.backup_outlined,
                            color: Color(0xFFB45309)),
                        title: Text(
                          'Weekly JSON Backup Reminder',
                          style: TextStyle(
                            color: Color(0xFF92400E),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text('Tap to save a safe copy of your data'),
                        trailing: Icon(Icons.download_rounded,
                            color: Color(0xFF92400E)),
                      ),
                    ),
                  ),
                ),
              if (overdue.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: BouncyTap(
                    onTap: () => widget.onGoTab(3),
                    child: GlassCard(
                      tintColor: const Color(0xFFFEF2F2),
                      borderColor: const Color(0xFFFECACA),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 2),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: const Icon(Icons.warning_amber_rounded,
                            color: Colors.red),
                        title: Text(
                          '${overdue.length} Bill(s) Overdue 21+ Days',
                          style: const TextStyle(
                            color: Color(0xFF991B1B),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios,
                            size: 14, color: Color(0xFF991B1B)),
                      ),
                    ),
                  ),
                ),
              Row(
                children: [
                  _kpiCard(
                    'Pending Receivable',
                    totalPending,
                    'Tap to collect',
                    kSkyDark,
                    onTap: () => widget.onGoTab(3),
                  ),
                  const SizedBox(width: 8),
                  _kpiCard(
                    'Today Sales',
                    todaySales,
                    '${todayBills.length} bill(s)',
                    kSkyPrimary,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _kpiCard(
                    'Month Net ($mKey)',
                    salesDone,
                    'MoM ${diffPct >= 0 ? '+' : ''}${diffPct.toStringAsFixed(0)}%',
                    const Color(0xFF0F766E),
                  ),
                  const SizedBox(width: 8),
                  _kpiCard(
                    'Stock Value',
                    stockValue,
                    '$lowCount low stock',
                    lowCount > 0 ? const Color(0xFFB45309) : kInkDark,
                    onTap: () => widget.onGoTab(1),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _quickChip(
                      icon: Icons.add_box_outlined,
                      label: 'New Bill',
                      primary: true,
                      onTap: widget.onOpenNewBill,
                    ),
                    const SizedBox(width: 8),
                    _quickChip(
                      icon: Icons.payments_outlined,
                      label: 'Collect',
                      onTap: () => widget.onGoTab(3),
                    ),
                    const SizedBox(width: 8),
                    _quickChip(
                      icon: Icons.inventory_2_outlined,
                      label: 'Low Stock ($lowCount)',
                      onTap: () => widget.onGoTab(1),
                    ),
                    const SizedBox(width: 8),
                    _quickChip(
                      icon: Icons.nights_stay_outlined,
                      label: 'Closing',
                      onTap: widget.onOpenClosing,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              GlassCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      dense: true,
                      title: const Text(
                        'Targets & MoM Analytics',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Sales ${(salesTarget == 0 ? 0 : (salesDone / salesTarget * 100)).clamp(0, 999).toStringAsFixed(0)}% | Collected ${(colTarget == 0 ? 0 : (colDone / colTarget * 100)).clamp(0, 999).toStringAsFixed(0)}%',
                      ),
                      trailing: Icon(
                        _showAnalytics ? Icons.expand_less : Icons.expand_more,
                        color: kSkyDark,
                      ),
                      onTap: () =>
                          setState(() => _showAnalytics = !_showAnalytics),
                    ),
                    AnimatedCrossFade(
                      duration: const Duration(milliseconds: 220),
                      crossFadeState: _showAnalytics
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      firstChild: const SizedBox.shrink(),
                      secondChild: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _BarRow(
                              label: 'Sales vs Target',
                              value: salesDone,
                              max: salesTarget,
                              color: kSkyPrimary,
                            ),
                            const SizedBox(height: 6),
                            _BarRow(
                              label: 'Collection vs Target',
                              value: colDone,
                              max: colTarget,
                              color: const Color(0xFF0EA5E9),
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => _editTargets(
                                    context, mKey, salesTarget, colTarget),
                                icon: const Icon(Icons.edit,
                                    size: 16, color: kSkyDark),
                                label: const Text('Edit Targets',
                                    style: TextStyle(color: kSkyDark)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      decoration: const InputDecoration(
                        labelText: 'Search Bill No., Party or LR',
                        prefixIcon: Icon(Icons.search),
                        isDense: true,
                      ),
                      onChanged: (v) => setState(() => _search = v),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.date_range, color: kSkyDark),
                    onPressed: () async {
                      final picked = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2024, 1, 1),
                        lastDate: todayDateOnly(),
                      );
                      if (picked != null) setState(() => _range = picked);
                    },
                  ),
                  if (_range != null)
                    IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _range = null),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              SegmentedButton<String>(
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: kSkyTint,
                  selectedForegroundColor: kSkyDark,
                ),
                selected: {_statusFilter},
                onSelectionChanged: (v) =>
                    setState(() => _statusFilter = v.first),
                segments: const [
                  ButtonSegment(value: 'all', label: Text('All')),
                  ButtonSegment(value: 'active', label: Text('Active')),
                  ButtonSegment(value: 'cancelled', label: Text('Cancelled')),
                ],
              ),
              const SizedBox(height: 6),
            ],
          );
        }

        if (filteredBills.isEmpty) {
          return const GlassEmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'No Invoices Found',
            subtitle: 'Tap "New Bill" below or adjust your search filter.',
          );
        }

        final inv = filteredBills[idx - 1];
        final cancelled = BusinessData.isCancelled(inv);
        final isEstimate = inv['docType'] == 'estimate';
        final isWalkIn = inv['partyId'] == 'walk_in';

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3.5),
          child: BouncyTap(
            borderRadius: BorderRadius.circular(18),
            onTap: () => openInvoicePreviewDialog(context, inv),
            onLongPress: cancelled
                ? () => widget.onDeleteCancelled(inv)
                : () async {
                    final reasonCtrl =
                        TextEditingController(text: 'Cancelled by user');
                    final ok = await showGlassDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: Text('Cancel ${inv['billNo']}?'),
                        content: TextField(
                          controller: reasonCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Cancellation Reason',
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Keep'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Cancel Bill'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await widget.onCancelInvoice(inv, reasonCtrl.text.trim());
                    }
                  },
            child: GlassCard(
              radius: 18,
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              tintColor: cancelled ? const Color(0xFFFEF2F2) : null,
              borderColor: cancelled ? const Color(0xFFFECACA) : null,
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: cancelled
                          ? const Color(0xFFFEE2E2)
                          : (isEstimate ? const Color(0xFFFEF3C7) : kSkyTint),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      cancelled
                          ? Icons.block_rounded
                          : Icons.receipt_long_rounded,
                      size: 19,
                      color: cancelled
                          ? Colors.redAccent
                          : (isEstimate ? const Color(0xFFB45309) : kSkyDark),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${inv['billNo']} · ${inv['partyName']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: kInkDark,
                            decoration: cancelled
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${inv['date']}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: kInkMuted,
                              ),
                            ),
                            if (cancelled) StatusBadge.cancelled(),
                            if (!cancelled && isEstimate)
                              StatusBadge.estimate(),
                            if (!cancelled && isWalkIn) StatusBadge.walkIn(),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        fmtINR((inv['grandTotal'] as num?) ?? 0),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: cancelled ? Colors.redAccent : kSkyDark,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (cancelled)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              tooltip: 'Permanently Delete Cancelled Bill',
                              icon: const Icon(Icons.delete_forever_rounded,
                                  size: 20, color: Colors.redAccent),
                              onPressed: () => widget.onDeleteCancelled(inv),
                            )
                          else
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              tooltip: 'Edit Bill',
                              icon: const Icon(Icons.edit_outlined,
                                  size: 18, color: kInkMuted),
                              onPressed: () => widget.onEditInvoice(inv),
                            ),
                          const SizedBox(width: 8),
                          const Icon(Icons.print_outlined,
                              color: kSkyDark, size: 18),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _editTargets(
    BuildContext context,
    String mKey,
    double sCur,
    double cCur,
  ) async {
    final sCtrl = TextEditingController(text: sCur.toInt().toString());
    final cCtrl = TextEditingController(text: cCur.toInt().toString());
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Edit Targets ($mKey)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: sCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Sales Target'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: cCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Collection Target'),
            ),
          ],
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
    );
    if (ok != true) return;
    final map = Map<String, JsonMap>.from(widget.data.monthlyTargets);
    map[mKey] = {
      'salesTarget': double.tryParse(sCtrl.text.trim()) ?? sCur,
      'collectionTarget': double.tryParse(cCtrl.text.trim()) ?? cCur,
    };
    await widget.onSave(widget.data.copyWith(monthlyTargets: map));
  }
}

class _BarRow extends StatelessWidget {
  final String label;
  final double value;
  final double max;
  final Color color;

  const _BarRow({
    required this.label,
    required this.value,
    required this.max,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label),
            Text(
              fmtINR(value),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 10,
            color: color,
            backgroundColor: kSkyTint,
          ),
        ),
      ],
    );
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
  String _category = 'All';
  String _velocity = 'all';
  String _searchQuery = '';
  bool _exportingPdf = false;

  @override
  Widget build(BuildContext context) {
    final soldMap = <String, int>{};
    final sold60Map = <String, int>{};
    final now = DateTime.now();
    final cutoff30 = now.subtract(const Duration(days: 30));
    final cutoff60 = now.subtract(const Duration(days: 60));

    for (final inv in widget.data.invoices) {
      if (BusinessData.isCancelled(inv)) continue;
      final d = DateTime.tryParse(inv['date']?.toString() ?? '');
      if (d == null) continue;
      for (final it in ((inv['items'] as List?) ?? const [])) {
        final m = JsonMap.from(it as Map);
        if (m['manual'] == true) continue;
        final id = m['itemId']?.toString() ?? '';
        final qty = (m['qty'] as num?)?.toInt() ?? 0;
        if (!d.isBefore(cutoff30)) {
          soldMap[id] = (soldMap[id] ?? 0) + qty;
        }
        if (!d.isBefore(cutoff60)) {
          sold60Map[id] = (sold60Map[id] ?? 0) + qty;
        }
      }
    }

    final catValue = <String, double>{
      for (final c in kFixedCategories) c: 0,
    };
    for (final s in widget.data.stock) {
      final c = kFixedCategories.contains(s['category'])
          ? s['category'].toString()
          : 'Tools';
      final qty = (s['qty'] as num?)?.toInt() ?? 0;
      final rate = (s['rate'] as num?)?.toDouble() ?? 0;
      catValue[c] = (catValue[c] ?? 0) + (qty * rate);
    }

    final lowStockItems = widget.data.stock
        .where((s) => ((s['qty'] as num?)?.toInt() ?? 0) <= kLowStockThreshold)
        .toList();
    final deadStockItems = widget.data.stock
        .where((s) => (sold60Map[s['id']?.toString() ?? ''] ?? 0) == 0)
        .toList();

    final q = _searchQuery.trim().toLowerCase();
    final filtered = widget.data.stock.where((s) {
      final name = s['name']?.toString().toLowerCase() ?? '';
      final hsn = s['hsn']?.toString().toLowerCase() ?? '';
      if (q.isNotEmpty && !name.contains(q) && !hsn.contains(q)) return false;
      final cat = s['category']?.toString() ?? 'Tools';
      if (_category != 'All' && cat != _category) return false;
      final sold = soldMap[s['id']?.toString() ?? ''] ?? 0;
      if (_velocity == 'fast') return sold >= 5;
      if (_velocity == 'slow') return sold == 0;
      return true;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
          child: TextField(
            decoration: const InputDecoration(
              labelText: 'Search Stock Item by Name or Code',
              prefixIcon: Icon(Icons.search),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: kFixedCategories
                  .map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Chip(
                        backgroundColor: kSkyTint,
                        side: const BorderSide(color: kSkyBorder),
                        label: Text('$c: ${fmtINR(catValue[c] ?? 0)}'),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              if (lowStockItems.isNotEmpty)
                ActionChip(
                  avatar: const Icon(Icons.playlist_add_check,
                      size: 18, color: kSkyDark),
                  label: Text('Reorder (${lowStockItems.length})'),
                  onPressed: () {
                    final text = lowStockItems.map((e) {
                      final cur = (e['qty'] as num?)?.toInt() ?? 0;
                      final suggest = math.max(5, 10 - cur);
                      return '• ${e['name']} (Stock: $cur -> Order ~$suggest)';
                    }).join('\n');
                    showGlassDialog(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Low-Stock Reorder List'),
                        content: SingleChildScrollView(
                          child: SelectableText(text),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () {
                              openWhatsAppDirect(
                                context: context,
                                phoneRaw: '',
                                message:
                                    '*$kFirmName — Reorder Requirement*\n\n$text',
                              );
                            },
                            child: const Text('Share WhatsApp'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('OK'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              const SizedBox(width: 6),
              ActionChip(
                avatar: const Icon(Icons.hourglass_empty,
                    size: 18, color: kSkyDark),
                label: Text('Dead 60d (${deadStockItems.length})'),
                onPressed: () => showGlassDialog(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Dead Stock (60d Zero Sales)'),
                    content: SingleChildScrollView(
                      child: Text(
                        deadStockItems.isEmpty
                            ? 'None'
                            : deadStockItems
                                .map((e) => '• ${e['name']}')
                                .join('\n'),
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('OK'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _category,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    isDense: true,
                  ),
                  items: ['All', ...kFixedCategories]
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setState(() => _category = v ?? 'All'),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                style: IconButton.styleFrom(backgroundColor: kSkyTint),
                tooltip: 'Export Stock PDF (1000+ MultiPage)',
                icon: _exportingPdf
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.picture_as_pdf, color: kSkyDark),
                onPressed: _exportingPdf
                    ? null
                    : () async {
                        setState(() => _exportingPdf = true);
                        try {
                          final bytes =
                              await buildStockPdfBytes(filtered, _category);
                          await Printing.sharePdf(
                            bytes: bytes,
                            filename: 'stock_${_category}.pdf',
                          );
                        } finally {
                          if (mounted) setState(() => _exportingPdf = false);
                        }
                      },
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                style: IconButton.styleFrom(backgroundColor: kSkyTint),
                tooltip: 'Add Stock Item',
                icon: const Icon(Icons.add, color: kSkyDark),
                onPressed: () => _editStockDialog(context, null),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: SegmentedButton<String>(
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: kSkyTint,
              selectedForegroundColor: kSkyDark,
            ),
            selected: {_velocity},
            onSelectionChanged: (v) => setState(() => _velocity = v.first),
            segments: const [
              ButtonSegment(value: 'all', label: Text('All')),
              ButtonSegment(value: 'fast', label: Text('30d Fast')),
              ButtonSegment(value: 'slow', label: Text('30d Zero')),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const GlassEmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'No Stock Items Found',
                  subtitle: 'Tap the "+" button above to add a new stock item.',
                )
              : ListView.builder(
                  addAutomaticKeepAlives: false,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  cacheExtent: 900,
                  padding: const EdgeInsets.fromLTRB(10, 2, 10, 125),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final s = filtered[i];
                    final qty = (s['qty'] as num?)?.toInt() ?? 0;
                    final isLow = qty <= kLowStockThreshold;
                    final sold = soldMap[s['id']?.toString() ?? ''] ?? 0;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3.5),
                      child: BouncyTap(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => _editStockDialog(context, s),
                        child: GlassCard(
                          radius: 18,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          tintColor: isLow ? const Color(0xFFFEF2F2) : null,
                          borderColor: isLow ? const Color(0xFFFECACA) : null,
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${s['name']}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${s['category']} | Qty: $qty | 30d: $sold | HSN: ${s['hsn'] ?? '-'}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  fmtINR((s['rate'] as num?) ?? 0),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: kSkyDark,
                                    fontFeatures: [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.tune, color: kSkyDark),
                                  onPressed: () =>
                                      _adjustStockDialog(context, s),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.redAccent),
                                  onPressed: () async {
                                    final ok = await showGlassDialog<bool>(
                                      context: context,
                                      builder: (_) => AlertDialog(
                                        title: Text('Delete ${s['name']}?'),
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
                                            child: const Text('Delete'),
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
                                        widget.data.copyWith(stock: next));
                                    widget.onUndo('${s['name']}', prev);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _adjustStockDialog(BuildContext context, JsonMap item) async {
    final deltaCtrl = TextEditingController(text: '-1');
    final reasonCtrl = TextEditingController(text: 'Damage / Loss');
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Adjust ${item['name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: deltaCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Delta (+/- Qty)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(labelText: 'Reason'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final delta = int.tryParse(deltaCtrl.text.trim()) ?? 0;
    final cur = (item['qty'] as num?)?.toInt() ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final updatedItem = {
      ...item,
      'qty': (cur + delta).clamp(0, 999999),
      'updatedAtMs': nowMs,
    };
    final nextStock = List<JsonMap>.from(widget.data.stock)
      ..removeWhere((s) => s['id'] == item['id'])
      ..insert(0, updatedItem);
    final log = [
      {
        'id': 'adj_$nowMs',
        'itemId': item['id'],
        'name': item['name'],
        'delta': delta,
        'reason': reasonCtrl.text.trim(),
        'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
      },
      ...widget.data.stockAdjustments,
    ];
    CounterFeedback.billSaved();
    await widget.onSave(
      widget.data.copyWith(stock: nextStock, stockAdjustments: log),
    );
  }

  Future<void> _editStockDialog(BuildContext context, JsonMap? existing) async {
    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final hsnCtrl =
        TextEditingController(text: existing?['hsn']?.toString() ?? '');
    String cat = kFixedCategories.contains(existing?['category'])
        ? existing!['category'].toString()
        : 'Tools';
    final qtyCtrl =
        TextEditingController(text: (existing?['qty'] ?? 0).toString());
    final costCtrl =
        TextEditingController(text: (existing?['cost'] ?? 0).toString());
    final rateCtrl =
        TextEditingController(text: (existing?['rate'] ?? 0).toString());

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
                const SizedBox(height: 6),
                TextField(
                  controller: hsnCtrl,
                  decoration:
                      const InputDecoration(labelText: 'HSN / Part Code'),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: cat,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: kFixedCategories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setLocal(() => cat = v ?? cat),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Qty'),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: costCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Purchase Cost'),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: rateCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Sell Rate'),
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
      'hsn': hsnCtrl.text.trim(),
      'category': cat,
      'qty': int.tryParse(qtyCtrl.text.trim()) ?? 0,
      'cost': double.tryParse(costCtrl.text.trim()) ?? 0,
      'rate': double.tryParse(rateCtrl.text.trim()) ?? 0,
    };

    final list = List<JsonMap>.from(widget.data.stock)
      ..removeWhere((e) => e['id'] == nextItem['id'])
      ..insert(0, nextItem);
    CounterFeedback.billSaved();
    await widget.onSave(widget.data.copyWith(stock: list));
  }
}
