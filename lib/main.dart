import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

typedef JsonMap = Map<String, dynamic>;

const String kFirmName = 'Shyam Power Tools';
const String kFirmAddress = 'Katargam, Surat - 395004';
const String kFirmPhones = '93289 40531 | 94262 32123';
const String kDocPath = 'businesses/shyam_power_tools';

// Shortcut UID -> Email mapping so you don't need to type the full email
const String kDefaultUserId = 'soham';
const String kDefaultEmail = 'chauhansoham1811@gmail.com';

const Color kBgWhite = Color(0xFFF8FBFF);
const Color kSurfaceWhite = Color(0xFFFFFFFF);
const Color kSkyTint = Color(0xFFE0F2FE);
const Color kSkyLight = Color(0xFFF0F9FF);
const Color kSkyBorder = Color(0xFFBAE6FD);
const Color kSkyPrimary = Color(0xFF0284C7);
const Color kSkyDark = Color(0xFF0369A1);
const Color kInkDark = Color(0xFF0F172A);
const Color kInkMuted = Color(0xFF475569);

const List<String> kFixedCategories = [
  'Tools',
  'Spare Parts',
  'Accessories',
];

const int kLowStockThreshold = 2;

enum PrintFormat {
  a4Duplicate('A4 (2× A5: Original + Duplicate)', PdfPageFormat.a4),
  a4Single('A4 (Single Copy)', PdfPageFormat.a4),
  a5('A5 Invoice', PdfPageFormat.a5),
  thermal80('Thermal 80mm Roll', PdfPageFormat.roll80);

  final String label;
  final PdfPageFormat pageFormat;
  const PrintFormat(this.label, this.pageFormat);
}

const FirebaseOptions kFirebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyCSRenCCPKmD8yjRyDSTxqPHvmrEYAi-mM',
  authDomain: 'shyam-power-tools.firebaseapp.com',
  projectId: 'shyam-power-tools',
  storageBucket: 'shyam-power-tools.firebasestorage.app',
  messagingSenderId: '1007979375807',
  appId: '1:1007979375807:web:a726ce41077ba053ca2a0a',
  measurementId: 'G-2JR67WF2H9',
);

final NumberFormat _inrFmt = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);

final NumberFormat _pdfRsFmt = NumberFormat.currency(
  locale: 'en_IN',
  symbol: 'Rs. ',
  decimalDigits: 0,
);

String fmtINR(num value) => _inrFmt.format(value);
String fmtPdfRs(num value) => _pdfRsFmt.format(value);

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const int _midnightId = 1200;
  static const int _overdueId = 2100;
  static const String _channelId = 'spt_alerts';
  static const String _channelName = 'Shyam Power Tools Alerts';

  Future<void> init() async {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidInit);
    await _plugin.initialize(settings);

    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();
    await androidImpl?.requestExactAlarmsPermission();
  }

  tz.TZDateTime _nextMidnightIst() {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, 0, 0);
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  Future<void> scheduleMidnightSummary({
    required double todaySales,
    required double todayCollection,
  }) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: 'Daily 12:00 AM closing summary',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
      ),
    );
    await _plugin.zonedSchedule(
      _midnightId,
      'Daily Closing Summary',
      'Sales: ${fmtINR(todaySales)} | Collected: ${fmtINR(todayCollection)}',
      _nextMidnightIst(),
      details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> notifyOverdue21Days(int count, String sample) async {
    if (count <= 0) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    await _plugin.show(
      _overdueId,
      '21-Day Payment Reminder',
      '$count invoice(s) overdue: $sample',
      details,
    );
  }

  Future<void> showTestNow({
    required double todaySales,
    required double todayCollection,
  }) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        importance: Importance.max,
        priority: Priority.high,
      ),
    );
    await _plugin.show(
      1201,
      'Test Daily Closing',
      'Sales: ${fmtINR(todaySales)} | Collected: ${fmtINR(todayCollection)}',
      details,
    );
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: kFirebaseOptions);
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );
  await NotificationService.instance.init();
  runApp(const ShyamPowerToolsApp());
}

class ShyamPowerToolsApp extends StatelessWidget {
  const ShyamPowerToolsApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: kSkyPrimary,
      brightness: Brightness.light,
      primary: kSkyPrimary,
      onPrimary: Colors.white,
      secondary: kSkyDark,
      surface: kSurfaceWhite,
      onSurface: kInkDark,
    );

    return MaterialApp(
      title: kFirmName,
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.light,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: scheme,
        scaffoldBackgroundColor: kBgWhite,
        appBarTheme: const AppBarTheme(
          backgroundColor: kSurfaceWhite,
          foregroundColor: kInkDark,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: kSurfaceWhite,
          indicatorColor: kSkyTint,
          surfaceTintColor: Colors.transparent,
          iconTheme: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const IconThemeData(color: kSkyDark);
            }
            return const IconThemeData(color: kInkMuted);
          }),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const TextStyle(
                color: kSkyDark,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              );
            }
            return const TextStyle(color: kInkMuted, fontSize: 12);
          }),
        ),
        cardTheme: CardTheme(
          elevation: 0,
          color: kSurfaceWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: kSkyBorder),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: kSurfaceWhite,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: kSkyBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: kSkyBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: kSkyPrimary, width: 1.8),
          ),
        ),
      ),
      home: const SplashGate(),
    );
  }
}

