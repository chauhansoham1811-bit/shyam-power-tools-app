import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'core.dart';

class BusinessData {
  final List<JsonMap> stock;
  final List<JsonMap> parties;
  final List<JsonMap> invoices;
  final List<JsonMap> quotations;
  final List<JsonMap> payments;
  final List<JsonMap> creditNotes;
  final List<JsonMap> stockAdjustments;
  final List<JsonMap> purchaseLogs;
  final List<JsonMap> activityLogs;
  final Map<String, JsonMap> partyLastRates;
  final Map<String, JsonMap> monthlyTargets;
  final int nextInvoiceSeq;
  final String ownerUid;
  final String activeDeviceId;
  final bool muteSound;
  final String appPin;
  final String lastBackupDate;
  final String lastSyncTime;
  final int pendingSyncCount;
  final bool subcollectionsMigrated;

  const BusinessData({
    required this.stock,
    required this.parties,
    required this.invoices,
    required this.quotations,
    required this.payments,
    required this.creditNotes,
    required this.stockAdjustments,
    this.purchaseLogs = const [],
    required this.activityLogs,
    required this.partyLastRates,
    required this.monthlyTargets,
    required this.nextInvoiceSeq,
    required this.ownerUid,
    required this.activeDeviceId,
    required this.muteSound,
    required this.appPin,
    required this.lastBackupDate,
    this.lastSyncTime = '',
    this.pendingSyncCount = 0,
    this.subcollectionsMigrated = false,
  });

  static bool isCancelled(JsonMap inv) => inv['status'] == 'cancelled';

  static int sortTimestampMs(JsonMap m) {
    final u = (m['updatedAtMs'] as num?)?.toInt();
    if (u != null && u > 0) return u;
    final c = (m['createdAtMs'] as num?)?.toInt();
    if (c != null && c > 0) return c;
    final d = DateTime.tryParse(m['date']?.toString() ?? '');
    return d?.millisecondsSinceEpoch ?? 0;
  }

  static List<JsonMap> _sortedNewestFirst(Iterable raw) {
    final list = raw.map((e) => JsonMap.from(e as Map)).toList();
    list.sort((a, b) => sortTimestampMs(b).compareTo(sortTimestampMs(a)));
    return list;
  }

  factory BusinessData.fromMap(
    JsonMap? map, {
    List<JsonMap>? stockOverride,
    List<JsonMap>? invoicesOverride,
  }) {
    final m = map ?? const <String, dynamic>{};
    final settings = JsonMap.from((m['settings'] as Map?) ?? const {});
    final parsedStock = stockOverride != null
        ? _sortedNewestFirst(stockOverride)
        : _sortedNewestFirst((m['stock'] as List?) ?? const []);
    final parsedInvoices = invoicesOverride != null
        ? _sortedNewestFirst(invoicesOverride)
        : _sortedNewestFirst((m['invoices'] as List?) ?? const []);

    return BusinessData(
      stock: parsedStock,
      parties: _sortedNewestFirst((m['parties'] as List?) ?? const []),
      invoices: parsedInvoices,
      quotations: _sortedNewestFirst((m['quotations'] as List?) ?? const []),
      payments: _sortedNewestFirst((m['payments'] as List?) ?? const []),
      creditNotes: _sortedNewestFirst((m['creditNotes'] as List?) ?? const []),
      stockAdjustments:
          _sortedNewestFirst((m['stockAdjustments'] as List?) ?? const []),
      purchaseLogs: _sortedNewestFirst((m['purchaseLogs'] as List?) ?? const []),
      activityLogs: ((m['activityLogs'] as List?) ?? const [])
          .map((e) => JsonMap.from(e as Map))
          .toList(),
      partyLastRates: ((m['partyLastRates'] as Map?) ?? const {}).map(
        (k, v) => MapEntry(k.toString(), JsonMap.from(v as Map)),
      ),
      monthlyTargets: ((m['monthlyTargets'] as Map?) ?? const {}).map(
        (k, v) => MapEntry(k.toString(), JsonMap.from(v as Map)),
      ),
      nextInvoiceSeq: (settings['nextInvoiceSeq'] as num?)?.toInt() ??
          (m['nextInvoiceSeq'] as num?)?.toInt() ??
          1,
      ownerUid: m['ownerUid']?.toString() ?? '',
      activeDeviceId: settings['activeDeviceId']?.toString() ??
          m['activeDeviceId']?.toString() ??
          '',
      muteSound: (settings['muteSound'] as bool?) ??
          (m['muteSound'] as bool?) ??
          false,
      appPin: (settings['appPin'] ?? m['appPin'] ?? '').toString(),
      lastBackupDate:
          (settings['lastBackupDate'] ?? m['lastBackupDate'] ?? '').toString(),
      lastSyncTime:
          (settings['lastSyncTime'] ?? m['lastSyncTime'] ?? '').toString(),
      pendingSyncCount: (settings['pendingSyncCount'] as num?)?.toInt() ??
          (m['pendingSyncCount'] as num?)?.toInt() ??
          0,
      subcollectionsMigrated:
          (settings['subcollectionsMigrated'] as bool?) ??
              (m['subcollectionsMigrated'] as bool?) ??
              false,
    );
  }

