import 'package:intl/intl.dart';

import 'core.dart';

double _mRound2(double v) => double.parse(v.toStringAsFixed(2));

int _mToInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _mToDouble(dynamic v, [double fallback = 0]) {
  if (v is double) return v;
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

List<JsonMap> _mMapList(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .whereType()
      .map((e) => JsonMap.from(e))
      .toList(growable: false);
}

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
  final int nextShopSeq;
  final String ownerUid;
  final String activeDeviceId;
  final bool muteSound;
  final String appPin;
  final String lastBackupDate;
  final String lastSyncTime;
  final int pendingSyncCount;
  final bool subcollectionsMigrated;

  Map<String, double>? _balanceCache;
  Map<String, int>? _lastActivityCache;
  Map<String, double>? _agingCache;
  List<JsonMap>? _overdue21Cache;

  BusinessData({
    required this.stock,
    required this.parties,
    required this.invoices,
    required this.quotations,
    required this.payments,
    required this.creditNotes,
    required this.stockAdjustments,
    required this.purchaseLogs,
    required this.activityLogs,
    required this.partyLastRates,
    required this.monthlyTargets,
    this.nextInvoiceSeq = 1,
    this.nextShopSeq = 1,
    this.ownerUid = '',
    this.activeDeviceId = '',
    this.muteSound = false,
    this.appPin = '',
    this.lastBackupDate = '',
    this.lastSyncTime = '',
    this.pendingSyncCount = 0,
    this.subcollectionsMigrated = false,
  });

  static bool isCancelled(JsonMap inv) =>
      (inv['status']?.toString().toLowerCase() ?? '') == 'cancelled';

  static bool isShopTransfer(JsonMap inv) =>
      (inv['docType']?.toString() ?? '') == kDocTypeShopTransfer ||
      (inv['partyId']?.toString() ?? '') == kShopPartyId;

  String get currentMonthKey => DateFormat('yyyy-MM').format(DateTime.now());

  bool get needsWeeklyBackup {
    final dt = parseStrictIsoDate(lastBackupDate);
    if (dt == null) return true;
    return todayDateOnly().difference(dt).inDays >= 7;
  }

  void _ensurePartyCaches() {
    if (_balanceCache != null && _lastActivityCache != null) return;

    final bal = <String, double>{};
    final act = <String, int>{};

    void bumpAct(String pid, int ms) {
      if (pid.isEmpty || ms <= 0) return;
      final prev = act[pid] ?? 0;
      if (ms > prev) act[pid] = ms;
    }

    for (final p in parties) {
      final pid = p['id']?.toString() ?? '';
      if (pid.isEmpty) continue;
      bal[pid] = _mRound2(_mToDouble(p['openingBalance']));
      bumpAct(pid, _mToInt(p['updatedAtMs'], _mToInt(p['createdAtMs'])));
    }

    for (final inv in invoices) {
      if (isCancelled(inv) || isShopTransfer(inv)) continue;
      final pid = inv['partyId']?.toString() ?? '';
      if (pid.isEmpty || pid == 'walk_in') continue;
      bal[pid] = _mRound2((bal[pid] ?? 0) + _mToDouble(inv['grandTotal']));
      bumpAct(pid, _mToInt(inv['updatedAtMs'], _mToInt(inv['createdAtMs'])));
    }

    for (final pay in payments) {
      final pid = pay['partyId']?.toString() ?? '';
      if (pid.isEmpty) continue;
      bal[pid] = _mRound2((bal[pid] ?? 0) - _mToDouble(pay['amount']));
      bumpAct(pid, _mToInt(pay['updatedAtMs'], _mToInt(pay['createdAtMs'])));
    }

    for (final cn in creditNotes) {
      final pid = cn['partyId']?.toString() ?? '';
      if (pid.isEmpty) continue;
      bal[pid] = _mRound2((bal[pid] ?? 0) - _mToDouble(cn['amount']));
      bumpAct(pid, _mToInt(cn['updatedAtMs'], _mToInt(cn['createdAtMs'])));
    }

    _balanceCache = bal;
    _lastActivityCache = act;
  }

  double partyBalance(String partyId) {
    _ensurePartyCaches();
    return _balanceCache![partyId] ?? 0.0;
  }

  int partyLastActivityMs(String partyId) {
    _ensurePartyCaches();
    return _lastActivityCache![partyId] ?? 0;
  }

  double monthSales(String monthKey) {
    double sum = 0;
    for (final inv in invoices) {
      if (isCancelled(inv) || isShopTransfer(inv)) continue;
      if ((inv['date']?.toString() ?? '').startsWith(monthKey)) {
        sum += _mToDouble(inv['grandTotal']);
      }
    }
    return _mRound2(sum);
  }

  double monthCollected(String monthKey) {
    double sum = 0;
    for (final p in payments) {
      if ((p['date']?.toString() ?? '').startsWith(monthKey)) {
        sum += _mToDouble(p['amount']);
      }
    }
    return _mRound2(sum);
  }

  double monthPurchaseTotal(String monthKey) {
    double sum = 0;
    for (final p in purchaseLogs) {
      if ((p['date']?.toString() ?? '').startsWith(monthKey)) {
        sum += _mToDouble(p['total']);
      }
    }
    return _mRound2(sum);
  }

  double monthShopTransferValue(String monthKey) {
    double sum = 0;
    for (final inv in invoices) {
      if (isCancelled(inv) || !isShopTransfer(inv)) continue;
      if ((inv['date']?.toString() ?? '').startsWith(monthKey)) {
        sum += _mToDouble(inv['grandTotal']);
      }
    }
    return _mRound2(sum);
  }

  int monthShopTransferQty(String monthKey) {
    int qty = 0;
    for (final inv in invoices) {
      if (isCancelled(inv) || !isShopTransfer(inv)) continue;
      if ((inv['date']?.toString() ?? '').startsWith(monthKey)) {
        final items = (inv['items'] as List?) ?? const [];
        for (final raw in items) {
          if (raw is Map) qty += _mToInt(raw['qty']);
        }
      }
    }
    return qty;
  }

  double salesTargetForMonth(String monthKey) =>
      _mToDouble(monthlyTargets[monthKey]?['salesTarget'], 500000);

  double collectionTargetForMonth(String monthKey) =>
      _mToDouble(monthlyTargets[monthKey]?['collectionTarget'], 450000);

  List<JsonMap> overdueInvoices21Days() {
    if (_overdue21Cache != null) return _overdue21Cache!;
    final today = todayDateOnly();
    final res = <JsonMap>[];
    for (final inv in invoices) {
      if (isCancelled(inv) || isShopTransfer(inv)) continue;
      final pid = inv['partyId']?.toString() ?? '';
      if (pid.isEmpty || pid == 'walk_in') continue;
      if (partyBalance(pid) <= 0) continue;
      final dt = parseStrictIsoDate(inv['date']?.toString() ?? '');
      if (dt == null) continue;
      if (today.difference(dt).inDays > 21) {
        res.add(inv);
      }
    }
    _overdue21Cache = res;
    return res;
  }

  Map<String, double> agingBuckets() {
    if (_agingCache != null) return _agingCache!;
    final today = todayDateOnly();
    double b0 = 0;
    double b22 = 0;
    double b45 = 0;

    for (final p in parties) {
      final pid = p['id']?.toString() ?? '';
      var remainingDue = partyBalance(pid);
      if (remainingDue <= 0) continue;

      final pBills = invoices
          .where((i) =>
              !isCancelled(i) &&
              !isShopTransfer(i) &&
              i['partyId']?.toString() == pid)
          .toList()
        ..sort((a, b) =>
            (b['date']?.toString() ?? '').compareTo(a['date']?.toString() ?? ''));

      for (final inv in pBills) {
        if (remainingDue <= 0) break;
        final amt = _mToDouble(inv['grandTotal']);
        if (amt <= 0) continue;
        final alloc = remainingDue < amt ? remainingDue : amt;
        final dt = parseStrictIsoDate(inv['date']?.toString() ?? '') ?? today;
        final days = today.difference(dt).inDays;
        if (days <= 21) {
          b0 += alloc;
        } else if (days <= 45) {
          b22 += alloc;
        } else {
          b45 += alloc;
        }
        remainingDue = _mRound2(remainingDue - alloc);
      }

      if (remainingDue > 0) {
        b45 += remainingDue;
      }
    }

    _agingCache = {
      '0-21': _mRound2(b0),
      '22-45': _mRound2(b22),
      '45+': _mRound2(b45),
    };
    return _agingCache!;
  }

  List<JsonMap> rateHistoryForPartyItem(String partyId, String itemId) {
    final hist = <JsonMap>[];
    for (final inv in invoices) {
      if (isCancelled(inv) || isShopTransfer(inv)) continue;
      if (inv['partyId']?.toString() != partyId) continue;
      final items = (inv['items'] as List?) ?? const [];
      for (final raw in items) {
        if (raw is Map && raw['itemId']?.toString() == itemId) {
          hist.add({
            'date': inv['date']?.toString() ?? '-',
            'billNo': inv['billNo']?.toString() ?? '-',
            'rate': _mToDouble(raw['rate']),
          });
          if (hist.length >= 6) return hist;
        }
      }
    }
    return hist;
  }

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
    int? nextShopSeq,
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
      nextShopSeq: nextShopSeq ?? this.nextShopSeq,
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

  JsonMap toDocMetaMap({bool keepLegacyArrays = false}) {
    return {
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
        'nextShopSeq': nextShopSeq,
        'activeDeviceId': activeDeviceId,
        'muteSound': muteSound,
        'appPin': appPin,
        'lastBackupDate': lastBackupDate,
        'lastSyncTime': lastSyncTime,
        'pendingSyncCount': pendingSyncCount,
        'subcollectionsMigrated': subcollectionsMigrated,
      },
      if (keepLegacyArrays) 'stock': stock,
      if (keepLegacyArrays) 'invoices': invoices,
    };
  }

  JsonMap toJsonMap() {
    return {
      ...toDocMetaMap(keepLegacyArrays: false),
      'stock': stock,
      'invoices': invoices,
    };
  }

  factory BusinessData.fromMap(
    JsonMap? raw, {
    List<JsonMap>? stockOverride,
    List<JsonMap>? invoicesOverride,
  }) {
    final map = raw ?? const <String, dynamic>{};
    final settings = map['settings'] is Map
        ? JsonMap.from(map['settings'] as Map)
        : const <String, dynamic>{};

    final ratesRaw = map['partyLastRates'];
    final partyLastRates = <String, JsonMap>{};
    if (ratesRaw is Map) {
      ratesRaw.forEach((k, v) {
        if (v is Map) partyLastRates[k.toString()] = JsonMap.from(v);
      });
    }

    final targetsRaw = map['monthlyTargets'];
    final monthlyTargets = <String, JsonMap>{};
    if (targetsRaw is Map) {
      targetsRaw.forEach((k, v) {
        if (v is Map) monthlyTargets[k.toString()] = JsonMap.from(v);
      });
    }

    final invList =
        List<JsonMap>.from(invoicesOverride ?? _mMapList(map['invoices']))
          ..sort((a, b) {
            final ams = _mToInt(a['createdAtMs'], _mToInt(a['updatedAtMs']));
            final bms = _mToInt(b['createdAtMs'], _mToInt(b['updatedAtMs']));
            return bms.compareTo(ams);
          });

    return BusinessData(
      stock: stockOverride ?? _mMapList(map['stock']),
      parties: _mMapList(map['parties']),
      invoices: invList,
      quotations: _mMapList(map['quotations']),
      payments: _mMapList(map['payments']),
      creditNotes: _mMapList(map['creditNotes']),
      stockAdjustments: _mMapList(map['stockAdjustments']),
      purchaseLogs: _mMapList(map['purchaseLogs']),
      activityLogs: _mMapList(map['activityLogs']),
      partyLastRates: partyLastRates,
      monthlyTargets: monthlyTargets,
      nextInvoiceSeq: _mToInt(settings['nextInvoiceSeq'], 1).clamp(1, 9999999),
      nextShopSeq: _mToInt(settings['nextShopSeq'], 1).clamp(1, 9999999),
      ownerUid: map['ownerUid']?.toString() ?? '',
      activeDeviceId: settings['activeDeviceId']?.toString() ?? '',
      muteSound: settings['muteSound'] == true,
      appPin: settings['appPin']?.toString() ?? '',
      lastBackupDate: settings['lastBackupDate']?.toString() ?? '',
      lastSyncTime: settings['lastSyncTime']?.toString() ?? '',
      pendingSyncCount: _mToInt(settings['pendingSyncCount'], 0),
      subcollectionsMigrated: settings['subcollectionsMigrated'] == true,
    );
  }
}
