import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'core.dart';
import 'models.dart';

double _tRound2(double v) => double.parse(v.toStringAsFixed(2));

class TargetsTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;

  const TargetsTab({
    super.key,
    required this.data,
    required this.onSave,
  });

  @override
  State<TargetsTab> createState() => _TargetsTabState();
}

class _DayBucket {
  final DateTime date;
  final String iso;
  double sales;
  double collected;
  double shopVal;
  int shopQty;

  _DayBucket({
    required this.date,
    required this.iso,
    this.sales = 0,
    this.collected = 0,
    this.shopVal = 0,
    this.shopQty = 0,
  });
}

class _TargetsTabState extends State<TargetsTab> {
  late DateTime _selectedMonth;
  bool _showMonthlyChart = false; // false = 7-day weekly, true = monthly
  String _metric = 'All'; // All | Sales | Collection | Shop
  String? _selectedDayIso;

  @override
  void initState() {
    super.initState();
    final t = todayDateOnly();
    _selectedMonth = DateTime(t.year, t.month, 1);
  }

  String get _monthKey => DateFormat('yyyy-MM').format(_selectedMonth);

  void _shiftMonth(int delta) {
    setState(() {
      _selectedMonth =
          DateTime(_selectedMonth.year, _selectedMonth.month + delta, 1);
      _selectedDayIso = null;
    });
  }

  double _shopTargetForMonth(BusinessData d, String mKey) {
    final raw = d.monthlyTargets[mKey]?['shopTarget'];
    if (raw is num && raw > 0) return raw.toDouble();
    return 200000;
  }