class SplashGate extends StatefulWidget {
  const SplashGate({super.key});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  bool _done = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return const AuthGate();
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFBAE6FD), kSkyLight, kBgWhite],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF38BDF8), kSkyDark],
                  ),
                ),
                child: const Icon(Icons.handyman_rounded,
                    size: 48, color: Colors.white),
              ),
              const SizedBox(height: 16),
              const Text(kFirmName,
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: kInkDark)),
              const Text('Counter-First Sky-Blue Billing',
                  style:
                      TextStyle(color: kSkyDark, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        if (snap.data == null) return const LoginScreen();
        return const HomeShell();
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _uidCtrl = TextEditingController(text: kDefaultUserId);
  final _passCtrl = TextEditingController();
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;
  String? _info;

  String _resolveEmail(String raw) {
    final v = raw.trim().toLowerCase();
    if (v.isEmpty || v == kDefaultUserId || v == 'sohamchauhan') {
      return kDefaultEmail;
    }
    if (!v.contains('@')) {
      return kDefaultEmail;
    }
    return raw.trim();
  }

  Future<void> _signIn() async {
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });
    try {
      final email = _resolveEmail(_uidCtrl.text);
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: _passCtrl.text,
      );
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? 'Authentication failed');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });
    try {
      final email = _resolveEmail(_uidCtrl.text);
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      setState(() => _info = 'Password reset link $email પર મોકલી દીધી છે.');
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? 'Reset link મોકલવામાં ભૂલ આવી.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _uidCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFBAE6FD), kSkyLight, kBgWhite],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(kFirmName,
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: kInkDark)),
                    const Text('Secure Vault Sign-In',
                        style: TextStyle(
                            color: kSkyDark, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 16),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(_error!,
                            style: const TextStyle(color: Colors.redAccent)),
                      ),
                    if (_info != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(_info!,
                            style: const TextStyle(
                                color: Color(0xFF047857),
                                fontWeight: FontWeight.w600)),
                      ),
                    TextField(
                      controller: _uidCtrl,
                      decoration: const InputDecoration(
                        labelText: 'User ID (or Email)',
                        hintText: 'soham',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _passCtrl,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Show Password'
                              : 'Hide Password',
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _loading ? null : _forgotPassword,
                        child: const Text(
                          'Forgot Password?',
                          style: TextStyle(
                            color: kSkyDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: kSkyPrimary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _loading ? null : _signIn,
                      child: Text(_loading ? 'Verifying...' : 'Unlock Vault'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BusinessData {
  final List<JsonMap> stock;
  final List<JsonMap> parties;
  final List<JsonMap> invoices;
  final List<JsonMap> quotations;
  final List<JsonMap> payments;
  final List<JsonMap> creditNotes;
  final List<JsonMap> stockAdjustments;
  final Map<String, JsonMap> partyLastRates;
  final Map<String, JsonMap> monthlyTargets;
  final int nextInvoiceSeq;
  final String ownerUid;
  final String activeDeviceId;

  BusinessData({
    required this.stock,
    required this.parties,
    required this.invoices,
    required this.quotations,
    required this.payments,
    required this.creditNotes,
    required this.stockAdjustments,
    required this.partyLastRates,
    required this.monthlyTargets,
    required this.nextInvoiceSeq,
    required this.ownerUid,
    required this.activeDeviceId,
  });

  factory BusinessData.fromMap(JsonMap? raw) {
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

    final rawStock = castList(map['stock']).map((s) {
      final cat = s['category']?.toString() ?? '';
      return {
        ...s,
        'category': kFixedCategories.contains(cat) ? cat : 'Tools',
      };
    }).toList();

    return BusinessData(
      stock: rawStock,
      parties: castList(map['parties']),
      invoices: castList(map['invoices']),
      quotations: castList(map['quotations']),
      payments: castList(map['payments']),
      creditNotes: castList(map['creditNotes']),
      stockAdjustments: castList(map['stockAdjustments']),
      partyLastRates: castMap(map['partyLastRates']),
      monthlyTargets: castMap(map['monthlyTargets']),
      nextInvoiceSeq: (settings['nextInvoiceSeq'] as num?)?.toInt() ?? 1,
      ownerUid: map['ownerUid']?.toString() ?? '',
      activeDeviceId: settings['activeDeviceId']?.toString() ?? '',
    );
  }

  JsonMap toJsonMap() => {
        'stock': stock,
        'parties': parties,
        'invoices': invoices,
        'quotations': quotations,
        'payments': payments,
        'creditNotes': creditNotes,
        'stockAdjustments': stockAdjustments,
        'partyLastRates': partyLastRates,
        'monthlyTargets': monthlyTargets,
        'settings': {
          'nextInvoiceSeq': nextInvoiceSeq,
          'activeDeviceId': activeDeviceId,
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
    Map<String, JsonMap>? partyLastRates,
    Map<String, JsonMap>? monthlyTargets,
    int? nextInvoiceSeq,
    String? ownerUid,
    String? activeDeviceId,
  }) {
    return BusinessData(
      stock: stock ?? this.stock,
      parties: parties ?? this.parties,
      invoices: invoices ?? this.invoices,
      quotations: quotations ?? this.quotations,
      payments: payments ?? this.payments,
      creditNotes: creditNotes ?? this.creditNotes,
      stockAdjustments: stockAdjustments ?? this.stockAdjustments,
      partyLastRates: partyLastRates ?? this.partyLastRates,
      monthlyTargets: monthlyTargets ?? this.monthlyTargets,
      nextInvoiceSeq: nextInvoiceSeq ?? this.nextInvoiceSeq,
      ownerUid: ownerUid ?? this.ownerUid,
      activeDeviceId: activeDeviceId ?? this.activeDeviceId,
    );
  }

  static bool isCancelled(JsonMap inv) => inv['status'] == 'cancelled';

  String get currentMonthKey => DateFormat('yyyy-MM').format(DateTime.now());

  String get prevMonthKey {
    final now = DateTime.now();
    return DateFormat('yyyy-MM').format(DateTime(now.year, now.month - 1, 1));
  }

  double salesTargetForMonth(String key) =>
      (monthlyTargets[key]?['salesTarget'] as num?)?.toDouble() ?? 500000;

  double collectionTargetForMonth(String key) =>
      (monthlyTargets[key]?['collectionTarget'] as num?)?.toDouble() ?? 400000;

  double monthSales(String key) {
    double sum = 0;
    for (final inv in invoices) {
      if (isCancelled(inv)) continue;
      final d = inv['date']?.toString() ?? '';
      if (d.startsWith(key)) {
        sum += (inv['grandTotal'] as num?)?.toDouble() ?? 0;
      }
    }
    for (final cn in creditNotes) {
      final d = cn['date']?.toString() ?? '';
      if (d.startsWith(key)) {
        sum -= (cn['amount'] as num?)?.toDouble() ?? 0;
      }
    }
    return sum;
  }

  double monthCollected(String key) {
    double sum = 0;
    for (final p in payments) {
      final d = p['date']?.toString() ?? '';
      if (d.startsWith(key)) sum += (p['amount'] as num?)?.toDouble() ?? 0;
    }
    return sum;
  }

  double partyBalance(String partyId) {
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
      if (isCancelled(inv)) continue;
      if (inv['partyId'] != partyId) continue;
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

class _DraftItemTile extends StatefulWidget {
  final JsonMap item;
  final int availableStock;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  const _DraftItemTile({
    super.key,
    required this.item,
    required this.availableStock,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  State<_DraftItemTile> createState() => _DraftItemTileState();
}

class _DraftItemTileState extends State<_DraftItemTile> {
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _rateCtrl;

  @override
  void initState() {
    super.initState();
    _qtyCtrl = TextEditingController(text: '${widget.item['qty'] ?? 1}');
    _rateCtrl = TextEditingController(text: '${widget.item['rate'] ?? 0}');
  }

  @override
  void didUpdateWidget(covariant _DraftItemTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    final qtyStr = '${widget.item['qty'] ?? 1}';
    if (_qtyCtrl.text != qtyStr && !FocusScope.of(context).hasFocus) {
      _qtyCtrl.text = qtyStr;
    }
    final rateStr = '${widget.item['rate'] ?? 0}';
    if (_rateCtrl.text != rateStr && !FocusScope.of(context).hasFocus) {
      _rateCtrl.text = rateStr;
    }
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

  void _recalc() {
    final q = (int.tryParse(_qtyCtrl.text.trim()) ?? 0).clamp(0, 999999);
    final r = (double.tryParse(_rateCtrl.text.trim()) ?? 0)
        .clamp(0.0, 99999999.0);
    widget.item['qty'] = q;
    widget.item['rate'] = r;
    widget.item['amount'] = q * r;
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final isManual = widget.item['manual'] == true;
    final qty = (widget.item['qty'] as num?)?.toInt() ?? 0;
    final rate = (widget.item['rate'] as num?)?.toDouble() ?? 0;
    final overStock = !isManual && qty > widget.availableStock;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: overStock ? const Color(0xFFFEF2F2) : kSkyLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: overStock ? const Color(0xFFFECACA) : kSkyBorder,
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
                      color: kInkDark),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 58,
                child: TextField(
                  controller: _qtyCtrl,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 12.5),
                  decoration: const InputDecoration(
                    labelText: 'Qty',
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  ),
                  onChanged: (_) => _recalc(),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 74,
                child: TextField(
                  controller: _rateCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(fontSize: 12.5),
                  decoration: const InputDecoration(
                    labelText: 'Rate',
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  ),
                  onChanged: (_) => _recalc(),
                ),
              ),
              const SizedBox(width: 6),
              Text(fmtINR(qty * rate),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: kSkyDark)),
              InkWell(
                onTap: widget.onRemove,
                child: const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Icon(Icons.close, size: 17, color: Colors.redAccent),
                ),
              ),
            ],
          ),
          if (overStock)
            const Text('Exceeds stock',
                style: TextStyle(color: Colors.redAccent, fontSize: 10.5)),
        ],
      ),
    );
  }
}

List<List<JsonMap>> _chunkItems(List<JsonMap> items, int chunkSize) {
  final out = <List<JsonMap>>[];
  for (int i = 0; i < items.length; i += chunkSize) {
    out.add(items.sublist(i, math.min(i + chunkSize, items.length)));
  }
  return out.isEmpty ? [<JsonMap>[]] : out;
}

pw.Widget _invoiceSlip(
  JsonMap inv,
  List<JsonMap> slipItems, {
  required int startIndex,
  required int pageNo,
  required int totalPages,
  required bool showTotals,
  required String copyTag,
  required bool compact,
}) {
  final prevDue = (inv['previousBalance'] as num?)?.toDouble() ?? 0;
  final discount = (inv['discount'] as num?)?.toDouble() ?? 0;
  final transport = (inv['transport'] as num?)?.toDouble() ?? 0;
  final roundOff = (inv['roundOff'] as num?)?.toDouble() ?? 0;
  final billTotal = (inv['grandTotal'] as num?)?.toDouble() ?? 0;
  final netPayable =
      (inv['netPayable'] as num?)?.toDouble() ?? (billTotal + prevDue);

  final rawDate = inv['date']?.toString() ?? '';
  final parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
  final dueDate = parsedDate.add(const Duration(days: 21));
  final displayDate = DateFormat('dd-MM-yyyy').format(parsedDate);
  final displayDueDate = DateFormat('dd-MM-yyyy').format(dueDate);
  final topDate = DateFormat('dd MMM yyyy').format(parsedDate);
  final billNo = inv['billNo']?.toString() ?? 'SPT-0001';
  final cancelled = BusinessData.isCancelled(inv);

  final double titleSize = compact ? 15 : 26;
  final double pad = compact ? 6 : 14;
  final double cellPad = compact ? 1.8 : 5;

  return pw.Container(
    padding: pw.EdgeInsets.all(pad),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: PdfColors.grey500, width: 0.7),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(cancelled ? 'INVOICE (CANCELLED)' : 'INVOICE',
                    style: pw.TextStyle(
                        fontSize: titleSize, fontWeight: pw.FontWeight.bold)),
                pw.Text('$copyTag  |  Page $pageNo/$totalPages',
                    style: pw.TextStyle(
                        fontSize: compact ? 7.2 : 9,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey700)),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(topDate,
                    style: pw.TextStyle(fontSize: compact ? 7.8 : 10)),
                pw.Text('Invoice No. $billNo',
                    style: pw.TextStyle(
                        fontSize: compact ? 7.8 : 10,
                        fontStyle: pw.FontStyle.italic)),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: compact ? 3 : 10),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(kFirmName,
                      style: pw.TextStyle(
                          fontSize: compact ? 8 : 10.5,
                          fontWeight: pw.FontWeight.bold)),
                  pw.Text('$kFirmAddress | $kFirmPhones',
                      style: pw.TextStyle(fontSize: compact ? 7 : 9)),
                ],
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Bill To: ${inv['partyName'] ?? ''}',
                      style: pw.TextStyle(
                          fontSize: compact ? 8 : 10,
                          fontWeight: pw.FontWeight.bold)),
                  pw.Text(
                      'Date: $displayDate | Due: $displayDueDate${(inv['biltyNo']?.toString() ?? '').isNotEmpty ? ' | LR: ${inv['biltyNo']}' : ''}',
                      style: pw.TextStyle(fontSize: compact ? 7 : 9)),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: compact ? 3 : 6),
        pw.Container(
          padding: pw.EdgeInsets.symmetric(vertical: cellPad),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: PdfColors.black, width: 0.8),
              bottom: pw.BorderSide(color: PdfColors.black, width: 0.8),
            ),
          ),
          child: pw.Row(
            children: [
              pw.Expanded(
                  flex: 5,
                  child: pw.Text('DESCRIPTION',
                      style: pw.TextStyle(
                          fontSize: compact ? 7.2 : 9,
                          fontWeight: pw.FontWeight.bold))),
              pw.Expanded(
                  flex: 2,
                  child: pw.Text('QTY',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                          fontSize: compact ? 7.2 : 9,
                          fontWeight: pw.FontWeight.bold))),
              pw.Expanded(
                  flex: 2,
                  child: pw.Text('RATE',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                          fontSize: compact ? 7.2 : 9,
                          fontWeight: pw.FontWeight.bold))),
              pw.Expanded(
                  flex: 2,
                  child: pw.Text('AMOUNT',
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                          fontSize: compact ? 7.2 : 9,
                          fontWeight: pw.FontWeight.bold))),
            ],
          ),
        ),
        ...slipItems.asMap().entries.map((entry) {
          final idx = startIndex + entry.key + 1;
          final e = entry.value;
          final hsn =
              (e['hsn']?.toString() ?? '').isEmpty ? '' : ' [${e['hsn']}]';
          return pw.Padding(
            padding: pw.EdgeInsets.symmetric(vertical: cellPad),
            child: pw.Row(
              children: [
                pw.Expanded(
                    flex: 5,
                    child: pw.Text('$idx. ${e['name'] ?? ''}$hsn',
                        maxLines: 1,
                        style: pw.TextStyle(fontSize: compact ? 7.2 : 9.2))),
                pw.Expanded(
                    flex: 2,
                    child: pw.Text('${e['qty']}',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: compact ? 7.2 : 9.2))),
                pw.Expanded(
                    flex: 2,
                    child: pw.Text(fmtPdfRs((e['rate'] as num?) ?? 0),
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: compact ? 7.2 : 9.2))),
                pw.Expanded(
                    flex: 2,
                    child: pw.Text(fmtPdfRs((e['amount'] as num?) ?? 0),
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(fontSize: compact ? 7.2 : 9.2))),
              ],
            ),
          );
        }),
        if (showTotals) ...[
          pw.Divider(color: PdfColors.black, thickness: 0.8),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.SizedBox(
              width: compact ? 185 : 230,
              child: pw.Column(
                children: [
                  if (discount > 0)
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('DISCOUNT',
                            style: pw.TextStyle(fontSize: compact ? 7.2 : 9)),
                        pw.Text('-${fmtPdfRs(discount)}',
                            style: pw.TextStyle(fontSize: compact ? 7.2 : 9)),
                      ],
                    ),
                  if (transport > 0)
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('TRANSPORT',
                            style: pw.TextStyle(fontSize: compact ? 7.2 : 9)),
                        pw.Text(fmtPdfRs(transport),
                            style: pw.TextStyle(fontSize: compact ? 7.2 : 9)),
                      ],
                    ),
                  if (roundOff != 0)
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('ROUND OFF',
                            style: pw.TextStyle(fontSize: compact ? 7.2 : 9)),
                        pw.Text(fmtPdfRs(roundOff),
                            style: pw.TextStyle(fontSize: compact ? 7.2 : 9)),
                      ],
                    ),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('BILL TOTAL',
                          style: pw.TextStyle(
                              fontSize: compact ? 7.8 : 10,
                              fontWeight: pw.FontWeight.bold)),
                      pw.Text(fmtPdfRs(billTotal),
                          style: pw.TextStyle(
                              fontSize: compact ? 7.8 : 10,
                              fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                  if (prevDue > 0) ...[
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('PREVIOUS DUE',
                            style: pw.TextStyle(fontSize: compact ? 7.2 : 9)),
                        pw.Text(fmtPdfRs(prevDue),
                            style: pw.TextStyle(fontSize: compact ? 7.2 : 9)),
                      ],
                    ),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('NET PAYABLE',
                            style: pw.TextStyle(
                                fontSize: compact ? 8.2 : 10.5,
                                fontWeight: pw.FontWeight.bold)),
                        pw.Text(fmtPdfRs(netPayable),
                            style: pw.TextStyle(
                                fontSize: compact ? 8.2 : 10.5,
                                fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ] else
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text('Continued on next page...',
                style: pw.TextStyle(
                    fontSize: compact ? 7.2 : 8.8,
                    fontStyle: pw.FontStyle.italic,
                    color: PdfColors.grey700)),
          ),
      ],
    ),
  );
}