  JsonMap toDocMetaMap({bool keepLegacyArrays = false}) => {
        'ownerUid': ownerUid,
        'parties': parties,
        'quotations': quotations,
        'payments': payments,
        'creditNotes': creditNotes,
        'stockAdjustments': stockAdjustments,
        'purchaseLogs': purchaseLogs,
        'activityLogs': activityLogs,
        'partyLastRates': partyLastRates,
        'monthlyTargets': monthlyTargets,
        'settings': {
          'nextInvoiceSeq': nextInvoiceSeq,
          'activeDeviceId': activeDeviceId,
          'muteSound': muteSound,
          'appPin': appPin,
          'lastBackupDate': lastBackupDate,
          'lastSyncTime': lastSyncTime,
          'pendingSyncCount': pendingSyncCount,
          'subcollectionsMigrated': true,
        },
        if (keepLegacyArrays) 'stock': stock,
        if (keepLegacyArrays) 'invoices': invoices,
      };

  JsonMap toJsonMap() => {
        ...toDocMetaMap(keepLegacyArrays: true),
        'exportedAt': DateTime.now().toIso8601String(),
      };

  BusinessData copyWith({
    List<JsonMap>? stock,
    List<JsonMap>? parties,
    List<JsonMap>? invoices,
    List<JsonMap>? quotations,
    List<JsonMap>? payments,
    List<JsonMap>? creditNotes,
    List<JsonMap>? stockAdjustments,
    List<JsonMap>? purchaseLogs,
    List<JsonMap>? activityLogs,
    Map<String, JsonMap>? partyLastRates,
    Map<String, JsonMap>? monthlyTargets,
    int? nextInvoiceSeq,
    String? ownerUid,
    String? activeDeviceId,
    bool? muteSound,
    String? appPin,
    String? lastBackupDate,
    String? lastSyncTime,
    int? pendingSyncCount,
    bool? subcollectionsMigrated,
  }) {
    return BusinessData(
      stock: stock ?? this.stock,
      parties: parties ?? this.parties,
      invoices: invoices ?? this.invoices,
      quotations: quotations ?? this.quotations,
      payments: payments ?? this.payments,
      creditNotes: creditNotes ?? this.creditNotes,
      stockAdjustments: stockAdjustments ?? this.stockAdjustments,
      purchaseLogs: purchaseLogs ?? this.purchaseLogs,
      activityLogs: activityLogs ?? this.activityLogs,
      partyLastRates: partyLastRates ?? this.partyLastRates,
      monthlyTargets: monthlyTargets ?? this.monthlyTargets,
      nextInvoiceSeq: nextInvoiceSeq ?? this.nextInvoiceSeq,
      ownerUid: ownerUid ?? this.ownerUid,
      activeDeviceId: activeDeviceId ?? this.activeDeviceId,
      muteSound: muteSound ?? this.muteSound,
      appPin: appPin ?? this.appPin,
      lastBackupDate: lastBackupDate ?? this.lastBackupDate,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
      pendingSyncCount: pendingSyncCount ?? this.pendingSyncCount,
      subcollectionsMigrated:
          subcollectionsMigrated ?? this.subcollectionsMigrated,
    );
  }

