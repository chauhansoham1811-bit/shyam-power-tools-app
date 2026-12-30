import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

import 'core.dart';
import 'models.dart';
import 'pdf_engine.dart';

double _dsRound2(double v) => double.parse(v.toStringAsFixed(2));

class DashboardTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  final Future<void> Function() onBackupNow;
  final Future<void> Function(JsonMap, String) onCancelInvoice;
  final Future<void> Function(JsonMap)? onReopenInvoice;
  final Future<void> Function(JsonMap) onDeleteCancelled;
  final Future<void> Function(JsonMap)? onEditInvoice;
  final VoidCallback onOpenNewBill;
  final VoidCallback? onOpenShopTransfer;
  final VoidCallback onOpenClosing;
  final ValueChanged<int> onGoTab;

  const DashboardTab({
    super.key,
    required this.data,
    required this.onSave,
    required this.onBackupNow,
    required this.onCancelInvoice,
    this.onReopenInvoice,
    required this.onDeleteCancelled,
    this.onEditInvoice,
    required this.onOpenNewBill,
    this.onOpenShopTransfer,
    required this.onOpenClosing,
    required this.onGoTab,
  });

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  String _query = '';
  String _filter = 'All';
  bool _todayOnly = true;

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final todayIso = DateFormat('yyyy-MM-dd').format(todayDateOnly());
    final mKey = d.currentMonthKey;

    final todayMarketSales = d.invoices
        .where((i) =>
            !BusinessData.isCancelled(i) &&
            !BusinessData.isShopTransfer(i) &&
            i['date'] == todayIso)
        .fold<double>(
            0, (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));

    final todayShopBills = d.invoices
        .where((i) =>
            !BusinessData.isCancelled(i) &&
            BusinessData.isShopTransfer(i) &&
            i['date'] == todayIso)
        .toList();
    final todayShopVal = todayShopBills.fold<double>(
        0, (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));
    final todayShopQty = todayShopBills.fold<int>(0, (s, i) {
      final items = (i['items'] as List?) ?? const [];
      return s +
          items.fold<int>(
              0, (q, e) => q + (((e as Map)['qty'] as num?)?.toInt() ?? 0));
    });

    final monthSales = d.monthSales(mKey);
    final totalPending = d.parties.fold<double>(0, (s, p) {
      final b = d.partyBalance(p['id'].toString());
      return s + (b > 0 ? b : 0);
    });
    final lowStockCount = d.stock
        .where((s) => ((s['qty'] as num?)?.toInt() ?? 0) <= kLowStockThreshold)
        .length;

    final q = _query.trim().toLowerCase();
    final filtered = d.invoices.where((inv) {
      final cancelled = BusinessData.isCancelled(inv);
      final isShop = BusinessData.isShopTransfer(inv);

      if (_todayOnly && q.isEmpty && inv['date'] != todayIso) return false;
      if (_filter == 'Market' && (cancelled || isShop)) return false;
      if (_filter == 'Shop' && (cancelled || !isShop)) return false;
      if (_filter == 'Cancelled' && !cancelled) return false;

      if (q.isEmpty) return true;
      final billNo = inv['billNo']?.toString().toLowerCase() ?? '';
      final party = inv['partyName']?.toString().toLowerCase() ?? '';
      final bilty = inv['biltyNo']?.toString().toLowerCase() ?? '';
      final date = inv['date']?.toString().toLowerCase() ?? '';
      return billNo.contains(q) ||
          party.contains(q) ||
          bilty.contains(q) ||
          date.contains(q);
    }).toList();

    return CustomScrollView(
      cacheExtent: 600,
      physics: const ClampingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (d.needsWeeklyBackup)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: widget.onBackupNow,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.backup_rounded,
                                size: 17, color: Color(0xFFB45309)),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Weekly backup pending — tap to export JSON backup.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF92400E),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: _kpiCard(
                        title: 'Today Market',
                        value: fmtINR(todayMarketSales),
                        sub: 'Month: ${fmtINR(monthSales)}',
                        color: kSkyDark,
                        icon: Icons.storefront_rounded,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _kpiCard(
                        title: 'Pending Due',
                        value: fmtINR(totalPending),
                        sub: 'Low Stock: $lowStockCount SKU',
                        color: const Color(0xFFB45309),
                        icon: Icons.account_balance_wallet_rounded,
                        onTap: () => widget.onGoTab(3),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _kpiCard(
                        title: 'Today → Shop',
                        value: fmtINR(todayShopVal),
                        sub:
                            '$todayShopQty pcs · ${todayShopBills.length} challan',
                        color: const Color(0xFF047857),
                        icon: Icons.local_shipping_rounded,
                        onTap: () => setState(() => _filter = 'Shop'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _kpiCard(
                        title: 'Backup / Stock',
                        value: '${d.stock.length} SKUs',
                        sub: d.lastBackupDate.isEmpty
                            ? 'Tap to backup'
                            : 'Last: ${d.lastBackupDate}',
                        color: kInkDark,
                        icon: Icons.cloud_done_rounded,
                        onTap: widget.onBackupNow,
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
                          padding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                        onPressed: widget.onOpenNewBill,
                        icon: const Icon(Icons.receipt_long_rounded, size: 18),
                        label: const Text('New Bill',
                            style: TextStyle(fontSize: 12.5)),
                      ),
                    ),
                    if (widget.onOpenShopTransfer != null) ...[
                      const SizedBox(width: 6),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          onPressed: widget.onOpenShopTransfer,
                          icon: const Icon(Icons.local_shipping_rounded,
                              size: 18),
                          label: const Text('Shop Challan',
                              style: TextStyle(fontSize: 12.5)),
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    IconButton.filledTonal(
                      style: IconButton.styleFrom(backgroundColor: kSkyTint),
                      tooltip: 'Daily Closing',
                      onPressed: widget.onOpenClosing,
                      icon: const Icon(Icons.nights_stay_rounded,
                          color: kSkyDark),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search Bill No, Party, LR or Date',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: FilterChip(
                                selectedColor: const Color(0xFFDBEAFE),
                                label: Text(
                                  _todayOnly ? 'Today Only' : 'All Dates',
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700),
                                ),
                                selected: _todayOnly,
                                onSelected: (v) =>
                                    setState(() => _todayOnly = v),
                              ),
                            ),
                            for (final f in const [
                              ('All', 'All'),
                              ('Market', 'Market (SPT)'),
                              ('Shop', 'Shop (SHP)'),
                              ('Cancelled', 'Cancelled'),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  selectedColor: f.$1 == 'Shop'
                                      ? const Color(0xFFECFDF5)
                                      : kSkyTint,
                                  label: Text(f.$2,
                                      style: const TextStyle(fontSize: 11.5)),
                                  selected: _filter == f.$1,
                                  onSelected: (_) =>
                                      setState(() => _filter = f.$1),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 2),
                  child: Text(
                    q.isNotEmpty
                        ? 'Search Results (${filtered.length})'
                        : (_todayOnly
                            ? "Today's Bills · $todayIso (${filtered.length})"
                            : 'All Bills (${filtered.length})'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: kInkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (filtered.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: GlassEmptyState(
              icon: Icons.receipt_long_rounded,
              title: _todayOnly && q.isEmpty
                  ? 'No Bills Today'
                  : 'No Records Found',
              subtitle: _todayOnly && q.isEmpty
                  ? 'Past bills are safely inside each Party Folder.'
                  : 'Create a market bill or shop transfer challan.',
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 125),
            sliver: SliverList.builder(
              itemCount: filtered.length,
              itemBuilder: (_, i) {
                final inv = filtered[i];
                final cancelled = BusinessData.isCancelled(inv);
                final isShop = BusinessData.isShopTransfer(inv);
                final isEst = inv['docType'] == kDocTypeEstimate;
                final items = (inv['items'] as List?) ?? const [];
                final totalQty = items.fold<int>(
                  0,
                  (s, e) => s + (((e as Map)['qty'] as num?)?.toInt() ?? 0),
                );
                final totalAmt = (inv['grandTotal'] as num?)?.toDouble() ?? 0;

                return Container(
                  margin: const EdgeInsets.symmetric(vertical: 3.5),
                  padding: const EdgeInsets.fromLTRB(12, 9, 6, 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isShop && !cancelled
                          ? const Color(0xFF6EE7B7)
                          : (cancelled ? const Color(0xFFFECACA) : kSkyBorder),
                      width: 0.9,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${inv['billNo']} · ${inv['partyName'] ?? 'Cash'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: cancelled ? kInkMuted : kInkDark,
                                decoration: cancelled
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (cancelled)
                            StatusBadge.cancelled()
                          else if (isShop)
                            StatusBadge.shopTransfer()
                          else if (isEst)
                            StatusBadge.estimate()
                          else if (inv['partyId'] == 'walk_in')
                            StatusBadge.walkIn(),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${inv['date']} · ${items.length} item(s) · $totalQty pcs${(inv['biltyNo']?.toString().isNotEmpty ?? false) ? ' · ${inv['biltyNo']}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11.5, color: kInkMuted),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            fmtINR(totalAmt),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: isShop
                                  ? const Color(0xFF047857)
                                  : (cancelled ? kInkMuted : kSkyDark),
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Preview PDF',
                            icon: const Icon(Icons.preview_rounded,
                                size: 19, color: kSkyDark),
                            onPressed: () =>
                                openInvoicePreviewDialog(context, inv),
                          ),
                          if (!cancelled && widget.onEditInvoice != null)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Edit',
                              icon: const Icon(Icons.edit_outlined,
                                  size: 19, color: kSkyPrimary),
                              onPressed: () => widget.onEditInvoice!(inv),
                            ),
                          if (cancelled && widget.onReopenInvoice != null)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Re-open',
                              icon: const Icon(Icons.restore_rounded,
                                  size: 19, color: Color(0xFF047857)),
                              onPressed: () => widget.onReopenInvoice!(inv),
                            ),
                          if (cancelled)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Delete Forever',
                              icon: const Icon(Icons.delete_forever_rounded,
                                  size: 19, color: Colors.redAccent),
                              onPressed: () => widget.onDeleteCancelled(inv),
                            )
                          else
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Cancel',
                              icon: const Icon(Icons.block_rounded,
                                  size: 19, color: Colors.redAccent),
                              onPressed: () => _confirmCancel(context, inv),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _kpiCard({
    required String title,
    required String value,
    required String sub,
    required Color color,
    required IconData icon,
    VoidCallback? onTap,
  }) {
    final card = Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kSkyBorder, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: kInkMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, color: kInkMuted),
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: card,
    );
  }

  Future<void> _confirmCancel(BuildContext context, JsonMap inv) async {
    final ctrl = TextEditingController(text: 'Cancelled by user');
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Cancel ${inv['billNo']}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              BusinessData.isShopTransfer(inv)
                  ? 'Stock will be restored back to Godown.'
                  : 'Stock will be restored and bill removed from party balance.',
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(labelText: 'Cancel Reason'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Back'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Cancel Bill'),
          ),
        ],
      ),
    );
    final reason = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true) {
      await widget.onCancelInvoice(inv, reason);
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
  String _cat = 'All';

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final q = _query.trim().toLowerCase();

    final list = d.stock.where((s) {
      final qty = (s['qty'] as num?)?.toInt() ?? 0;
      if (_cat == 'Low' && qty > kLowStockThreshold) return false;
      if (_cat != 'All' && _cat != 'Low') {
        if ((s['category']?.toString() ?? 'Tools') != _cat) return false;
      }
      if (q.isEmpty) return true;
      final name = s['name']?.toString().toLowerCase() ?? '';
      final hsn = s['hsn']?.toString().toLowerCase() ?? '';
      return name.contains(q) || hsn.contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search Item Name or HSN',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                style: IconButton.styleFrom(backgroundColor: kSkyTint),
                tooltip: 'Stock List PDF',
                icon: const Icon(Icons.picture_as_pdf_rounded, color: kSkyDark),
                onPressed: () async {
                  final bytes = await buildFullStockPdfBytes(d.stock);
                  await Printing.sharePdf(
                    bytes: bytes,
                    filename:
                        'stock_list_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf',
                  );
                },
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                style: IconButton.styleFrom(backgroundColor: kSkyPrimary),
                tooltip: 'Add Item',
                icon: const Icon(Icons.add_rounded, color: Colors.white),
                onPressed: () => _itemDialog(context, null),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (final c in ['All', 'Low', ...kFixedCategories])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    selectedColor: kSkyTint,
                    label: Text(
                      c == 'Low' ? 'Low Stock (≤$kLowStockThreshold)' : c,
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: _cat == c,
                    onSelected: (_) => setState(() => _cat = c),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const GlassEmptyState(
                  icon: Icons.inventory_2_rounded,
                  title: 'No Stock Items',
                  subtitle: 'Tap "+" above to add your tools or spare parts.',
                )
              : ListView.builder(
                  addAutomaticKeepAlives: false,
                  cacheExtent: 600,
                  physics: const ClampingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 125),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final s = list[i];
                    final qty = (s['qty'] as num?)?.toInt() ?? 0;
                    final rate = (s['rate'] as num?)?.toDouble() ?? 0;
                    final cost = (s['cost'] as num?)?.toDouble() ?? 0;
                    final isLow = qty <= kLowStockThreshold;
                    final isZero = qty <= 0;

                    return Container(
                      margin: const EdgeInsets.symmetric(vertical: 3.5),
                      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isZero
                              ? const Color(0xFFFCA5A5)
                              : (isLow ? const Color(0xFFFDE68A) : kSkyBorder),
                          width: 0.9,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s['name']?.toString() ?? '-',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                    color: kInkDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${s['category'] ?? 'Tools'}${(s['hsn']?.toString().isNotEmpty ?? false) ? ' · HSN: ${s['hsn']}' : ''}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: kInkMuted,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Rate: ${fmtINR(rate)}${cost > 0 ? '  ·  Cost: ${fmtINR(cost)}' : ''}',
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
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: isZero
                                  ? const Color(0xFFFEF2F2)
                                  : (isLow
                                      ? const Color(0xFFFFFBEB)
                                      : const Color(0xFFECFDF5)),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: isZero
                                    ? const Color(0xFFFECACA)
                                    : (isLow
                                        ? const Color(0xFFFDE68A)
                                        : const Color(0xFFA7F3D0)),
                              ),
                            ),
                            child: Text(
                              isZero ? 'OUT' : '$qty pcs',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: isZero
                                    ? const Color(0xFFB91C1C)
                                    : (isLow
                                        ? const Color(0xFFB45309)
                                        : const Color(0xFF047857)),
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Stock Inward',
                            icon: const Icon(Icons.add_box_outlined,
                                size: 20, color: Color(0xFF047857)),
                            onPressed: () =>
                                _purchaseInwardDialog(context, s),
                          ),
                          PopupMenuButton<String>(
                            padding: EdgeInsets.zero,
                            iconSize: 20,
                            onSelected: (v) async {
                              if (v == 'edit') {
                                await _itemDialog(context, s);
                              } else if (v == 'delete') {
                                await _deleteItem(context, s);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                  value: 'edit', child: Text('Edit Item')),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete Item',
                                    style:
                                        TextStyle(color: Colors.redAccent)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _itemDialog(BuildContext context, JsonMap? existing) async {
    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final hsnCtrl =
        TextEditingController(text: existing?['hsn']?.toString() ?? '');
    final qtyCtrl =
        TextEditingController(text: (existing?['qty'] ?? 0).toString());
    final rateCtrl =
        TextEditingController(text: (existing?['rate'] ?? 0).toString());
    final costCtrl =
        TextEditingController(text: (existing?['cost'] ?? 0).toString());
    String category = existing?['category']?.toString() ?? 'Tools';
    if (!kFixedCategories.contains(category)) category = 'Tools';

    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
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
                  value: category,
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
                      const InputDecoration(labelText: 'HSN / Code (Optional)'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Godown Qty'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: rateCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration:
                            const InputDecoration(labelText: 'Wholesale Rate'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: costCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Purchase Cost (Optional)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    final name = nameCtrl.text.trim();
    final hsn = hsnCtrl.text.trim();
    final qty = (int.tryParse(qtyCtrl.text.trim()) ?? 0).clamp(0, 999999);
    final rate = _dsRound2(double.tryParse(rateCtrl.text.trim()) ?? 0);
    final cost = _dsRound2(double.tryParse(costCtrl.text.trim()) ?? 0);
    nameCtrl.dispose();
    hsnCtrl.dispose();
    qtyCtrl.dispose();
    rateCtrl.dispose();
    costCtrl.dispose();

    if (ok != true || name.isEmpty) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final JsonMap nextItem = {
      'id': existing?['id'] ?? 'item_$nowMs',
      'name': name,
      'category': category,
      'hsn': hsn,
      'qty': qty,
      'rate': rate,
      'cost': cost,
      'updatedAtMs': nowMs,
    };

    final list = List<JsonMap>.from(widget.data.stock)
      ..removeWhere((e) => e['id'] == nextItem['id'])
      ..insert(0, nextItem);
    CounterFeedback.billSaved();
    await widget.onSave(widget.data.copyWith(stock: list));
  }

  Future<void> _purchaseInwardDialog(BuildContext context, JsonMap s) async {
    final qtyCtrl = TextEditingController();
    final costCtrl = TextEditingController(
      text: ((s['cost'] as num?)?.toDouble() ?? 0) > 0
          ? '${s['cost']}'
          : '${s['rate'] ?? 0}',
    );
    final supplierCtrl = TextEditingController();
    final billCtrl = TextEditingController();

    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Stock Inward: ${s['name']}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Add Qty'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: costCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Unit Cost (₹)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: supplierCtrl,
                decoration:
                    const InputDecoration(labelText: 'Supplier (Optional)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: billCtrl,
                decoration: const InputDecoration(
                    labelText: 'Supplier Bill No (Optional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Add Stock'),
          ),
        ],
      ),
    );
    final addQty = (int.tryParse(qtyCtrl.text.trim()) ?? 0).clamp(0, 999999);
    final unitCost = _dsRound2(double.tryParse(costCtrl.text.trim()) ?? 0);
    final supplier = supplierCtrl.text.trim();
    final billNo = billCtrl.text.trim();
    qtyCtrl.dispose();
    costCtrl.dispose();
    supplierCtrl.dispose();
    billCtrl.dispose();

    if (ok != true || addQty <= 0) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final todayIso = DateFormat('yyyy-MM-dd').format(todayDateOnly());
    final nextStock = widget.data.stock.map((item) {
      if (item['id'] != s['id']) return item;
      final cur = (item['qty'] as num?)?.toInt() ?? 0;
      return {
        ...item,
        'qty': cur + addQty,
        'cost': unitCost > 0 ? unitCost : item['cost'],
        'updatedAtMs': nowMs,
      };
    }).toList();

    final logEntry = <String, dynamic>{
      'id': 'pur_$nowMs',
      'date': todayIso,
      'itemId': s['id'].toString(),
      'itemName': s['name'].toString(),
      'qty': addQty,
      'cost': unitCost,
      'total': _dsRound2(addQty * unitCost),
      'supplier': supplier,
      'billNo': billNo,
    };

    CounterFeedback.billSaved();
    await widget.onSave(
      widget.data.copyWith(
        stock: nextStock,
        purchaseLogs: [logEntry, ...widget.data.purchaseLogs],
      ),
    );
  }

  Future<void> _deleteItem(BuildContext context, JsonMap s) async {
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Remove ${s['name']}?'),
        content: const Text(
          'Item will be removed from Godown stock. You can tap Undo right after.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final prev = widget.data;
    final next = widget.data.stock.where((e) => e['id'] != s['id']).toList();
    await widget.onSave(widget.data.copyWith(stock: next));
    widget.onUndo('${s['name']}', prev);
  }
}

class DraftItemTile extends StatefulWidget {
  final JsonMap item;
  final int availableStock;
  final bool flash;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  const DraftItemTile({
    super.key,
    required this.item,
    required this.availableStock,
    this.flash = false,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  State<DraftItemTile> createState() => _DraftItemTileState();
}

class _DraftItemTileState extends State<DraftItemTile> {
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _rateCtrl;
  late final TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    _qtyCtrl = TextEditingController(text: '${widget.item['qty'] ?? 1}');
    _rateCtrl = TextEditingController(text: '${widget.item['rate'] ?? 0}');
    _noteCtrl = TextEditingController(text: '${widget.item['note'] ?? ''}');
  }

  @override
  void didUpdateWidget(covariant DraftItemTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextQty = '${widget.item['qty'] ?? 1}';
    if (_qtyCtrl.text != nextQty &&
        int.tryParse(_qtyCtrl.text.trim()) != widget.item['qty']) {
      _qtyCtrl.text = nextQty;
    }
  }

  void _recalc() {
    final q = (int.tryParse(_qtyCtrl.text.trim()) ?? 0).clamp(0, 999999);
    final r = _dsRound2(double.tryParse(_rateCtrl.text.trim()) ?? 0);
    widget.item['qty'] = q;
    widget.item['rate'] = r;
    widget.item['amount'] = _dsRound2(q * r);
    widget.item['note'] = _noteCtrl.text.trim();
    widget.onChanged();
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _rateCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isManual = widget.item['manual'] == true;
    final qty = (widget.item['qty'] as num?)?.toInt() ?? 0;
    final amt = (widget.item['amount'] as num?)?.toDouble() ?? 0;
    final overStock = !isManual && qty > widget.availableStock;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: widget.flash
            ? kSkyTint
            : (overStock ? const Color(0xFFFFFBEB) : Colors.white),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: overStock ? const Color(0xFFFDE68A) : kSkyBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${widget.item['name']}${isManual ? ' (Manual)' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: kInkDark,
                  ),
                ),
              ),
              Text(
                fmtINR(amt),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: kSkyDark,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded,
                    size: 17, color: Colors.redAccent),
                onPressed: widget.onRemove,
              ),
            ],
          ),
          Row(
            children: [
              SizedBox(
                width: 68,
                child: TextField(
                  controller: _qtyCtrl,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 12.5),
                  decoration: InputDecoration(
                    labelText: isManual ? 'Qty' : 'Stk:${widget.availableStock}',
                    isDense: true,
                  ),
                  onChanged: (_) => _recalc(),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 96,
                child: TextField(
                  controller: _rateCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(fontSize: 12.5),
                  decoration: const InputDecoration(
                    labelText: 'Rate',
                    isDense: true,
                  ),
                  onChanged: (_) => _recalc(),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _noteCtrl,
                  style: const TextStyle(fontSize: 12),
                  decoration: const InputDecoration(
                    labelText: 'Note',
                    isDense: true,
                  ),
                  onChanged: (_) => _recalc(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