Future<Uint8List> buildInvoicePdfBytes(
  JsonMap inv, {
  PrintFormat format = PrintFormat.a4Duplicate,
}) async {
  final doc = pw.Document();
  final allItems = ((inv['items'] as List?) ?? const [])
      .map((e) => JsonMap.from(e as Map))
      .toList();

  if (format == PrintFormat.a4Duplicate) {
    final chunks = _chunkItems(allItems, 18);
    int startIdx = 0;
    for (int i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      final currentStart = startIdx;
      final isLast = i == chunks.length - 1;
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(12),
          build: (_) => pw.Column(
            children: [
              pw.Expanded(
                child: _invoiceSlip(
                  inv,
                  chunk,
                  startIndex: currentStart,
                  pageNo: i + 1,
                  totalPages: chunks.length,
                  showTotals: isLast,
                  copyTag: 'ORIGINAL FOR OFFICE (A5)',
                  compact: true,
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 4),
                child: pw.Text(
                  '- - - - - - - - - - - - - - - CUT HERE (2× A5 ON A4) - - - - - - - - - - - - - - -',
                  style: const pw.TextStyle(
                      fontSize: 7.2, color: PdfColors.grey600),
                ),
              ),
              pw.Expanded(
                child: _invoiceSlip(
                  inv,
                  chunk,
                  startIndex: currentStart,
                  pageNo: i + 1,
                  totalPages: chunks.length,
                  showTotals: isLast,
                  copyTag: 'DUPLICATE FOR PARTY (A5)',
                  compact: true,
                ),
              ),
            ],
          ),
        ),
      );
      startIdx += chunk.length;
    }
  } else {
    final compact = format == PrintFormat.thermal80 || format == PrintFormat.a5;
    final chunkSize = format == PrintFormat.thermal80
        ? 25
        : (format == PrintFormat.a5 ? 24 : 36);
    final chunks = _chunkItems(allItems, chunkSize);
    int startIdx = 0;
    for (int i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      final currentStart = startIdx;
      final isLast = i == chunks.length - 1;
      doc.addPage(
        pw.Page(
          pageFormat: format.pageFormat,
          margin: pw.EdgeInsets.all(format == PrintFormat.thermal80 ? 8 : 20),
          build: (_) => _invoiceSlip(
            inv,
            chunk,
            startIndex: currentStart,
            pageNo: i + 1,
            totalPages: chunks.length,
            showTotals: isLast,
            copyTag:
                format == PrintFormat.thermal80 ? 'THERMAL COPY' : 'ORIGINAL',
            compact: compact,
          ),
        ),
      );
      startIdx += chunk.length;
    }
  }
  return doc.save();
}