  String get currentMonthKey => DateFormat('yyyy-MM').format(DateTime.now());

  String get prevMonthKey {
    final now = DateTime.now();
    final prev = DateTime(now.year, now.month - 1, 1);
    return DateFormat('yyyy-MM').format(prev);
  }

  double salesTargetForMonth(String monthKey) =>
      (monthlyTargets[monthKey]?['salesTarget'] as num?)?.toDouble() ?? 500000;

  double collectionTargetForMonth(String monthKey) =>
      (monthlyTargets[monthKey]?['collectionTarget'] as num?)?.toDouble() ??
      450000;

  double partyBalance(String partyId) {
    final party = parties.firstWhere(
      (p) => p['id'].toString() == partyId,
      orElse: () => const <String, dynamic>{},
    );
    final opening = (party['openingBalance'] as num?)?.toDouble() ?? 0;
    final billed = invoices
        .where((i) => !isCancelled(i) && i['partyId'] == partyId)
        .fold<double>(
            0, (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));
    final paid = payments
        .where((p) => p['partyId'] == partyId)
        .fold<double>(0, (s, p) => s + ((p['amount'] as num?)?.toDouble() ?? 0));
    final returned = creditNotes
        .where((c) => c['partyId'] == partyId)
        .fold<double>(0, (s, c) => s + ((c['amount'] as num?)?.toDouble() ?? 0));
    return double.parse((opening + billed - paid - returned).toStringAsFixed(2));
  }

  int partyLastActivityMs(String partyId) {
    int best = 0;
    final party = parties.firstWhere(
      (p) => p['id'].toString() == partyId,
      orElse: () => const <String, dynamic>{},
    );
    if (party.isNotEmpty) {
      best = math.max(best, sortTimestampMs(party));
    }
    for (final inv in invoices) {
      if (inv['partyId'] == partyId) {
        best = math.max(best, sortTimestampMs(inv));
      }
    }
    for (final pay in payments) {
      if (pay['partyId'] == partyId) {
        best = math.max(best, sortTimestampMs(pay));
      }
    }
    for (final cn in creditNotes) {
      if (cn['partyId'] == partyId) {
        best = math.max(best, sortTimestampMs(cn));
      }
    }
    return best;
  }

  double monthSales(String monthKey) => invoices
      .where((i) =>
          !isCancelled(i) && (i['date']?.toString() ?? '').startsWith(monthKey))
      .fold<double>(
          0, (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));

  double monthCollected(String monthKey) => payments
      .where((p) => (p['date']?.toString() ?? '').startsWith(monthKey))
      .fold<double>(0, (s, p) => s + ((p['amount'] as num?)?.toDouble() ?? 0));

  double monthPurchaseTotal(String monthKey) => purchaseLogs
      .where((p) => (p['date']?.toString() ?? '').startsWith(monthKey))
      .fold<double>(0, (s, p) => s + ((p['total'] as num?)?.toDouble() ?? 0));

  bool get needsWeeklyBackup {
    if (lastBackupDate.isEmpty) return invoices.isNotEmpty;
    final d = DateTime.tryParse(lastBackupDate);
    if (d == null) return true;
    return DateTime.now().difference(d).inDays >= 7;
  }

