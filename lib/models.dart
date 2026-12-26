import 'dart:math' as math;
import 'dart:ui' show FontFeature;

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
  final List<JsonMap> activityLogs;
  final Map<String, JsonMap> partyLastRates;
  final Map<String, JsonMap> monthlyTargets;
  final int nextInvoiceSeq;
  final String ownerUid;
  final String activeDeviceId;
  final bool muteSound;
  final String appPin;
  final String lastBackupDate;
  final bool subcollectionsMigrated;

  BusinessData({
    required this.stock,
    required this.parties,
    required this.invoices,
    required this.quotations,
    required this.payments,
    required this.creditNotes,
    required this.stockAdjustments,
    required this.activityLogs,
    required this.partyLastRates,
    required this.monthlyTargets,
    required this.nextInvoiceSeq,
    required this.ownerUid,
    required this.activeDeviceId,
    required this.muteSound,
    required this.appPin,
    required this.lastBackupDate,
    this.subcollectionsMigrated = false,
  });

  static int sortTimestampMs(JsonMap m) {
    final u = m['updatedAtMs'];
    if (u is num) return u.toInt();
    final c = m['createdAtMs'];
    if (c is num) return c.toInt();
    final idStr = m['id']?.toString() ?? '';
    final match = RegExp(r'_(\d{10,})$').firstMatch(idStr);
    if (match != null) {
      final parsed = int.tryParse(match.group(1)!);
      if (parsed != null) return parsed;
    }
    final d = DateTime.tryParse(m['date']?.toString() ?? '');
    return d?.millisecondsSinceEpoch ?? 0;
  }

  factory BusinessData.fromMap(
    JsonMap? raw, {
    List<JsonMap>? stockOverride,
    List<JsonMap>? invoicesOverride,
  }) {
    final map = raw ?? <String, dynamic>{};

    List<JsonMap> castList(dynamic v) => v is! List
        ? <JsonMap>[]
        : v.map((e) => JsonMap.from(e as Map)).toList();

    Map<String, JsonMap> castMap(dynamic v) {
      if (v is! Map) return <String, JsonMap>{};
      final out = <String, JsonMap>{};
      v.forEach((k, val) {
        if (val is Map) out[k.toString()] = JsonMap.from(val);
      });
      return out;
    }

    final settings = map['settings'] is Map
        ? JsonMap.from(map['settings'] as Map)
        : <String, dynamic>{};

    final rawStock = (stockOverride ?? castList(map['stock'])).map((s) {
      final cat = s['category']?.toString() ?? '';
      return {
        ...s,
        'category': kFixedCategories.contains(cat) ? cat : 'Tools',
      };
    }).toList()
      ..sort((a, b) => sortTimestampMs(b).compareTo(sortTimestampMs(a)));

    final rawParties = castList(map['parties'])
      ..sort((a, b) => sortTimestampMs(b).compareTo(sortTimestampMs(a)));

    final rawInvoices = (invoicesOverride ?? castList(map['invoices']))
      ..sort((a, b) => sortTimestampMs(b).compareTo(sortTimestampMs(a)));

    final rawPayments = castList(map['payments'])
      ..sort((a, b) => sortTimestampMs(b).compareTo(sortTimestampMs(a)));

    return BusinessData(
      stock: rawStock,
      parties: rawParties,
      invoices: rawInvoices,
      quotations: castList(map['quotations']),
      payments: rawPayments,
      creditNotes: castList(map['creditNotes']),
      stockAdjustments: castList(map['stockAdjustments']),
      activityLogs: castList(map['activityLogs']),
      partyLastRates: castMap(map['partyLastRates']),
      monthlyTargets: castMap(map['monthlyTargets']),
      nextInvoiceSeq: (settings['nextInvoiceSeq'] as num?)?.toInt() ?? 1,
      ownerUid: map['ownerUid']?.toString() ?? '',
      activeDeviceId: settings['activeDeviceId']?.toString() ?? '',
      muteSound: settings['muteSound'] == true,
      appPin: settings['appPin']?.toString() ?? '',
      lastBackupDate: settings['lastBackupDate']?.toString() ?? '',
      subcollectionsMigrated: settings['subcollectionsMigrated'] == true,
    );
  }

  JsonMap toDocMetaMap({bool keepLegacyArrays = false}) => {
        if (keepLegacyArrays) 'stock': stock,
        if (keepLegacyArrays) 'invoices': invoices,
        'parties': parties,
        'quotations': quotations,
        'payments': payments,
        'creditNotes': creditNotes,
        'stockAdjustments': stockAdjustments,
        'activityLogs': activityLogs,
        'partyLastRates': partyLastRates,
        'monthlyTargets': monthlyTargets,
        'settings': {
          'nextInvoiceSeq': nextInvoiceSeq,
          'activeDeviceId': activeDeviceId,
          'muteSound': muteSound,
          'appPin': appPin,
          'lastBackupDate': lastBackupDate,
          'subcollectionsMigrated': true,
        },
        'ownerUid': ownerUid,
      };

  JsonMap toJsonMap() => {
        'stock': stock,
        'parties': parties,
        'invoices': invoices,
        'quotations': quotations,
        'payments': payments,
        'creditNotes': creditNotes,
        'stockAdjustments': stockAdjustments,
        'activityLogs': activityLogs,
        'partyLastRates': partyLastRates,
        'monthlyTargets': monthlyTargets,
        'settings': {
          'nextInvoiceSeq': nextInvoiceSeq,
          'activeDeviceId': activeDeviceId,
          'muteSound': muteSound,
          'appPin': appPin,
          'lastBackupDate': lastBackupDate,
        },
        'ownerUid': ownerUid,
      };

  BusinessData copyWith({
    List<JsonMap>? stock,
    List<JsonMap>? parties,
    List<JsonMap>? invoices,
    List<JsonMap>? quotations,
    List<JsonMap>? payments,
    List<JsonMap>? creditNotes,
    List<JsonMap>? stockAdjustments,
    List<JsonMap>? activityLogs,
    Map<String, JsonMap>? partyLastRates,
    Map<String, JsonMap>? monthlyTargets,
    int? nextInvoiceSeq,
    String? ownerUid,
    String? activeDeviceId,
    bool? muteSound,
    String? appPin,
    String? lastBackupDate,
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
      activityLogs: activityLogs ?? this.activityLogs,
      partyLastRates: partyLastRates ?? this.partyLastRates,
      monthlyTargets: monthlyTargets ?? this.monthlyTargets,
      nextInvoiceSeq: nextInvoiceSeq ?? this.nextInvoiceSeq,
      ownerUid: ownerUid ?? this.ownerUid,
      activeDeviceId: activeDeviceId ?? this.activeDeviceId,
      muteSound: muteSound ?? this.muteSound,
      appPin: appPin ?? this.appPin,
      lastBackupDate: lastBackupDate ?? this.lastBackupDate,
      subcollectionsMigrated:
          subcollectionsMigrated ?? this.subcollectionsMigrated,
    );
  }

  static bool isCancelled(JsonMap inv) => inv['status'] == 'cancelled';

  String get currentMonthKey => DateFormat('yyyy-MM').format(DateTime.now());

  String get prevMonthKey {
    final now = DateTime.now();
    return DateFormat('yyyy-MM').format(DateTime(now.year, now.month - 1, 1));
  }

  bool get needsWeeklyBackup {
    if (lastBackupDate.isEmpty) return true;
    final d = DateTime.tryParse(lastBackupDate);
    if (d == null) return true;
    return DateTime.now().difference(d).inDays >= 7;
  }

  double salesTargetForMonth(String key) =>
      (monthlyTargets[key]?['salesTarget'] as num?)?.toDouble() ?? 500000;

  double collectionTargetForMonth(String key) =>
      (monthlyTargets[key]?['collectionTarget'] as num?)?.toDouble() ?? 400000;

  double monthSales(String key) {
    double sum = 0;
    for (final inv in invoices) {
      if (isCancelled(inv)) continue;
      if ((inv['date']?.toString() ?? '').startsWith(key)) {
        sum += (inv['grandTotal'] as num?)?.toDouble() ?? 0;
      }
    }
    for (final cn in creditNotes) {
      if ((cn['date']?.toString() ?? '').startsWith(key)) {
        sum -= (cn['amount'] as num?)?.toDouble() ?? 0;
      }
    }
    return sum;
  }

  double monthCollected(String key) {
    double sum = 0;
    for (final p in payments) {
      if ((p['date']?.toString() ?? '').startsWith(key)) {
        sum += (p['amount'] as num?)?.toDouble() ?? 0;
      }
    }
    return sum;
  }

  double partyBalance(String partyId) {
    if (partyId.isEmpty || partyId == 'walk_in') return 0;
    final p =
        parties.firstWhere((e) => e['id'] == partyId, orElse: () => const {});
    double sum = (p['openingBalance'] as num?)?.toDouble() ?? 0;
    for (final inv in invoices) {
      if (isCancelled(inv)) continue;
      if (inv['partyId'] == partyId) {
        sum += (inv['grandTotal'] as num?)?.toDouble() ?? 0;
      }
    }
    for (final pay in payments) {
      if (pay['partyId'] == partyId) {
        sum -= (pay['amount'] as num?)?.toDouble() ?? 0;
      }
    }
    for (final cn in creditNotes) {
      if (cn['partyId'] == partyId) {
        sum -= (cn['amount'] as num?)?.toDouble() ?? 0;
      }
    }
    return sum;
  }

  int partyLastActivityMs(String partyId) {
    int latest = 0;
    final p =
        parties.firstWhere((e) => e['id'] == partyId, orElse: () => const {});
    if (p.isNotEmpty) {
      latest = math.max(latest, sortTimestampMs(p));
    }
    for (final pay in payments) {
      if (pay['partyId'] == partyId) {
        latest = math.max(latest, sortTimestampMs(pay));
      }
    }
    for (final inv in invoices) {
      if (inv['partyId'] == partyId) {
        latest = math.max(latest, sortTimestampMs(inv));
      }
    }
    for (final cn in creditNotes) {
      if (cn['partyId'] == partyId) {
        latest = math.max(latest, sortTimestampMs(cn));
      }
    }
    return latest;
  }

  Map<String, double> agingBuckets() {
    final out = {'0-21': 0.0, '22-45': 0.0, '45+': 0.0};
    final now = DateTime.now();
    for (final p in parties) {
      final pid = p['id'].toString();
      final bal = partyBalance(pid);
      if (bal <= 0) continue;
      final partyBills = invoices
          .where((i) => !isCancelled(i) && i['partyId'] == pid)
          .toList()
        ..sort((a, b) => (a['date']?.toString() ?? '')
            .compareTo(b['date']?.toString() ?? ''));
      if (partyBills.isEmpty) {
        out['0-21'] = (out['0-21'] ?? 0) + bal;
        continue;
      }
      final oldest =
          DateTime.tryParse(partyBills.first['date']?.toString() ?? '');
      final days = oldest == null ? 0 : now.difference(oldest).inDays;
      if (days <= 21) {
        out['0-21'] = (out['0-21'] ?? 0) + bal;
      } else if (days <= 45) {
        out['22-45'] = (out['22-45'] ?? 0) + bal;
      } else {
        out['45+'] = (out['45+'] ?? 0) + bal;
      }
    }
    return out;
  }

  double avgCollectionDays(String partyId) {
    final partyBills = invoices
        .where((i) => !isCancelled(i) && i['partyId'] == partyId)
        .toList();
    if (partyBills.isEmpty) return 0;
    final now = DateTime.now();
    int totalDays = 0;
    int counted = 0;
    for (final b in partyBills) {
      final d = DateTime.tryParse(b['date']?.toString() ?? '');
      if (d == null) continue;
      totalDays += now.difference(d).inDays.clamp(0, 365);
      counted++;
    }
    return counted == 0 ? 0 : totalDays / counted;
  }

  List<JsonMap> overdueInvoices21Days() {
    final now = DateTime.now();
    return invoices.where((inv) {
      if (isCancelled(inv)) return false;
      final d = DateTime.tryParse(inv['date']?.toString() ?? '');
      if (d == null) return false;
      final days = now.difference(d).inDays;
      final bal = partyBalance(inv['partyId']?.toString() ?? '');
      return days >= 21 && bal > 0;
    }).toList();
  }

  List<JsonMap> rateHistoryForPartyItem(String partyId, String itemId) {
    final out = <JsonMap>[];
    for (final inv in invoices) {
      if (isCancelled(inv) || inv['partyId'] != partyId) continue;
      final items = ((inv['items'] as List?) ?? const [])
          .map((e) => JsonMap.from(e as Map));
      for (final it in items) {
        if (it['itemId'] == itemId) {
          out.add({
            'date': inv['date'],
            'billNo': inv['billNo'],
            'rate': it['rate'],
          });
        }
      }
    }
    return out.take(4).toList();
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
    final qtyStr = '${widget.item['qty'] ?? 1}';
    if (_qtyCtrl.text != qtyStr && !FocusScope.of(context).hasFocus) {
      _qtyCtrl.text = qtyStr;
    }
    final rateStr = '${widget.item['rate'] ?? 0}';
    if (_rateCtrl.text != rateStr && !FocusScope.of(context).hasFocus) {
      _rateCtrl.text = rateStr;
    }
    final noteStr = '${widget.item['note'] ?? ''}';
    if (_noteCtrl.text != noteStr && !FocusScope.of(context).hasFocus) {
      _noteCtrl.text = noteStr;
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
    final q = (int.tryParse(_qtyCtrl.text.trim()) ?? 0).clamp(0, 999999);
    final r =
        (double.tryParse(_rateCtrl.text.trim()) ?? 0).clamp(0.0, 99999999.0);
    widget.item['qty'] = q;
    widget.item['rate'] = r;
    widget.item['amount'] = q * r;
    widget.item['note'] = _noteCtrl.text.trim();
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final isManual = widget.item['manual'] == true;
    final qty = (widget.item['qty'] as num?)?.toInt() ?? 0;
    final rate = (widget.item['rate'] as num?)?.toDouble() ?? 0;
    final overStock = !isManual && qty > widget.availableStock;
    final zeroRate = rate <= 0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.symmetric(vertical: 2.5),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: widget.flash
            ? const Color(0xFFBAE6FD)
            : (overStock
                ? const Color(0xFFFEF2F2)
                : (zeroRate
                    ? const Color(0xFFFFFBEB)
                    : Colors.white.withOpacity(0.90))),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: overStock
              ? const Color(0xFFFECACA)
              : (zeroRate ? const Color(0xFFFDE68A) : kSkyBorder),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isManual
                      ? '${widget.item['name']} · Manual'
                      : '${widget.item['name']} · Stk:${widget.availableStock}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: kInkDark,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 54,
                child: TextField(
                  controller: _qtyCtrl,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 12),
                  decoration: const InputDecoration(
                    labelText: 'Qty',
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  ),
                  onChanged: (_) => _recalc(),
                ),
              ),
              const SizedBox(width: 5),
              SizedBox(
                width: 70,
                child: TextField(
                  controller: _rateCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(fontSize: 12),
                  decoration: const InputDecoration(
                    labelText: 'Rate',
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  ),
                  onChanged: (_) => _recalc(),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                fmtINR(qty * rate),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 11.5,
                  color: kSkyDark,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              InkWell(
                onTap: widget.onRemove,
                child: const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Icon(Icons.close, size: 17, color: Colors.redAccent),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _noteCtrl,
                  style: const TextStyle(fontSize: 11),
                  decoration: const InputDecoration(
                    hintText: 'Item note (e.g. Warranty 6M, Open Box)',
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  ),
                  onChanged: (_) => _recalc(),
                ),
              ),
              if (overStock)
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Text(
                    'Over Stock!',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              if (zeroRate && !overStock)
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Text(
                    '₹0 Rate!',
                    style: TextStyle(
                      color: Color(0xFFB45309),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