Future<void> openInvoicePreviewDialog(BuildContext context, JsonMap inv) async {
  PrintFormat selected = PrintFormat.a4Duplicate;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => StatefulBuilder(
      builder: (ctx, setLocal) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.88,
        child: Column(
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [kSkyTint, kSurfaceWhite]),
              ),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<PrintFormat>(
                      value: selected,
                      decoration: const InputDecoration(
                        labelText: 'Print Format',
                        isDense: true,
                      ),
                      items: PrintFormat.values
                          .map((f) => DropdownMenuItem(
                                value: f,
                                child: Text(f.label),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setLocal(() => selected = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: kSkyPrimary),
                    icon: const Icon(Icons.share, color: Colors.white),
                    tooltip: 'Share PDF',
                    onPressed: () async {
                      final bytes =
                          await buildInvoicePdfBytes(inv, format: selected);
                      await Printing.sharePdf(
                          bytes: bytes, filename: '${inv['billNo']}.pdf');
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: PdfPreview(
                key: ValueKey(selected),
                build: (_) => buildInvoicePdfBytes(inv, format: selected),
                canChangePageFormat: false,
                canChangeOrientation: false,
                canDebug: false,
                allowPrinting: true,
                allowSharing: true,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<Uint8List> buildStockPdfBytes(
    List<JsonMap> stock, String titleLabel) async {
  final doc = pw.Document();
  final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('$kFirmName - Stock Report ($titleLabel) - $today',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: ['Item', 'Code', 'Category', 'Qty', 'Rate', 'Value'],
            data: stock.map((s) {
              final qty = (s['qty'] as num?)?.toInt() ?? 0;
              final rate = (s['rate'] as num?)?.toDouble() ?? 0;
              return [
                '${s['name']}',
                '${s['hsn'] ?? '-'}',
                '${s['category'] ?? 'Tools'}',
                '$qty',
                fmtPdfRs(rate),
                fmtPdfRs(qty * rate),
              ];
            }).toList(),
          ),
        ],
      ),
    ),
  );
  return doc.save();
}

Future<Uint8List> buildPartyLedgerPdfBytes(
  JsonMap party,
  List<JsonMap> bills,
  List<JsonMap> payments,
  List<JsonMap> returns,
  double balance, {
  String rangeLabel = 'FY 2026-27 (01-04-2026 to 31-03-2027)',
  DateTime? startDate,
  DateTime? endDate,
}) async {
  bool inRange(dynamic rawDate) {
    if (startDate == null || endDate == null) return true;
    final d = DateTime.tryParse(rawDate?.toString() ?? '');
    if (d == null) return false;
    return !d.isBefore(startDate) && !d.isAfter(endDate);
  }

  final doc = pw.Document();
  final rows = <List<String>>[];
  double debitTotal = 0;
  double creditTotal = 0;
  final opening = (party['openingBalance'] as num?)?.toDouble() ?? 0;

  for (final b in bills.where((x) => inRange(x['date']))) {
    final cancelled = BusinessData.isCancelled(b);
    final amt = cancelled ? 0.0 : ((b['grandTotal'] as num?)?.toDouble() ?? 0);
    debitTotal += amt;
    rows.add([
      '${b['date']}',
      'Invoice ${b['billNo']}${cancelled ? ' [CANCELLED]' : ''} (LR: ${b['biltyNo'] ?? '-'})',
      fmtPdfRs(amt),
      '-',
    ]);
  }
  for (final p in payments.where((x) => inRange(x['date']))) {
    final amt = (p['amount'] as num?)?.toDouble() ?? 0;
    creditTotal += amt;
    rows.add([
      '${p['date']}',
      'Payment ${p['note'] ?? ''} ${p['allocNote'] ?? ''}'.trim(),
      '-',
      fmtPdfRs(amt),
    ]);
  }
  for (final cn in returns.where((x) => inRange(x['date']))) {
    final amt = (cn['amount'] as num?)?.toDouble() ?? 0;
    creditTotal += amt;
    rows.add([
      '${cn['date']}',
      'Credit Note ${cn['reason'] ?? ''}',
      '-',
      fmtPdfRs(amt),
    ]);
  }

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('$kFirmName - Party Ledger ($rangeLabel)',
              style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
          pw.Text(
              'Party: ${party['name']} | Phone: ${party['phone'] ?? ''} | Opening: ${fmtPdfRs(opening)}'),
          pw.Text(
              'Summary -> Opening: ${fmtPdfRs(opening)} | Debit: ${fmtPdfRs(debitTotal)} | Credit: ${fmtPdfRs(creditTotal)}'),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Particulars', 'Debit', 'Credit'],
            data: rows,
          ),
          pw.SizedBox(height: 12),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text('Closing Balance: ${fmtPdfRs(balance)}',
                style:
                    pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          ),
        ],
      ),
    ),
  );
  return doc.save();
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  bool _saving = false;
  String? _lastNotifiedDay;
  final String _deviceId =
      'dev_${DateTime.now().millisecondsSinceEpoch % 100000}';
  final _docRef = FirebaseFirestore.instance.doc(kDocPath);

  void _toastUndo(String label, BusinessData previous) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label removed.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => _save(previous),
        ),
      ),
    );
  }

  Future<void> _save(BusinessData d) async {
    if (_saving) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() => _saving = true);
    try {
      final owner = d.ownerUid.isEmpty ? user.uid : d.ownerUid;
      final devId = d.activeDeviceId.isEmpty ? _deviceId : d.activeDeviceId;
      await _docRef.set({
        ...d.copyWith(ownerUid: owner, activeDeviceId: devId).toJsonMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Saved offline. Will sync automatically when online.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  List<JsonMap> _restoreStockFromInvoice(
      List<JsonMap> currentStock, JsonMap inv) {
    final items = ((inv['items'] as List?) ?? const [])
        .map((e) => JsonMap.from(e as Map))
        .toList();
    final map = {
      for (final s in currentStock) s['id'].toString(): JsonMap.from(s)
    };
    for (final it in items) {
      if (it['manual'] == true) continue;
      final id = it['itemId']?.toString() ?? '';
      final qty = (it['qty'] as num?)?.toInt() ?? 0;
      if (id.isNotEmpty && map.containsKey(id)) {
        final cur = (map[id]!['qty'] as num?)?.toInt() ?? 0;
        map[id]!['qty'] = cur + qty;
      }
    }
    return map.values.toList();
  }

  void _syncAlerts(BusinessData d) {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    if (_lastNotifiedDay == today) return;
    _lastNotifiedDay = today;

    final todaySales = d.invoices
        .where((i) => !BusinessData.isCancelled(i) && i['date'] == today)
        .fold<double>(
            0, (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));
    final todayPaid = d.payments
        .where((p) => p['date'] == today)
        .fold<double>(0, (s, p) => s + ((p['amount'] as num?)?.toDouble() ?? 0));

    NotificationService.instance.scheduleMidnightSummary(
      todaySales: todaySales,
      todayCollection: todayPaid,
    );

    final overdue = d.overdueInvoices21Days();
    if (overdue.isNotEmpty) {
      final sample = overdue
          .take(2)
          .map((e) => '${e['partyName']} (${e['billNo']})')
          .join(', ');
      NotificationService.instance.notifyOverdue21Days(overdue.length, sample);
    }
  }

  void _showMoreSheet(BuildContext context, BusinessData data) {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.request_quote_outlined, color: kSkyDark),
              title: const Text('Quotations / Drafts'),
              onTap: () {
                Navigator.pop(context);
                _showQuotationsSheet(context, data);
              },
            ),
            ListTile(
              leading: const Icon(Icons.nights_stay_rounded, color: kSkyDark),
              title: const Text('Daily Closing & GST-Free Summary'),
              onTap: () {
                Navigator.pop(context);
                _showClosingSheet(context, data);
              },
            ),
            ListTile(
              leading: const Icon(Icons.download_for_offline_rounded,
                  color: kSkyDark),
              title: const Text('Export JSON Backup'),
              onTap: () {
                Navigator.pop(context);
                _shareJsonBackup(data);
              },
            ),
            ListTile(
              leading: const Icon(Icons.restore_rounded, color: kSkyDark),
              title: const Text('Restore JSON Backup'),
              onTap: () {
                Navigator.pop(context);
                _restoreJsonDialog(context, data);
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings_backup_restore_rounded,
                  color: kSkyDark),
              title: const Text('Reset Invoice Number'),
              onTap: () {
                Navigator.pop(context);
                _resetInvoiceSeqDialog(context, data);
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: Colors.redAccent),
              title: const Text('Sign Out'),
              onTap: () {
                Navigator.pop(context);
                FirebaseAuth.instance.signOut();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    return StreamBuilder<DocumentSnapshot<JsonMap>>(
      stream: _docRef.snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final fromCache = snap.data?.metadata.isFromCache ?? false;
        final data = BusinessData.fromMap(snap.data?.data());
        if (currentUser != null &&
            data.ownerUid.isNotEmpty &&
            data.ownerUid != currentUser.uid) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Unauthorized vault account.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => FirebaseAuth.instance.signOut(),
                    child: const Text('Sign Out'),
                  ),
                ],
              ),
            ),
          );
        }
        _syncAlerts(data);

        Future<void> cancelInvoice(JsonMap inv, String reason) async {
          final nextStock = BusinessData.isCancelled(inv)
              ? data.stock
              : _restoreStockFromInvoice(data.stock, inv);
          final nowIso = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
          final nextInvoices = data.invoices.map((e) {
            if (e['id'] != inv['id']) return e;
            return {
              ...e,
              'status': 'cancelled',
              'cancelledAt': nowIso,
              'cancelReason': reason,
            };
          }).toList();
          await _save(data.copyWith(stock: nextStock, invoices: nextInvoices));
        }

        final pages = [
          DashboardTab(
            data: data,
            onSave: _save,
            onCancelInvoice: cancelInvoice,
            onEditInvoice: (oldInv) =>
                _editInvoiceMultiDialog(context, data, oldInv),
            onOpenNewBill: () => _openCreateInvoiceSheet(context, data),
            onOpenClosing: () => _showClosingSheet(context, data),
            onGoTab: (i) => setState(() => _tab = i),
          ),
          StockTab(
            data: data,
            onSave: _save,
            onUndo: (label, prev) => _toastUndo(label, prev),
          ),
          FoldersTab(
            data: data,
            onSave: _save,
            onCancelInvoice: cancelInvoice,
            onUndo: (label, prev) => _toastUndo(label, prev),
          ),
          PaymentsTab(data: data, onSave: _save),
        ];

        return Scaffold(
          appBar: AppBar(
            flexibleSpace: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [kSurfaceWhite, kSkyLight, kSkyTint],
                ),
                border: Border(bottom: BorderSide(color: kSkyBorder)),
              ),
            ),
            title: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF38BDF8), kSkyDark],
                    ),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(Icons.handyman_rounded,
                      size: 17, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _saving ? '$kFirmName (Saving...)' : kFirmName,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    Text(
                      fromCache ? 'Offline Cache' : 'Cloud Synced',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: fromCache
                            ? const Color(0xFFB45309)
                            : const Color(0xFF0F766E),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.more_vert_rounded),
                tooltip: 'More Tools',
                onPressed: () => _showMoreSheet(context, data),
              ),
            ],
          ),
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            transitionBuilder: (child, anim) =>
                FadeTransition(opacity: anim, child: child),
            child: KeyedSubtree(key: ValueKey(_tab), child: pages[_tab]),
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: kSkyPrimary,
            foregroundColor: Colors.white,
            onPressed:
                _saving ? null : () => _openCreateInvoiceSheet(context, data),
            icon: const Icon(Icons.receipt_long),
            label: const Text('New Bill'),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.dashboard_rounded), label: 'Dashboard'),
              NavigationDestination(
                  icon: Icon(Icons.inventory_2_rounded), label: 'Stock'),
              NavigationDestination(
                  icon: Icon(Icons.folder_shared_rounded), label: 'Folders'),
              NavigationDestination(
                  icon: Icon(Icons.payments_rounded), label: 'Payments'),
            ],
          ),
        );
      },
    );
  }

  void _showQuotationsSheet(BuildContext context, BusinessData d) {
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Saved Quotations / Drafts',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (d.quotations.isEmpty)
              const Text('No draft quotations saved.')
            else
              ...d.quotations.take(15).map((q) => ListTile(
                    title: Text(
                        '${q['partyName']} - ${fmtINR((q['grandTotal'] as num?) ?? 0)}'),
                    subtitle: Text('${q['date']}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.preview_rounded, color: kSkyDark),
                      onPressed: () => openInvoicePreviewDialog(context, q),
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Future<void> _restoreJsonDialog(BuildContext context, BusinessData d) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Restore JSON Backup'),
        content: TextField(
          controller: ctrl,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'Paste exported JSON backup here...',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Restore')),
        ],
      ),
    );
    if (ok != true || ctrl.text.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(ctrl.text.trim());
      if (decoded is! Map) throw const FormatException('Invalid JSON');
      final restored = BusinessData.fromMap(JsonMap.from(decoded));
      await _save(restored.copyWith(
        ownerUid: d.ownerUid,
        activeDeviceId: _deviceId,
      ));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup restored successfully.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid JSON backup format.')),
        );
      }
    }
  }

  Future<void> _shareJsonBackup(BusinessData d) async {
    final jsonStr = const JsonEncoder.withIndent('  ').convert(d.toJsonMap());
    final bytes = Uint8List.fromList(utf8.encode(jsonStr));
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'shyam_power_tools_backup_$stamp.json',
    );
  }

  Future<void> _editInvoiceMultiDialog(
    BuildContext context,
    BusinessData d,
    JsonMap oldInv,
  ) async {
    final dateCtrl =
        TextEditingController(text: oldInv['date']?.toString() ?? '');
    final biltyCtrl =
        TextEditingController(text: oldInv['biltyNo']?.toString() ?? '');
    final discCtrl = TextEditingController(text: '${oldInv['discount'] ?? 0}');
    final transCtrl =
        TextEditingController(text: '${oldInv['transport'] ?? 0}');
    final items = ((oldInv['items'] as List?) ?? const [])
        .map((e) => JsonMap.from(e as Map))
        .toList();
    if (items.isEmpty) return;

    final oldQtyById = <String, int>{};
    for (final it in items) {
      if (it['manual'] == true) continue;
      final id = it['itemId']?.toString() ?? '';
      oldQtyById[id] =
          (oldQtyById[id] ?? 0) + ((it['qty'] as num?)?.toInt() ?? 0);
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Edit ${oldInv['billNo']} (All Items)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: dateCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Date (YYYY-MM-DD)'),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: biltyCtrl,
                  decoration: const InputDecoration(labelText: 'Bilty / LR No.'),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: discCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Discount'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: transCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Transport'),
                      ),
                    ),
                  ],
                ),
                const Divider(),
                ...items.asMap().entries.map((entry) {
                  final i = entry.key;
                  final it = entry.value;
                  final stockObj = d.stock.firstWhere(
                    (s) => s['id'] == it['itemId'],
                    orElse: () => const {'qty': 999999},
                  );
                  final avail = (stockObj['qty'] as num?)?.toInt() ?? 0;
                  return _DraftItemTile(
                    key: ValueKey('edit_${it['itemId']}_$i'),
                    item: it,
                    availableStock: avail,
                    onChanged: () => setLocal(() {}),
                    onRemove: () => setLocal(() => items.removeAt(i)),
                  );
                }),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Update')),
          ],
        ),
      ),
    );
    if (ok != true) return;

    final cleanItems =
        items.where((it) => ((it['qty'] as num?)?.toInt() ?? 0) > 0).toList();
    if (cleanItems.isEmpty) return;

    final newQtyById = <String, int>{};
    for (final it in cleanItems) {
      if (it['manual'] == true) continue;
      final id = it['itemId']?.toString() ?? '';
      newQtyById[id] =
          (newQtyById[id] ?? 0) + ((it['qty'] as num?)?.toInt() ?? 0);
    }

    final nextStock = d.stock.map((s) {
      final id = s['id'].toString();
      final delta = (newQtyById[id] ?? 0) - (oldQtyById[id] ?? 0);
      if (delta == 0) return s;
      final cur = (s['qty'] as num?)?.toInt() ?? 0;
      return {...s, 'qty': (cur - delta).clamp(0, 999999)};
    }).toList();

    final rawSum = cleanItems.fold<double>(
        0, (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0));
    final discount = double.tryParse(discCtrl.text.trim()) ?? 0;
    final transport = double.tryParse(transCtrl.text.trim()) ?? 0;
    final beforeRound =
        (rawSum - discount + transport).clamp(0.0, double.infinity);
    final rounded = beforeRound.roundToDouble();
    final roundOff = rounded - beforeRound;
    final prevDue = (oldInv['previousBalance'] as num?)?.toDouble() ?? 0;

    final updatedInv = {
      ...oldInv,
      'date':
          dateCtrl.text.trim().isEmpty ? oldInv['date'] : dateCtrl.text.trim(),
      'biltyNo': biltyCtrl.text.trim(),
      'items': cleanItems,
      'discount': discount,
      'transport': transport,
      'roundOff': roundOff,
      'grandTotal': rounded,
      'netPayable': rounded + prevDue,
    };

    final nextInvoices = d.invoices
        .map((e) => e['id'] == oldInv['id'] ? updatedInv : e)
        .toList();

    await _save(d.copyWith(stock: nextStock, invoices: nextInvoices));
  }

  Future<void> _resetInvoiceSeqDialog(
      BuildContext context, BusinessData d) async {
    final ctrl = TextEditingController(text: d.nextInvoiceSeq.toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Reset Invoice Sequence'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Next Invoice Number'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Reset')),
        ],
      ),
    );
    if (ok != true) return;
    final nextSeq = (int.tryParse(ctrl.text.trim()) ?? 1).clamp(1, 9999999);
    await _save(d.copyWith(nextInvoiceSeq: nextSeq));
  }

  Future<void> _openManualItemDialog(
    BuildContext context,
    void Function(JsonMap) onAddManual,
  ) async {
    final nameCtrl = TextEditingController();
    final hsnCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final rateCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add Manual Item (No Stock Cut)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Item / Part Name',
                hintText: 'e.g. Armature pulled from new machine',
              ),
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
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Rate'),
                  ),
                ),
              ],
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
            child: const Text('Add to Bill'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final name = nameCtrl.text.trim();
    final qty = (int.tryParse(qtyCtrl.text.trim()) ?? 0).clamp(1, 999999);
    final rate = (double.tryParse(rateCtrl.text.trim()) ?? 0)
        .clamp(0.0, 99999999.0);
    if (name.isEmpty) return;

    onAddManual({
      'itemId': 'manual_${DateTime.now().microsecondsSinceEpoch}',
      'manual': true,
      'name': name,
      'hsn': hsnCtrl.text.trim(),
      'category': 'Manual',
      'qty': qty,
      'rate': rate,
      'amount': qty * rate,
    });
  }

  Future<void> _openCreateInvoiceSheet(
      BuildContext context, BusinessData d) async {
    if (d.parties.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one Party first.')),
      );
      return;
    }

    String partyId = d.parties.first['id'].toString();
    final dateCtrl = TextEditingController(
        text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
    final partySearchCtrl = TextEditingController();
    final biltyCtrl = TextEditingController();
    final discCtrl = TextEditingController(text: '0');
    final transCtrl = TextEditingController(text: '0');
    final searchCtrl = TextEditingController();
    final draftItems = <JsonMap>[]; // Starts empty (no auto-added item)
    bool showPicker = true;

    double rateForPartyItem(String pId, JsonMap stockItem) {
      final itemId = stockItem['id'].toString();
      final saved =
          (d.partyLastRates['${pId}_$itemId']?['rate'] as num?)?.toDouble();
      return saved ?? ((stockItem['rate'] as num?)?.toDouble() ?? 0);
    }

    void addDraft(JsonMap stockItem) {
      final itemId = stockItem['id'].toString();
      final rate = rateForPartyItem(partyId, stockItem);
      final idx = draftItems.indexWhere((e) => e['itemId'] == itemId);
      if (idx >= 0) {
        final nextQty = ((draftItems[idx]['qty'] as num?)?.toInt() ?? 1) + 1;
        final curRate = (draftItems[idx]['rate'] as num?)?.toDouble() ?? rate;
        draftItems[idx] = {
          ...draftItems[idx],
          'qty': nextQty,
          'amount': nextQty * curRate,
        };
      } else {
        draftItems.add({
          'itemId': itemId,
          'manual': false,
          'name': stockItem['name'].toString(),
          'hsn': stockItem['hsn']?.toString() ?? '',
          'category': stockItem['category']?.toString() ?? 'Tools',
          'qty': 1,
          'rate': rate,
          'amount': rate,
        });
      }
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final pq = partySearchCtrl.text.trim().toLowerCase();
          final partyMatches = pq.isEmpty
              ? d.parties
              : d.parties
                  .where((p) =>
                      (p['name']?.toString().toLowerCase() ?? '').contains(pq))
                  .toList();
          if (partyMatches.isNotEmpty &&
              !partyMatches.any((p) => p['id'].toString() == partyId)) {
            partyId = partyMatches.first['id'].toString();
          }

          final q = searchCtrl.text.trim().toLowerCase();
          final matches = q.isEmpty
              ? d.stock
              : d.stock
                  .where((s) =>
                      (s['name']?.toString().toLowerCase() ?? '').contains(q))
                  .toList();

          final partyObj = d.parties.firstWhere((e) => e['id'] == partyId);
          final prevBalance =
              d.partyBalance(partyId).clamp(0.0, double.infinity);
          final rawSum = draftItems.fold<double>(
              0, (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0));
          final discount = double.tryParse(discCtrl.text.trim()) ?? 0;
          final transport = double.tryParse(transCtrl.text.trim()) ?? 0;
          final beforeRound =
              (rawSum - discount + transport).clamp(0.0, double.infinity);
          final billTotal = beforeRound.roundToDouble();
          final roundOff = billTotal - beforeRound;
          final netPayable = billTotal + prevBalance;

          final billDate = dateCtrl.text.trim().isEmpty
              ? DateFormat('yyyy-MM-dd').format(DateTime.now())
              : dateCtrl.text.trim();
          final hasDuplicateBill = d.invoices.any((inv) =>
              !BusinessData.isCancelled(inv) &&
              inv['partyId'] == partyId &&
              inv['date'] == billDate &&
              (((inv['grandTotal'] as num?)?.toDouble() ?? 0) - billTotal)
                      .abs() <
                  1);

          JsonMap buildDraftInvoice() => {
                'billNo':
                    'SPT-${d.nextInvoiceSeq.toString().padLeft(4, '0')}',
                'partyName': partyObj['name'],
                'partyPhone': partyObj['phone'] ?? '',
                'date': billDate,
                'biltyNo': biltyCtrl.text.trim(),
                'items': draftItems,
                'discount': discount,
                'transport': transport,
                'roundOff': roundOff,
                'grandTotal': billTotal,
                'previousBalance': prevBalance,
                'netPayable': netPayable,
              };

          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.90,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                  14, 12, 14, MediaQuery.of(ctx).viewInsets.bottom + 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      gradient:
                          const LinearGradient(colors: [kSkyTint, kSkyLight]),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: kSkyBorder),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                            'Bill #SPT-${d.nextInvoiceSeq} · ${draftItems.length} items',
                            style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: kInkDark)),
                        Row(
                          children: [
                            TextButton.icon(
                              onPressed: () => _openManualItemDialog(
                                ctx,
                                (item) => setLocal(() => draftItems.add(item)),
                              ),
                              icon: const Icon(Icons.edit_note_rounded,
                                  size: 18, color: kSkyDark),
                              label: const Text('Manual',
                                  style: TextStyle(color: kSkyDark)),
                            ),
                            TextButton.icon(
                              onPressed: () =>
                                  setLocal(() => showPicker = !showPicker),
                              icon: Icon(
                                  showPicker
                                      ? Icons.keyboard_arrow_up
                                      : Icons.add_circle_outline,
                                  size: 18,
                                  color: kSkyDark),
                              label: Text(showPicker ? 'Hide' : 'Stock',
                                  style: const TextStyle(color: kSkyDark)),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.preview_rounded,
                                  color: kSkyDark),
                              onPressed: () => openInvoicePreviewDialog(
                                  ctx, buildDraftInvoice()),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (hasDuplicateBill)
                    Container(
                      padding: const EdgeInsets.all(6),
                      margin: const EdgeInsets.only(top: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Warning: Similar bill already exists for this party today.',
                        style: TextStyle(
                            color: Color(0xFF92400E), fontSize: 12),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: partySearchCtrl,
                          style: const TextStyle(fontSize: 13),
                          decoration: InputDecoration(
                            labelText: 'Party: ${partyObj['name']}',
                            isDense: true,
                          ),
                          onChanged: (_) => setLocal(() {}),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: biltyCtrl,
                          style: const TextStyle(fontSize: 13),
                          decoration: const InputDecoration(
                              labelText: 'LR No.', isDense: true),
                        ),
                      ),
                    ],
                  ),
                  if (pq.isNotEmpty)
                    SizedBox(
                      height: 52,
                      child: ListView.builder(
                        itemCount: partyMatches.length,
                        itemBuilder: (_, i) {
                          final p = partyMatches[i];
                          return ListTile(
                            dense: true,
                            title: Text(p['name'].toString()),
                            onTap: () => setLocal(() {
                              partyId = p['id'].toString();
                              partySearchCtrl.clear();
                            }),
                          );
                        },
                      ),
                    ),
                  if (showPicker) ...[
                    const SizedBox(height: 6),
                    TextField(
                      controller: searchCtrl,
                      style: const TextStyle(fontSize: 13),
                      decoration: const InputDecoration(
                        labelText: 'Search Stock Item to Add',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                      ),
                      onChanged: (_) => setLocal(() {}),
                    ),
                    SizedBox(
                      height: 76,
                      child: ListView.builder(
                        itemCount: matches.length,
                        itemBuilder: (_, i) {
                          final s = matches[i];
                          final lastR = rateForPartyItem(partyId, s);
                          final hist = d.rateHistoryForPartyItem(
                              partyId, s['id'].toString());
                          return ListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            title: Text('${s['name']}',
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                                'Stk:${s['qty']} · ${fmtINR(lastR)}',
                                style: const TextStyle(fontSize: 11)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.history,
                                      size: 17, color: kSkyDark),
                                  onPressed: () => showDialog(
                                    context: ctx,
                                    builder: (_) => AlertDialog(
                                      title:
                                          Text('Rate History: ${s['name']}'),
                                      content: Text(hist.isEmpty
                                          ? 'No previous bills.'
                                          : hist
                                              .map((h) =>
                                                  '${h['date']} (${h['billNo']}): ${fmtINR((h['rate'] as num?) ?? 0)}')
                                              .join('\n')),
                                      actions: [
                                        TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx),
                                            child: const Text('Close')),
                                      ],
                                    ),
                                  ),
                                ),
                                const Icon(Icons.add_circle_outline,
                                    color: kSkyPrimary, size: 20),
                              ],
                            ),
                            onTap: () => setLocal(() => addDraft(s)),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Expanded(
                    child: draftItems.isEmpty
                        ? const Center(
                            child: Text(
                              'ઉપરથી Stock item પસંદ કરો અથવા "Manual" બટન દબાવો.',
                              style: TextStyle(color: kInkMuted),
                              textAlign: TextAlign.center,
                            ),
                          )
                        : ListView.builder(
                            itemCount: draftItems.length,
                            itemBuilder: (_, idx) {
                              final it = draftItems[idx];
                              final stockObj = d.stock.firstWhere(
                                (s) => s['id'] == it['itemId'],
                                orElse: () => const {'qty': 0},
                              );
                              final avail =
                                  (stockObj['qty'] as num?)?.toInt() ?? 0;
                              return _DraftItemTile(
                                key: ValueKey('draft_${it['itemId']}_$partyId'),
                                item: it,
                                availableStock: avail,
                                onChanged: () => setLocal(() {}),
                                onRemove: () =>
                                    setLocal(() => draftItems.removeAt(idx)),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.only(top: 8),
                    decoration: const BoxDecoration(
                      color: kSurfaceWhite,
                      border: Border(top: BorderSide(color: kSkyBorder)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: dateCtrl,
                                style: const TextStyle(fontSize: 12.5),
                                decoration: const InputDecoration(
                                    labelText: 'Date', isDense: true),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: TextField(
                                controller: discCtrl,
                                keyboardType: TextInputType.number,
                                style: const TextStyle(fontSize: 12.5),
                                decoration: const InputDecoration(
                                    labelText: 'Disc', isDense: true),
                                onChanged: (_) => setLocal(() {}),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: TextField(
                                controller: transCtrl,
                                keyboardType: TextInputType.number,
                                style: const TextStyle(fontSize: 12.5),
                                decoration: const InputDecoration(
                                    labelText: 'LR/Trn', isDense: true),
                                onChanged: (_) => setLocal(() {}),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Bill: ${fmtINR(billTotal)}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            Text('Net Payable: ${fmtINR(netPayable)}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: kSkyDark)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: draftItems.isEmpty
                                    ? null
                                    : () async {
                                        final quote = {
                                          ...buildDraftInvoice(),
                                          'id':
                                              'q_${DateTime.now().millisecondsSinceEpoch}',
                                          'status': 'quotation',
                                        };
                                        await _save(d.copyWith(
                                          quotations: [quote, ...d.quotations],
                                        ));
                                        if (context.mounted) {
                                          Navigator.pop(context);
                                        }
                                      },
                                child: const Text('Draft'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: kSkyPrimary,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: (draftItems.isEmpty || _saving)
                                    ? null
                                    : () async {
                                        final cleanItems = draftItems
                                            .where((it) =>
                                                ((it['qty'] as num?)?.toInt() ??
                                                    0) >
                                                0)
                                            .toList();
                                        if (cleanItems.isEmpty) {
                                          ScaffoldMessenger.of(ctx)
                                              .showSnackBar(
                                            const SnackBar(
                                                content: Text(
                                                    'Enter qty > 0 for at least one item.')),
                                          );
                                          return;
                                        }

                                        final cleanSum = cleanItems.fold<double>(
                                            0,
                                            (s, e) =>
                                                s +
                                                ((e['amount'] as num?)
                                                        ?.toDouble() ??
                                                    0));
                                        final cleanBefore =
                                            (cleanSum - discount + transport)
                                                .clamp(0.0, double.infinity);
                                        final cleanTotal =
                                            cleanBefore.roundToDouble();
                                        final cleanRound =
                                            cleanTotal - cleanBefore;

                                        final billNo =
                                            'SPT-${d.nextInvoiceSeq.toString().padLeft(4, '0')}';
                                        final inv = <String, dynamic>{
                                          'id':
                                              'inv_${DateTime.now().millisecondsSinceEpoch}',
                                          'status': 'active',
                                          'billNo': billNo,
                                          'biltyNo': biltyCtrl.text.trim(),
                                          'partyId': partyId,
                                          'partyName':
                                              partyObj['name'].toString(),
                                          'partyPhone':
                                              partyObj['phone']?.toString() ??
                                                  '',
                                          'date': billDate,
                                          'items': cleanItems,
                                          'discount': discount,
                                          'transport': transport,
                                          'roundOff': cleanRound,
                                          'grandTotal': cleanTotal,
                                          'previousBalance': prevBalance,
                                          'netPayable': cleanTotal + prevBalance,
                                        };

                                        final updatedStock = d.stock.map((s) {
                                          final sold = cleanItems.firstWhere(
                                            (e) =>
                                                e['manual'] != true &&
                                                e['itemId'] == s['id'],
                                            orElse: () => const {},
                                          );
                                          if (sold.isEmpty) return s;
                                          final cur =
                                              (s['qty'] as num?)?.toInt() ?? 0;
                                          final used =
                                              (sold['qty'] as num?)?.toInt() ??
                                                  0;
                                          return {
                                            ...s,
                                            'qty': (cur - used).clamp(0, 999999)
                                          };
                                        }).toList();

                                        final updatedRates =
                                            Map<String, JsonMap>.from(
                                                d.partyLastRates);
                                        for (final it in cleanItems) {
                                          if (it['manual'] == true) continue;
                                          updatedRates[
                                                  '${partyId}_${it['itemId']}'] =
                                              {'rate': it['rate']};
                                        }

                                        await _save(d.copyWith(
                                          stock: updatedStock,
                                          invoices: [inv, ...d.invoices],
                                          partyLastRates: updatedRates,
                                          nextInvoiceSeq: d.nextInvoiceSeq + 1,
                                        ));
                                        if (context.mounted) {
                                          Navigator.pop(context);
                                          await openInvoicePreviewDialog(
                                              context, inv);
                                        }
                                      },
                                icon: const Icon(Icons.print_rounded),
                                label: const Text('Save & Print 2× A5'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showClosingSheet(BuildContext context, BusinessData d) {
    final now = DateTime.now();
    final today = DateFormat('yyyy-MM-dd').format(now);
    final mKey = d.currentMonthKey;
    final todaySales = d.invoices
        .where((i) => !BusinessData.isCancelled(i) && i['date'] == today)
        .fold<double>(
            0, (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));
    final todayPaid = d.payments
        .where((p) => p['date'] == today)
        .fold<double>(0, (s, p) => s + ((p['amount'] as num?)?.toDouble() ?? 0));

    final monthBills = d.invoices
        .where((i) => (i['date']?.toString() ?? '').startsWith(mKey))
        .toList();
    final monthCancelled =
        monthBills.where((i) => BusinessData.isCancelled(i)).length;

    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Daily Closing - $today',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
                'Sales: ${fmtINR(todaySales)} | Collections: ${fmtINR(todayPaid)}'),
            Text(
                'GST-Free Monthly Note ($mKey): ${monthBills.length} bills ($monthCancelled cancelled) | Net ${fmtINR(d.monthSales(mKey))}'),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => NotificationService.instance.showTestNow(
                todaySales: todaySales,
                todayCollection: todayPaid,
              ),
              icon: const Icon(Icons.notifications_active),
              label: const Text('Test 12:00 AM Notification'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kSkyPrimary),
              onPressed: () async {
                final doc = pw.Document();
                doc.addPage(
                  pw.Page(
                    build: (_) => pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('$kFirmName - GST-Free Summary ($mKey)',
                            style: pw.TextStyle(
                                fontSize: 18, fontWeight: pw.FontWeight.bold)),
                        pw.Text('Today Sales: ${fmtPdfRs(todaySales)}'),
                        pw.Text('Today Collections: ${fmtPdfRs(todayPaid)}'),
                        pw.Text(
                            'Month Bills: ${monthBills.length} (Cancelled: $monthCancelled)'),
                        pw.Text(
                            'Month Net Sales: ${fmtPdfRs(d.monthSales(mKey))}'),
                        pw.Text(
                            'Month Collected: ${fmtPdfRs(d.monthCollected(mKey))}'),
                      ],
                    ),
                  ),
                );
                await Printing.layoutPdf(onLayout: (_) async => doc.save());
              },
              icon: const Icon(Icons.print),
              label: const Text('Print Summary Report'),
            ),
          ],
        ),
      ),
    );
  }
}

class DashboardTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  final Future<void> Function(JsonMap, String) onCancelInvoice;
  final Future<void> Function(JsonMap) onEditInvoice;
  final VoidCallback onOpenNewBill;
  final VoidCallback onOpenClosing;
  final ValueChanged<int> onGoTab;
  const DashboardTab({
    super.key,
    required this.data,
    required this.onSave,
    required this.onCancelInvoice,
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

  Widget _kpiCard(String title, String value, String sub, Color accent,
      {VoidCallback? onTap}) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Card(
          margin: EdgeInsets.zero,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [kSurfaceWhite, kSkyLight, kSkyTint],
              ),
            ),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontSize: 12, color: kInkMuted)),
                const SizedBox(height: 4),
                Text(value,
                    style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: accent)),
                const SizedBox(height: 2),
                Text(sub,
                    style: const TextStyle(fontSize: 11, color: kInkMuted)),
              ],
            ),
          ),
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
        0, (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 96),
      children: [
        if (overdue.isNotEmpty)
          Card(
            color: const Color(0xFFFEF2F2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFFECACA)),
            ),
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              dense: true,
              leading:
                  const Icon(Icons.warning_amber_rounded, color: Colors.red),
              title: Text('${overdue.length} Bill(s) Overdue 21+ Days',
                  style: const TextStyle(color: Color(0xFF991B1B))),
              trailing: const Icon(Icons.arrow_forward_ios,
                  size: 14, color: Color(0xFF991B1B)),
              onTap: () => widget.onGoTab(3),
            ),
          ),
        Row(
          children: [
            _kpiCard('Pending Receivable', fmtINR(totalPending), 'Tap to collect',
                kSkyDark,
                onTap: () => widget.onGoTab(3)),
            const SizedBox(width: 8),
            _kpiCard('Today Sales', fmtINR(todaySales),
                '${todayBills.length} bill(s)', kSkyPrimary),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _kpiCard('Month Net ($mKey)', fmtINR(salesDone),
                'MoM ${diffPct >= 0 ? '+' : ''}${diffPct.toStringAsFixed(0)}%',
                const Color(0xFF0F766E)),
            const SizedBox(width: 8),
            _kpiCard('Stock Value', fmtINR(stockValue), '$lowCount low stock',
                lowCount > 0 ? const Color(0xFFB45309) : kInkDark,
                onTap: () => widget.onGoTab(1)),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ActionChip(
                backgroundColor: kSkyTint,
                side: const BorderSide(color: kSkyBorder),
                avatar: const Icon(Icons.add_box_outlined,
                    size: 18, color: kSkyDark),
                label:
                    const Text('New Bill', style: TextStyle(color: kSkyDark)),
                onPressed: widget.onOpenNewBill,
              ),
              const SizedBox(width: 6),
              ActionChip(
                backgroundColor: kSurfaceWhite,
                side: const BorderSide(color: kSkyBorder),
                avatar: const Icon(Icons.payments_outlined,
                    size: 18, color: kSkyDark),
                label: const Text('Collect'),
                onPressed: () => widget.onGoTab(3),
              ),
              const SizedBox(width: 6),
              ActionChip(
                backgroundColor: kSurfaceWhite,
                side: const BorderSide(color: kSkyBorder),
                avatar: const Icon(Icons.inventory_2_outlined,
                    size: 18, color: kSkyDark),
                label: Text('Low Stock ($lowCount)'),
                onPressed: () => widget.onGoTab(1),
              ),
              const SizedBox(width: 6),
              ActionChip(
                backgroundColor: kSurfaceWhite,
                side: const BorderSide(color: kSkyBorder),
                avatar: const Icon(Icons.nights_stay_outlined,
                    size: 18, color: kSkyDark),
                label: const Text('Closing'),
                onPressed: widget.onOpenClosing,
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              ListTile(
                dense: true,
                title: const Text('Targets & MoM Analytics',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                    'Sales ${(salesTarget == 0 ? 0 : (salesDone / salesTarget * 100)).clamp(0, 999).toStringAsFixed(0)}% | Collected ${(colTarget == 0 ? 0 : (colDone / colTarget * 100)).clamp(0, 999).toStringAsFixed(0)}%'),
                trailing: Icon(
                    _showAnalytics ? Icons.expand_less : Icons.expand_more,
                    color: kSkyDark),
                onTap: () => setState(() => _showAnalytics = !_showAnalytics),
              ),
              if (_showAnalytics)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _BarRow(
                          label: 'Sales vs Target',
                          value: salesDone,
                          max: salesTarget,
                          color: kSkyPrimary),
                      const SizedBox(height: 6),
                      _BarRow(
                          label: 'Collection vs Target',
                          value: colDone,
                          max: colTarget,
                          color: const Color(0xFF0EA5E9)),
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
                  firstDate: DateTime(2025, 1, 1),
                  lastDate: DateTime(2028, 12, 31),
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
          onSelectionChanged: (v) => setState(() => _statusFilter = v.first),
          segments: const [
            ButtonSegment(value: 'all', label: Text('All')),
            ButtonSegment(value: 'active', label: Text('Active')),
            ButtonSegment(value: 'cancelled', label: Text('Cancelled')),
          ],
        ),
        const SizedBox(height: 6),
        ...filteredBills.take(30).map((inv) {
          final cancelled = BusinessData.isCancelled(inv);
          return Card(
            margin: const EdgeInsets.symmetric(vertical: 3),
            child: ListTile(
              dense: true,
              title: Text(
                '${inv['billNo']} · ${inv['partyName']}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  decoration: cancelled ? TextDecoration.lineThrough : null,
                ),
              ),
              subtitle: Text(
                  '${inv['date']} | ${fmtINR((inv['grandTotal'] as num?) ?? 0)}${cancelled ? ' · CANCELLED' : ''}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!cancelled)
                    IconButton(
                      icon: const Icon(Icons.edit_outlined,
                          size: 19, color: kInkMuted),
                      onPressed: () => widget.onEditInvoice(inv),
                    ),
                  const Icon(Icons.print_outlined, color: kSkyDark, size: 20),
                ],
              ),
              onTap: () => openInvoicePreviewDialog(context, inv),
              onLongPress: cancelled
                  ? null
                  : () async {
                      final reasonCtrl =
                          TextEditingController(text: 'Cancelled by user');
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: Text('Cancel ${inv['billNo']}?'),
                          content: TextField(
                            controller: reasonCtrl,
                            decoration: const InputDecoration(
                                labelText: 'Cancellation Reason'),
                          ),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: const Text('Keep')),
                            FilledButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text('Cancel Bill')),
                          ],
                        ),
                      );
                      if (ok == true) {
                        await widget.onCancelInvoice(
                            inv, reasonCtrl.text.trim());
                      }
                    },
            ),
          );
        }),
      ],
    );
  }

  Future<void> _editTargets(
      BuildContext context, String mKey, double sCur, double cCur) async {
    final sCtrl = TextEditingController(text: sCur.toInt().toString());
    final cCtrl = TextEditingController(text: cCur.toInt().toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Edit Targets ($mKey)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: sCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Sales Target')),
            TextField(
                controller: cCtrl,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Collection Target')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save')),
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
  const _BarRow(
      {required this.label,
      required this.value,
      required this.max,
      required this.color});

  @override
  Widget build(BuildContext context) {
    final ratio = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(label), Text(fmtINR(value))],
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
      if (q.isNotEmpty && !name.contains(q)) return false;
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
              labelText: 'Search Stock Item by Name',
              prefixIcon: Icon(Icons.search),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          child: Wrap(
            spacing: 6,
            children: kFixedCategories
                .map((c) => Chip(
                      backgroundColor: kSkyTint,
                      side: const BorderSide(color: kSkyBorder),
                      label: Text('$c: ${fmtINR(catValue[c] ?? 0)}'),
                    ))
                .toList(),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              if (lowStockItems.isNotEmpty)
                ActionChip(
                  avatar: const Icon(Icons.playlist_add_check,
                      size: 18, color: kSkyDark),
                  label: Text('Reorder (${lowStockItems.length})'),
                  onPressed: () => showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Low-Stock Reorder Suggestions'),
                      content: Text(lowStockItems.map((e) {
                        final cur = (e['qty'] as num?)?.toInt() ?? 0;
                        final suggest = math.max(5, 10 - cur);
                        return '${e['name']} (Qty: $cur -> Order ~$suggest)';
                      }).join('\n')),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('OK')),
                      ],
                    ),
                  ),
                ),
              const SizedBox(width: 6),
              ActionChip(
                avatar: const Icon(Icons.hourglass_empty,
                    size: 18, color: kSkyDark),
                label: Text('Dead 60d (${deadStockItems.length})'),
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Dead Stock (60d Zero Sales)'),
                    content: Text(deadStockItems.isEmpty
                        ? 'None'
                        : deadStockItems.map((e) => '${e['name']}').join('\n')),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('OK')),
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
                icon: const Icon(Icons.picture_as_pdf, color: kSkyDark),
                onPressed: () async {
                  final bytes = await buildStockPdfBytes(filtered, _category);
                  await Printing.sharePdf(
                      bytes: bytes, filename: 'stock_${_category}.pdf');
                },
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                style: IconButton.styleFrom(backgroundColor: kSkyTint),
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
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: filtered.length,
            itemBuilder: (_, i) {
              final s = filtered[i];
              final qty = (s['qty'] as num?)?.toInt() ?? 0;
              final isLow = qty <= kLowStockThreshold;
              final sold = soldMap[s['id']?.toString() ?? ''] ?? 0;
              return Card(
                color: isLow ? const Color(0xFFFEF2F2) : kSurfaceWhite,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: isLow ? const Color(0xFFFECACA) : kSkyBorder,
                  ),
                ),
                child: ListTile(
                  title: Text('${s['name']}'),
                  subtitle: Text(
                      '${s['category']} | Qty: $qty | 30d: $sold | HSN: ${s['hsn'] ?? '-'}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(fmtINR((s['rate'] as num?) ?? 0),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, color: kSkyDark)),
                      IconButton(
                        icon: const Icon(Icons.tune, color: kSkyDark),
                        onPressed: () => _adjustStockDialog(context, s),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.redAccent),
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (_) => AlertDialog(
                              title: Text('Delete ${s['name']}?'),
                              content: const Text('You can Undo right after.'),
                              actions: [
                                TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: const Text('Cancel')),
                                FilledButton(
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    child: const Text('Delete')),
                              ],
                            ),
                          );
                          if (ok != true) return;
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
                  onTap: () => _editStockDialog(context, s),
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
    final ok = await showDialog<bool>(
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
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(labelText: 'Reason'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Apply')),
        ],
      ),
    );
    if (ok != true) return;
    final delta = int.tryParse(deltaCtrl.text.trim()) ?? 0;
    final cur = (item['qty'] as num?)?.toInt() ?? 0;
    final nextStock = widget.data.stock.map((s) {
      if (s['id'] != item['id']) return s;
      return {...s, 'qty': (cur + delta).clamp(0, 999999)};
    }).toList();
    final log = [
      {
        'id': 'adj_${DateTime.now().millisecondsSinceEpoch}',
        'itemId': item['id'],
        'name': item['name'],
        'delta': delta,
        'reason': reasonCtrl.text.trim(),
        'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
      },
      ...widget.data.stockAdjustments,
    ];
    await widget.onSave(
        widget.data.copyWith(stock: nextStock, stockAdjustments: log));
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

    final ok = await showDialog<bool>(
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
                    decoration: const InputDecoration(labelText: 'Item Name')),
                TextField(
                    controller: hsnCtrl,
                    decoration:
                        const InputDecoration(labelText: 'HSN / Part Code')),
                DropdownButtonFormField<String>(
                  value: cat,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: kFixedCategories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setLocal(() => cat = v ?? cat),
                ),
                TextField(
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Qty')),
                TextField(
                    controller: costCtrl,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Purchase Cost')),
                TextField(
                    controller: rateCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Sell Rate')),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;

    final nextItem = <String, dynamic>{
      'id': existing?['id'] ?? 'item_${DateTime.now().millisecondsSinceEpoch}',
      'name': nameCtrl.text.trim(),
      'hsn': hsnCtrl.text.trim(),
      'category': cat,
      'qty': int.tryParse(qtyCtrl.text.trim()) ?? 0,
      'cost': double.tryParse(costCtrl.text.trim()) ?? 0,
      'rate': double.tryParse(rateCtrl.text.trim()) ?? 0,
    };

    final list = List<JsonMap>.from(widget.data.stock);
    final idx = list.indexWhere((e) => e['id'] == nextItem['id']);
    if (idx >= 0) {
      list[idx] = nextItem;
    } else {
      list.add(nextItem);
    }
    await widget.onSave(widget.data.copyWith(stock: list));
  }
}

class FoldersTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  final Future<void> Function(JsonMap, String) onCancelInvoice;
  final void Function(String, BusinessData) onUndo;
  const FoldersTab({
    super.key,
    required this.data,
    required this.onSave,
    required this.onCancelInvoice,
    required this.onUndo,
  });

  @override
  State<FoldersTab> createState() => _FoldersTabState();
}