  Future<void> _editTargetsDialog(BuildContext context, BusinessData d) async {
    final mKey = _monthKey;
    final salesCtrl = TextEditingController(
      text: d.salesTargetForMonth(mKey).toStringAsFixed(0),
    );
    final colCtrl = TextEditingController(
      text: d.collectionTargetForMonth(mKey).toStringAsFixed(0),
    );
    final shopCtrl = TextEditingController(
      text: _shopTargetForMonth(d, mKey).toStringAsFixed(0),
    );

    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(
          'Targets · ${DateFormat('MMM yyyy').format(_selectedMonth)}',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: salesCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Market Sales Target (₹)',
                  prefixIcon: Icon(Icons.storefront_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: colCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Collection Target (₹)',
                  prefixIcon:
                      Icon(Icons.account_balance_wallet_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: shopCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Shop Transfer Target (₹)',
                  prefixIcon: Icon(Icons.local_shipping_rounded, size: 18),
                ),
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
            style: FilledButton.styleFrom(backgroundColor: kSkyPrimary),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Save Targets'),
          ),
        ],
      ),
    );

    final sVal =
        _tRound2((double.tryParse(salesCtrl.text.trim()) ?? 500000).clamp(1, 999999999));
    final cVal =
        _tRound2((double.tryParse(colCtrl.text.trim()) ?? 450000).clamp(1, 999999999));
    final shVal =
        _tRound2((double.tryParse(shopCtrl.text.trim()) ?? 200000).clamp(1, 999999999));
    salesCtrl.dispose();
    colCtrl.dispose();
    shopCtrl.dispose();

    if (ok != true) return;
    final nextTargets = Map<String, JsonMap>.from(d.monthlyTargets);
    nextTargets[mKey] = {
      'salesTarget': sVal,
      'collectionTarget': cVal,
      'shopTarget': shVal,
    };
    CounterFeedback.billSaved();
    await widget.onSave(d.copyWith(monthlyTargets: nextTargets));
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final mKey = _monthKey;
    final today = todayDateOnly();
    final isCurrentMonth =
        _selectedMonth.year == today.year && _selectedMonth.month == today.month;
    final daysInMonth =
        DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).day;
    final elapsedDays = isCurrentMonth ? today.day : daysInMonth;
    final remainingDays =
        isCurrentMonth ? math.max(1, daysInMonth - today.day + 1) : 0;

    final salesTarget = d.salesTargetForMonth(mKey);
    final colTarget = d.collectionTargetForMonth(mKey);
    final shopTarget = _shopTargetForMonth(d, mKey);

    final monthSales = d.monthSales(mKey);
    final monthCol = d.monthCollected(mKey);
    final monthShopVal = d.monthShopTransferValue(mKey);
    final monthShopQty = d.monthShopTransferQty(mKey);
    final monthPurchase = d.monthPurchaseTotal(mKey);

    final shopChallansCount = d.invoices
        .where((i) =>
            !BusinessData.isCancelled(i) &&
            BusinessData.isShopTransfer(i) &&
            (i['date']?.toString() ?? '').startsWith(mKey))
        .length;

    final salesPct =
        salesTarget > 0 ? (monthSales / salesTarget).clamp(0.0, 2.0) : 0.0;
    final colPct =
        colTarget > 0 ? (monthCol / colTarget).clamp(0.0, 2.0) : 0.0;
    final shopPct =
        shopTarget > 0 ? (monthShopVal / shopTarget).clamp(0.0, 2.0) : 0.0;

    final salesRem = math.max(0.0, salesTarget - monthSales);
    final colRem = math.max(0.0, colTarget - monthCol);
    final effPct = monthSales > 0 ? (monthCol / monthSales) * 100 : 0.0;

    // Build day buckets for chart
    final bucketMap = <String, _DayBucket>{};
    final chartDays = <_DayBucket>[];
    if (_showMonthlyChart) {
      for (int day = 1; day <= daysInMonth; day++) {
        final dt = DateTime(_selectedMonth.year, _selectedMonth.month, day);
        final iso = DateFormat('yyyy-MM-dd').format(dt);
        final b = _DayBucket(date: dt, iso: iso);
        bucketMap[iso] = b;
        chartDays.add(b);
      }
    } else {
      final anchor = isCurrentMonth
          ? today
          : DateTime(_selectedMonth.year, _selectedMonth.month, daysInMonth);
      for (int i = 6; i >= 0; i--) {
        final dt = anchor.subtract(Duration(days: i));
        final iso = DateFormat('yyyy-MM-dd').format(dt);
        final b = _DayBucket(date: dt, iso: iso);
        bucketMap[iso] = b;
        chartDays.add(b);
      }
    }

    // Aggregate invoices & payments into buckets
    final partyTotals = <String, double>{};
    final itemQtyTotals = <String, int>{};

    for (final inv in d.invoices) {
      if (BusinessData.isCancelled(inv)) continue;
      final iso = inv['date']?.toString() ?? '';
      final isShop = BusinessData.isShopTransfer(inv);
      final amt = (inv['grandTotal'] as num?)?.toDouble() ?? 0;
      final items = (inv['items'] as List?) ?? const [];

      final bucket = bucketMap[iso];
      if (bucket != null) {
        if (isShop) {
          bucket.shopVal += amt;
          for (final raw in items) {
            if (raw is Map) {
              bucket.shopQty += (raw['qty'] as num?)?.toInt() ?? 0;
            }
          }
        } else {
          bucket.sales += amt;
        }
      }

      if (iso.startsWith(mKey)) {
        if (!isShop) {
          final pName = inv['partyName']?.toString() ?? 'Cash Customer';
          partyTotals[pName] = (partyTotals[pName] ?? 0) + amt;
        }
        for (final raw in items) {
          if (raw is Map) {
            final iName = raw['name']?.toString() ?? 'Item';
            final q = (raw['qty'] as num?)?.toInt() ?? 0;
            itemQtyTotals[iName] = (itemQtyTotals[iName] ?? 0) + q;
          }
        }
      }
    }

    for (final pay in d.payments) {
      final iso = pay['date']?.toString() ?? '';
      final bucket = bucketMap[iso];
      if (bucket != null) {
        bucket.collected += (pay['amount'] as num?)?.toDouble() ?? 0;
      }
    }

    final topParties = partyTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topItems = itemQtyTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    double maxBar = 1;
    for (final b in chartDays) {
      if (_metric == 'All' || _metric == 'Sales') {
        if (b.sales > maxBar) maxBar = b.sales;
      }
      if (_metric == 'All' || _metric == 'Collection') {
        if (b.collected > maxBar) maxBar = b.collected;
      }
      if (_metric == 'All' || _metric == 'Shop') {
        if (b.shopVal > maxBar) maxBar = b.shopVal;
      }
    }

    final activeBucket = _selectedDayIso != null
        ? chartDays.firstWhere(
            (e) => e.iso == _selectedDayIso,
            orElse: () => chartDays.last,
          )
        : chartDays.last;

    final aging = d.agingBuckets();

    return ListView(
      physics: const ClampingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 125),
      children: [
        // Month Switcher + Edit Target Button
        Row(
          children: [
            IconButton.filledTonal(
              style: IconButton.styleFrom(backgroundColor: Colors.white),
              icon: const Icon(Icons.chevron_left_rounded, color: kInkDark),
              onPressed: () => _shiftMonth(-1),
            ),
            Expanded(
              child: Text(
                DateFormat('MMMM yyyy').format(_selectedMonth),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: kInkDark,
                ),
              ),
            ),
            IconButton.filledTonal(
              style: IconButton.styleFrom(backgroundColor: Colors.white),
              icon: const Icon(Icons.chevron_right_rounded, color: kInkDark),
              onPressed: isCurrentMonth ? null : () => _shiftMonth(1),
            ),
            const SizedBox(width: 4),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                backgroundColor: kSkyTint,
                foregroundColor: kSkyDark,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              onPressed: () => _editTargetsDialog(context, d),
              icon: const Icon(Icons.edit_rounded, size: 16),
              label: const Text('Edit', style: TextStyle(fontSize: 12.5)),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Dark Executive Target Hero Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withOpacity(0.18),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Monthly Target Progress',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    isCurrentMonth
                        ? '$remainingDays days left'
                        : 'Closed ($daysInMonth days)',
                    style: const TextStyle(
                      color: Color(0xFF7DD3FC),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _darkProgressRow(
                label: 'Market Sales (SPT)',
                actual: monthSales,
                target: salesTarget,
                pct: salesPct,
                barColor: const Color(0xFF38BDF8),
                runRateText: isCurrentMonth && salesRem > 0
                    ? 'Need ${fmtINR(salesRem / remainingDays)}/day'
                    : (salesRem <= 0 ? 'Target Achieved!' : 'Done'),
              ),
              const SizedBox(height: 10),
              _darkProgressRow(
                label: 'Payment Collection',
                actual: monthCol,
                target: colTarget,
                pct: colPct,
                barColor: const Color(0xFF34D399),
                runRateText: isCurrentMonth && colRem > 0
                    ? 'Need ${fmtINR(colRem / remainingDays)}/day'
                    : (colRem <= 0 ? 'Target Achieved!' : 'Done'),
              ),
              const SizedBox(height: 10),
              _darkProgressRow(
                label: 'Godown → Shop (SHP)',
                actual: monthShopVal,
                target: shopTarget,
                pct: shopPct,
                barColor: const Color(0xFFFBBF24),
                runRateText: '$shopChallansCount challan · $monthShopQty pcs',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Interactive Weekly / Monthly Chart Card
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: kSkyBorder, width: 0.9),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Performance Chart',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: kInkDark,
                      ),
                    ),
                  ),
                  SegmentedButton<bool>(
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      selectedBackgroundColor: kSkyTint,
                      selectedForegroundColor: kSkyDark,
                      textStyle: const TextStyle(
                          fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                    segments: const [
                      ButtonSegment(value: false, label: Text('7 Days')),
                      ButtonSegment(value: true, label: Text('Month')),
                    ],
                    selected: {_showMonthlyChart},
                    onSelectionChanged: (s) => setState(() {
                      _showMonthlyChart = s.first;
                      _selectedDayIso = null;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final m in const [
                      ('All', 'All', kInkDark),
                      ('Sales', 'Market Sales', Color(0xFF0284C7)),
                      ('Collection', 'Collection', Color(0xFF059669)),
                      ('Shop', 'Shop (SHP)', Color(0xFFD97706)),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          selected: _metric == m.$1,
                          selectedColor: m.$3.withOpacity(0.14),
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: m.$3,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(m.$2,
                                  style: const TextStyle(fontSize: 11.5)),
                            ],
                          ),
                          onSelected: (_) => setState(() => _metric = m.$1),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Bar Chart
              SizedBox(
                height: 150,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: _showMonthlyChart,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: chartDays.map((b) {
                      final isSel = b.iso == activeBucket.iso;
                      final colW = _showMonthlyChart ? 26.0 : 42.0;
                      final barW = _metric == 'All'
                          ? (_showMonthlyChart ? 6.0 : 9.0)
                          : (_showMonthlyChart ? 14.0 : 20.0);

                      Widget bar(double val, Color c) {
                        final h = maxBar > 0
                            ? ((val / maxBar) * 112).clamp(2.0, 112.0)
                            : 2.0;
                        return Container(
                          width: barW,
                          height: val <= 0 ? 3 : h,
                          decoration: BoxDecoration(
                            color: val <= 0 ? const Color(0xFFE2E8F0) : c,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        );
                      }

                      final dayLbl = _showMonthlyChart
                          ? '${b.date.day}'
                          : DateFormat('E').format(b.date);

                      return InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => setState(() => _selectedDayIso = b.iso),
                        child: Container(
                          width: colW,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 2, vertical: 4),
                          decoration: BoxDecoration(
                            color: isSel
                                ? kSkyTint.withOpacity(0.55)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  if (_metric == 'All' || _metric == 'Sales')
                                    bar(b.sales, const Color(0xFF0284C7)),
                                  if (_metric == 'All')
                                    const SizedBox(width: 2),
                                  if (_metric == 'All' ||
                                      _metric == 'Collection')
                                    bar(b.collected, const Color(0xFF059669)),
                                  if (_metric == 'All')
                                    const SizedBox(width: 2),
                                  if (_metric == 'All' || _metric == 'Shop')
                                    bar(b.shopVal, const Color(0xFFD97706)),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                dayLbl,
                                style: TextStyle(
                                  fontSize: _showMonthlyChart ? 9.5 : 10.5,
                                  fontWeight: isSel
                                      ? FontWeight.w900
                                      : FontWeight.w600,
                                  color: isSel ? kSkyDark : kInkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const Divider(height: 16),

              // Selected day exact breakdown
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    DateFormat('dd MMM yyyy (EEE)').format(activeBucket.date),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: kInkDark,
                    ),
                  ),
                  const Text(
                    'Tap any bar',
                    style: TextStyle(fontSize: 10.5, color: kInkMuted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _miniStat(
                      'Sales',
                      fmtINR(activeBucket.sales),
                      const Color(0xFF0284C7),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _miniStat(
                      'Collection',
                      fmtINR(activeBucket.collected),
                      const Color(0xFF059669),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _miniStat(
                      'Shop (${activeBucket.shopQty})',
                      fmtINR(activeBucket.shopVal),
                      const Color(0xFFD97706),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Extra Efficiency & Aging Strip
        Row(
          children: [
            Expanded(
              child: _infoCard(
                'Collection Ratio',
                '${effPct.toStringAsFixed(0)}%',
                'Avg Sales: ${fmtINR(elapsedDays > 0 ? monthSales / elapsedDays : 0)}/day',
                const Color(0xFF059669),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _infoCard(
                'Month Purchase',
                fmtINR(monthPurchase),
                'Avg Shop: ${fmtINR(elapsedDays > 0 ? monthShopVal / elapsedDays : 0)}/day',
                kSkyDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kSkyBorder, width: 0.9),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _ageCol('0-21d Due', aging['0-21'] ?? 0, kSkyDark),
              _ageCol('22-45d Due', aging['22-45'] ?? 0,
                  const Color(0xFFB45309)),
              _ageCol('45d+ Due', aging['45+'] ?? 0, Colors.redAccent),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Top 5 Parties
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kSkyBorder, width: 0.9),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Top 5 Parties (This Month)',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: kInkDark,
                ),
              ),
              const SizedBox(height: 6),
              if (topParties.isEmpty)
                const Text('No market bills this month.',
                    style: TextStyle(fontSize: 12, color: kInkMuted))
              else
                ...topParties.take(5).map((e) {
                  final share = monthSales > 0 ? (e.value / monthSales) * 100 : 0;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            e.key,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${share.toStringAsFixed(0)}%',
                          style:
                              const TextStyle(fontSize: 11, color: kInkMuted),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          fmtINR(e.value),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: kSkyDark,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Top 5 Fast-Moving Items
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kSkyBorder, width: 0.9),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Top 5 Moving Items (Market + Shop)',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: kInkDark,
                ),
              ),
              const SizedBox(height: 6),
              if (topItems.isEmpty)
                const Text('No items moved this month.',
                    style: TextStyle(fontSize: 12, color: kInkMuted))
              else
                ...topItems.take(5).map((e) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            e.key,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: kSkyTint,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${e.value} pcs',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: kSkyDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _darkProgressRow({
    required String label,
    required double actual,
    required double target,
    required double pct,
    required Color barColor,
    required String runRateText,
  }) {
    final pctInt = (pct * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFFCBD5E1),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '$pctInt%  ·  ${fmtINR(actual)} / ${fmtINR(target)}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: pct.clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: Colors.white.withOpacity(0.14),
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          runRateText,
          style: TextStyle(
            color: barColor,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _miniStat(String label, String val, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: c.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: c,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              val,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: kInkDark,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );

  Widget _infoCard(String title, String val, String sub, Color c) => Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kSkyBorder, width: 0.9),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(fontSize: 11, color: kInkMuted)),
            const SizedBox(height: 3),
            Text(
              val,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: c,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(sub, style: const TextStyle(fontSize: 10.5, color: kInkMuted)),
          ],
        ),
      );

  Widget _ageCol(String label, double val, Color color) => Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 10.5, color: kInkMuted)),
          const SizedBox(height: 2),
          Text(
            fmtINR(val),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      );
}