  List<JsonMap> overdueInvoices21Days() {
    final now = DateTime.now();
    return invoices.where((inv) {
      if (isCancelled(inv)) return false;
      final pId = inv['partyId']?.toString() ?? '';
      if (pId.isEmpty || pId == 'walk_in') return false;
      if (partyBalance(pId) <= 0) return false;
      final d = DateTime.tryParse(inv['date']?.toString() ?? '');
      if (d == null) return false;
      return now.difference(d).inDays >= 21;
    }).toList();
  }

  Map<String, double> agingBuckets() {
    final now = DateTime.now();
    final buckets = {'0-21': 0.0, '22-45': 0.0, '45+': 0.0};
    for (final p in parties) {
      final id = p['id'].toString();
      final bal = partyBalance(id);
      if (bal <= 0) continue;
      final partyBills = invoices
          .where((i) => !isCancelled(i) && i['partyId'] == id)
          .toList();
      if (partyBills.isEmpty) {
        buckets['0-21'] = (buckets['0-21'] ?? 0) + bal;
        continue;
      }
      final oldest = partyBills
          .map((i) => DateTime.tryParse(i['date']?.toString() ?? '') ?? now)
          .reduce((a, b) => a.isBefore(b) ? a : b);
      final age = now.difference(oldest).inDays;
      if (age <= 21) {
        buckets['0-21'] = (buckets['0-21'] ?? 0) + bal;
      } else if (age <= 45) {
        buckets['22-45'] = (buckets['22-45'] ?? 0) + bal;
      } else {
        buckets['45+'] = (buckets['45+'] ?? 0) + bal;
      }
    }
    return buckets;
  }

  List<JsonMap> rateHistoryForPartyItem(String partyId, String itemId) {
    final out = <JsonMap>[];
    for (final inv in invoices) {
      if (isCancelled(inv) || inv['partyId'] != partyId) continue;
      for (final it in ((inv['items'] as List?) ?? const [])) {
        final m = JsonMap.from(it as Map);
        if (m['itemId'] == itemId) {
          out.add({
            'date': inv['date'],
            'billNo': inv['billNo'],
            'rate': m['rate'],
            'qty': m['qty'],
          });
        }
      }
    }
    return out.take(5).toList();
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
    final qtyText = '${widget.item['qty'] ?? 1}';
    if (_qtyCtrl.text != qtyText && !_qtyCtrl.selection.isValid) {
      _qtyCtrl.text = qtyText;
    }
    final rateText = '${widget.item['rate'] ?? 0}';
    if (_rateCtrl.text != rateText && !_rateCtrl.selection.isValid) {
      _rateCtrl.text = rateText;
    }
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _rateCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _recalc() {
    final q = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    final r = double.tryParse(_rateCtrl.text.trim()) ?? 0;
    widget.item['qty'] = q;
    widget.item['rate'] = r;
    widget.item['amount'] = double.parse((q * r).toStringAsFixed(2));
    widget.item['note'] = _noteCtrl.text.trim();
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final isManual = widget.item['manual'] == true;
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    final overStock = !isManual && qty > widget.availableStock;
    final amt = (widget.item['amount'] as num?)?.toDouble() ?? 0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: widget.flash
            ? kSkyTint
            : (overStock ? const Color(0xFFFEF2F2) : Colors.white),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: widget.flash
              ? kSkyPrimary
              : (overStock ? Colors.redAccent : kSkyBorder),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${widget.item['name']}${isManual ? ' [Manual]' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                fmtINR(amt),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: kSkyDark,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, size: 18, color: Colors.redAccent),
                onPressed: widget.onRemove,
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: isManual ? 'Qty' : 'Qty (Stk:${widget.availableStock})',
                    isDense: true,
                  ),
                  onChanged: (_) => _recalc(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _rateCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Rate',
                    isDense: true,
                  ),
                  onChanged: (_) => _recalc(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _noteCtrl,
            decoration: const InputDecoration(
              labelText: 'Item Note (Optional)',
              isDense: true,
            ),
            onChanged: (_) => _recalc(),
          ),
          if (overStock)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Warning: Qty exceeds available stock!',
                  style: TextStyle(fontSize: 11, color: Colors.redAccent),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