class _FoldersTabState extends State<FoldersTab> {
  String _query = '';
  bool _fyOnly = true;

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final parties = widget.data.parties.where((p) {
      final name = p['name']?.toString().toLowerCase() ?? '';
      final matchParty = q.isEmpty || name.contains(q);
      final matchBilty = q.isNotEmpty &&
          widget.data.invoices.any((inv) =>
              inv['partyId'] == p['id'] &&
              (inv['biltyNo']?.toString().toLowerCase() ?? '').contains(q));
      return matchParty || matchBilty;
    }).toList();

    final fyStart = DateTime(2026, 4, 1);
    final fyEnd = DateTime(2027, 3, 31);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search Party Folder or Bilty / LR No.',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                style: IconButton.styleFrom(backgroundColor: kSkyTint),
                icon: const Icon(Icons.person_add, color: kSkyDark),
                onPressed: () => _partyDialog(context, null),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              FilterChip(
                selectedColor: kSkyTint,
                checkmarkColor: kSkyDark,
                label: const Text('FY 2026-27 PDF Filter'),
                selected: _fyOnly,
                onSelected: (v) => setState(() => _fyOnly = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
            itemCount: parties.length,
            itemBuilder: (_, i) {
              final p = parties[i];
              final id = p['id'].toString();
              final bills = widget.data.invoices
                  .where((inv) => inv['partyId'] == id)
                  .toList()
                ..sort((a, b) => (b['date']?.toString() ?? '')
                    .compareTo(a['date']?.toString() ?? ''));
              final pays = widget.data.payments
                  .where((pay) => pay['partyId'] == id)
                  .toList();
              final returns = widget.data.creditNotes
                  .where((cn) => cn['partyId'] == id)
                  .toList();
              final bal = widget.data.partyBalance(id);
              final avgDays = widget.data.avgCollectionDays(id);
              final settled = bal <= 0;

              return Card(
                margin: const EdgeInsets.symmetric(vertical: 5),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _openPartyLedgerSheet(
                      context, p, bills, pays, returns, bal),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 8, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.folder_rounded,
                                color: kSkyPrimary, size: 22),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                p['name'].toString(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: kInkDark,
                                ),
                              ),
                            ),
                            if (settled) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFECFDF5),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                      color: const Color(0xFFA7F3D0)),
                                ),
                                child: const Text(
                                  'Settled',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF047857),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${bills.length} Bills | Avg ${avgDays.toStringAsFixed(0)}d | Bal: ${fmtINR(bal)}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: kInkMuted,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Edit Party',
                              icon: const Icon(Icons.edit_outlined,
                                  size: 20, color: kSkyDark),
                              onPressed: () => _partyDialog(context, p),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Credit Note',
                              icon: const Icon(
                                  Icons.assignment_return_outlined,
                                  size: 20,
                                  color: kInkMuted),
                              onPressed: () => _creditNoteDialog(context, p),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Ledger PDF',
                              icon: const Icon(Icons.picture_as_pdf,
                                  size: 20, color: kSkyPrimary),
                              onPressed: () async {
                                final bytes = await buildPartyLedgerPdfBytes(
                                  p,
                                  bills,
                                  pays,
                                  returns,
                                  bal,
                                  rangeLabel: _fyOnly
                                      ? 'FY 2026-27 (01-04-2026 to 31-03-2027)'
                                      : 'All Dates',
                                  startDate: _fyOnly ? fyStart : null,
                                  endDate: _fyOnly ? fyEnd : null,
                                );
                                await Printing.sharePdf(
                                    bytes: bytes,
                                    filename: '${p['name']}_ledger.pdf');
                              },
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Remove Party',
                              icon: const Icon(Icons.delete_outline,
                                  size: 20, color: Colors.redAccent),
                              onPressed: () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (_) => AlertDialog(
                                    title: Text('Remove ${p['name']}?'),
                                    content: const Text(
                                        'You can Undo right after.'),
                                    actions: [
                                      TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context, false),
                                          child: const Text('Cancel')),
                                      FilledButton(
                                          onPressed: () =>
                                              Navigator.pop(context, true),
                                          child: const Text('Remove')),
                                    ],
                                  ),
                                );
                                if (ok != true) return;
                                final prev = widget.data;
                                final next = widget.data.parties
                                    .where((e) => e['id'] != id)
                                    .toList();
                                await widget.onSave(
                                    widget.data.copyWith(parties: next));
                                widget.onUndo('${p['name']}', prev);
                              },
                            ),
                          ],
                        ),
                      ],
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

  Future<void> _creditNoteDialog(BuildContext context, JsonMap party) async {
    final amtCtrl = TextEditingController();
    final reasonCtrl = TextEditingController(text: 'Sales Return');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Credit Note - ${party['name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Return Amount')),
            TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(labelText: 'Reason')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save')),
        ],
      ),
    );
    final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
    if (ok != true || amt <= 0) return;
    final list = List<JsonMap>.from(widget.data.creditNotes)
      ..insert(0, {
        'id': 'cn_${DateTime.now().millisecondsSinceEpoch}',
        'partyId': party['id'].toString(),
        'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
        'amount': amt,
        'reason': reasonCtrl.text.trim(),
      });
    await widget.onSave(widget.data.copyWith(creditNotes: list));
  }

  void _openPartyLedgerSheet(
    BuildContext context,
    JsonMap party,
    List<JsonMap> bills,
    List<JsonMap> pays,
    List<JsonMap> returns,
    double bal,
  ) {
    final phone =
        (party['phone']?.toString() ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    final reminderText =
        'Dear ${party['name']}, your pending balance at $kFirmName is ${fmtINR(bal)} (21-day terms). Contact: $kFirmPhones.';
    final waUrl = phone.isEmpty
        ? 'https://wa.me/?text=${Uri.encodeComponent(reminderText)}'
        : 'https://wa.me/91$phone?text=${Uri.encodeComponent(reminderText)}';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        builder: (_, ctrl) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${party['name']} Ledger',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold)),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chat_outlined,
                            color: Color(0xFF059669)),
                        onPressed: () => showDialog(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('WhatsApp Reminder'),
                            content: SelectableText('$waUrl\n\n$reminderText'),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('Close')),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.share, color: kSkyDark),
                        onPressed: () async {
                          final bytes = await buildPartyLedgerPdfBytes(
                              party, bills, pays, returns, bal);
                          await Printing.sharePdf(
                              bytes: bytes,
                              filename: '${party['name']}_ledger.pdf');
                        },
                      ),
                    ],
                  ),
                ],
              ),
              Text('Balance: ${fmtINR(bal)}',
                  style: const TextStyle(
                      color: kSkyDark, fontWeight: FontWeight.w700)),
              const Divider(),
              Expanded(
                child: ListView(
                  controller: ctrl,
                  children: [
                    ...bills.map((inv) {
                      final cancelled = BusinessData.isCancelled(inv);
                      return ListTile(
                        title: Text(
                          '${inv['billNo']} (${inv['date']})${cancelled ? ' [CANCELLED]' : ''}',
                          style: TextStyle(
                              decoration: cancelled
                                  ? TextDecoration.lineThrough
                                  : null),
                        ),
                        subtitle: Text(
                            'LR: ${inv['biltyNo'] ?? '-'} | ${fmtINR((inv['grandTotal'] as num?) ?? 0)}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.preview_rounded,
                                  color: kSkyDark),
                              onPressed: () =>
                                  openInvoicePreviewDialog(context, inv),
                            ),
                            if (!cancelled)
                              IconButton(
                                icon: const Icon(Icons.block,
                                    color: Colors.redAccent),
                                onPressed: () async {
                                  await widget.onCancelInvoice(
                                      inv, 'Cancelled from ledger');
                                  if (context.mounted) Navigator.pop(context);
                                },
                              ),
                          ],
                        ),
                      );
                    }),
                    ...returns.map((cn) => ListTile(
                          leading: const Icon(Icons.assignment_return,
                              color: kSkyPrimary),
                          title: Text(
                              'Credit Note - ${fmtINR((cn['amount'] as num?) ?? 0)}'),
                          subtitle:
                              Text('${cn['date']} | ${cn['reason'] ?? ''}'),
                        )),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _partyDialog(BuildContext context, JsonMap? existing) async {
    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final phoneCtrl =
        TextEditingController(text: existing?['phone']?.toString() ?? '');
    final openCtrl = TextEditingController(
        text: (existing?['openingBalance'] ?? 0).toString());

    String cleanPhone(String raw) {
      var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.startsWith('91') && digits.length > 10) {
        digits = digits.substring(digits.length - 10);
      }
      return digits;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Add Party' : 'Edit Party'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Party Name')),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.text,
                    enableInteractiveSelection: true,
                    decoration: const InputDecoration(labelText: 'Phone'),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filledTonal(
                  tooltip: 'Paste & Clean Digits',
                  icon: const Icon(Icons.content_paste_go_rounded),
                  onPressed: () async {
                    final clip = await Clipboard.getData(Clipboard.kTextPlain);
                    final source = (clip?.text?.trim().isNotEmpty ?? false)
                        ? clip!.text!
                        : phoneCtrl.text;
                    phoneCtrl.text = cleanPhone(source);
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
                controller: openCtrl,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Opening Balance')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;

    final nextParty = <String, dynamic>{
      'id': existing?['id'] ?? 'p_${DateTime.now().millisecondsSinceEpoch}',
      'name': nameCtrl.text.trim(),
      'phone': cleanPhone(phoneCtrl.text),
      'openingBalance': double.tryParse(openCtrl.text.trim()) ?? 0,
    };

    final list = List<JsonMap>.from(widget.data.parties);
    final idx = list.indexWhere((e) => e['id'] == nextParty['id']);
    if (idx >= 0) {
      list[idx] = nextParty;
    } else {
      list.add(nextParty);
    }
    await widget.onSave(widget.data.copyWith(parties: list));
  }
}

class PaymentsTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  const PaymentsTab({super.key, required this.data, required this.onSave});

  @override
  State<PaymentsTab> createState() => _PaymentsTabState();
}

class _PaymentsTabState extends State<PaymentsTab> {
  String _query = '';
  bool _pendingOnly = true;

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final rows = widget.data.parties
        .map((p) => (
              party: p,
              balance: widget.data.partyBalance(p['id'].toString()),
            ))
        .where((r) {
      final name = r.party['name']?.toString().toLowerCase() ?? '';
      if (q.isNotEmpty && !name.contains(q)) return false;
      if (_pendingOnly && r.balance <= 0) return false;
      return true;
    }).toList()
      ..sort((a, b) => b.balance.compareTo(a.balance));

    final totalPending = rows.fold<double>(
        0, (s, r) => s + (r.balance > 0 ? r.balance : 0));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: TextField(
            decoration: const InputDecoration(
              labelText: 'Search Party to Check Balance or Collect',
              prefixIcon: Icon(Icons.search),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Pending: ${fmtINR(totalPending)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: kSkyDark)),
              FilterChip(
                selectedColor: kSkyTint,
                checkmarkColor: kSkyDark,
                label: const Text('Pending Only'),
                selected: _pendingOnly,
                onSelected: (v) => setState(() => _pendingOnly = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
            children: [
              ...rows.map((r) => Card(
                    child: ListTile(
                      title: Text(r.party['name'].toString()),
                      subtitle: Text('Pending Balance: ${fmtINR(r.balance)}'),
                      trailing: FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          backgroundColor: kSkyTint,
                          foregroundColor: kSkyDark,
                        ),
                        onPressed: () => _collectDialog(context, r.party),
                        child: const Text('Collect'),
                      ),
                    ),
                  )),
              if (widget.data.payments.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text('Payment History (Edit / Undo)',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ...widget.data.payments.take(20).map((pay) {
                  final partyName = widget.data.parties
                      .firstWhere((e) => e['id'] == pay['partyId'],
                          orElse: () => const {'name': 'Party'})['name']
                      .toString();
                  return Card(
                    child: ListTile(
                      title: Text(
                          '$partyName - ${fmtINR((pay['amount'] as num?) ?? 0)}'),
                      subtitle: Text(
                          '${pay['date']} | ${pay['note'] ?? ''} ${pay['allocNote'] ?? ''}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined,
                                color: kSkyDark),
                            onPressed: () => _editPaymentDialog(context, pay),
                          ),
                          IconButton(
                            icon: const Icon(Icons.undo, color: kSkyPrimary),
                            onPressed: () async {
                              final next = widget.data.payments
                                  .where((e) => e['id'] != pay['id'])
                                  .toList();
                              await widget.onSave(
                                  widget.data.copyWith(payments: next));
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _editPaymentDialog(BuildContext context, JsonMap pay) async {
    final amtCtrl =
        TextEditingController(text: (pay['amount'] ?? 0).toString());
    final noteCtrl = TextEditingController(text: pay['note']?.toString() ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Amount')),
            TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Mode / Note')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Update')),
        ],
      ),
    );
    final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
    if (ok != true || amt <= 0) return;
    final list = widget.data.payments.map((e) {
      if (e['id'] != pay['id']) return e;
      return {...e, 'amount': amt, 'note': noteCtrl.text.trim()};
    }).toList();
    await widget.onSave(widget.data.copyWith(payments: list));
  }

  Future<void> _collectDialog(BuildContext context, JsonMap party) async {
    final pId = party['id'].toString();
    final partyBills = widget.data.invoices
        .where((i) => !BusinessData.isCancelled(i) && i['partyId'] == pId)
        .toList();
    String allocBill =
        partyBills.isEmpty ? 'General' : partyBills.first['billNo'].toString();

    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController(text: 'Cash / UPI');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Collect - ${party['name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: amtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount')),
              TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'Mode / Note')),
              if (partyBills.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: allocBill,
                  decoration:
                      const InputDecoration(labelText: 'Allocate Against Bill'),
                  items: [
                    const DropdownMenuItem(
                        value: 'General', child: Text('General Account')),
                    ...partyBills.map((b) => DropdownMenuItem(
                          value: b['billNo'].toString(),
                          child: Text('${b['billNo']} (${b['date']})'),
                        )),
                  ],
                  onChanged: (v) => setLocal(() => allocBill = v ?? 'General'),
                ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Save')),
          ],
        ),
      ),
    );
    final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
    if (ok != true || amt <= 0) return;
    final list = List<JsonMap>.from(widget.data.payments)
      ..insert(0, {
        'id': 'pay_${DateTime.now().millisecondsSinceEpoch}',
        'partyId': pId,
        'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
        'amount': amt,
        'note': noteCtrl.text.trim(),
        'allocNote': allocBill == 'General' ? '' : '(For $allocBill)',
      });
    await widget.onSave(widget.data.copyWith(payments: list));
  }
}
