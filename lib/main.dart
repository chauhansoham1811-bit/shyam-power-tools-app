import 'dart:math' as math;
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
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

String fmtINR(num value) => _inrFmt.format(value);

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const int _midnightId = 1200;
  static const String _channelId = 'spt_daily_closing';
  static const String _channelName = 'Shyam Power Tools Daily Closing';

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
    final body =
        'વેચાણ: ${fmtINR(todaySales)} · જમા: ${fmtINR(todayCollection)}';
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: 'રોજ રાતે 12 વાગ્યાનો હિસાબ',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
      ),
    );
    await _plugin.zonedSchedule(
      _midnightId,
      'Shyam Power Tools · 12:00 AM Closing',
      body,
      _nextMidnightIst(),
      details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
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
      'Test · 12:00 AM Closing',
      'વેચાણ: ${fmtINR(todaySales)} · જમા: ${fmtINR(todayCollection)}',
      details,
    );
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: kFirebaseOptions);
  await NotificationService.instance.init();
  runApp(const ShyamPowerToolsApp());
}

class ShyamPowerToolsApp extends StatelessWidget {
  const ShyamPowerToolsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kFirmName,
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFD97706),
          brightness: Brightness.dark,
          primary: const Color(0xFFF59E0B),
          secondary: const Color(0xFF38BDF8),
        ),
        scaffoldBackgroundColor: const Color(0xFF070B12),
        cardTheme: CardTheme(
          elevation: 0,
          color: const Color(0xFF111827),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFF1F2937)),
          ),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

/// Heavy motion primitives (staggered spring/elastic entrance, glow pulse, animated bar)
class HeavyMotionCard extends StatefulWidget {
  final Widget child;
  final int index;
  final Color? glowColor;

  const HeavyMotionCard({
    super.key,
    required this.child,
    this.index = 0,
    this.glowColor,
  });

  @override
  State<HeavyMotionCard> createState() => _HeavyMotionCardState();
}

class _HeavyMotionCardState extends State<HeavyMotionCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _curve;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (520 + widget.index * 70).clamp(520, 1100)),
    );
    _curve = CurvedAnimation(parent: _ctrl, curve: Curves.elasticOut);
    Future.delayed(Duration(milliseconds: (widget.index * 45).clamp(0, 350)), () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) {
        final t = _curve.value;
        final op = _ctrl.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: op,
          child: Transform.translate(
            offset: Offset(0, (1 - op) * 32),
            child: Transform.scale(
              scale: (0.88 + 0.12 * t).clamp(0.75, 1.15),
              child: Container(
                decoration: widget.glowColor == null
                    ? null
                    : BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: widget.glowColor!.withOpacity(0.22 * op),
                            blurRadius: 24,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                child: child,
              ),
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

class PulseGlowBadge extends StatefulWidget {
  final Widget child;
  const PulseGlowBadge({super.key, required this.child});

  @override
  State<PulseGlowBadge> createState() => _PulseGlowBadgeState();
}

class _PulseGlowBadgeState extends State<PulseGlowBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final wave = math.sin(_ctrl.value * math.pi);
        return Transform.scale(
          scale: 0.98 + 0.04 * wave,
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class AnimatedTargetBar extends StatelessWidget {
  final String label;
  final double done;
  final double target;
  final Color color;

  const AnimatedTargetBar({
    super.key,
    required this.label,
    required this.done,
    required this.target,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = target <= 0 ? 0.0 : (done / target).clamp(0.0, 1.0);
    final left = (target - done).clamp(0.0, double.infinity);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('$label Left: ${fmtINR(left)}'),
            Text('${(ratio * 100).toStringAsFixed(0)}%'),
          ],
        ),
        const SizedBox(height: 6),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: ratio),
          duration: const Duration(milliseconds: 950),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: v,
              minHeight: 10,
              color: color,
              backgroundColor: const Color(0xFF1F2937),
            ),
          ),
        ),
      ],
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
  final _emailCtrl = TextEditingController(text: 'chauhansoham1811@gmail.com');
  final _passCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _signIn() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
      );
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? 'Login failed');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: HeavyMotionCard(
            glowColor: Colors.amber,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(kFirmName,
                        style: TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold)),
                    const Text('Locked Vault · Heavy Motion Dark Mode',
                        style: TextStyle(color: Colors.amber)),
                    const SizedBox(height: 16),
                    if (_error != null)
                      Text(_error!,
                          style: const TextStyle(color: Colors.redAccent)),
                    TextField(
                        controller: _emailCtrl,
                        decoration: const InputDecoration(labelText: 'Email')),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Password'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _loading ? null : _signIn,
                      child: Text(_loading ? 'Signing in...' : 'Unlock'),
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
  final List<JsonMap> payments;
  final Map<String, JsonMap> partyLastRates;
  final Map<String, JsonMap> monthlyTargets;
  final int nextInvoiceSeq;

  BusinessData({
    required this.stock,
    required this.parties,
    required this.invoices,
    required this.payments,
    required this.partyLastRates,
    required this.monthlyTargets,
    required this.nextInvoiceSeq,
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
    return BusinessData(
      stock: castList(map['stock']),
      parties: castList(map['parties']),
      invoices: castList(map['invoices']),
      payments: castList(map['payments']),
      partyLastRates: castMap(map['partyLastRates']),
      monthlyTargets: castMap(map['monthlyTargets']),
      nextInvoiceSeq: (settings['nextInvoiceSeq'] as num?)?.toInt() ?? 1,
    );
  }

  BusinessData copyWith({
    List<JsonMap>? stock,
    List<JsonMap>? parties,
    List<JsonMap>? invoices,
    List<JsonMap>? payments,
    Map<String, JsonMap>? partyLastRates,
    Map<String, JsonMap>? monthlyTargets,
    int? nextInvoiceSeq,
  }) {
    return BusinessData(
      stock: stock ?? this.stock,
      parties: parties ?? this.parties,
      invoices: invoices ?? this.invoices,
      payments: payments ?? this.payments,
      partyLastRates: partyLastRates ?? this.partyLastRates,
      monthlyTargets: monthlyTargets ?? this.monthlyTargets,
      nextInvoiceSeq: nextInvoiceSeq ?? this.nextInvoiceSeq,
    );
  }

  String get currentMonthKey => DateFormat('yyyy-MM').format(DateTime.now());

  double salesTargetForMonth(String key) =>
      (monthlyTargets[key]?['salesTarget'] as num?)?.toDouble() ?? 500000;

  double collectionTargetForMonth(String key) =>
      (monthlyTargets[key]?['collectionTarget'] as num?)?.toDouble() ?? 400000;

  double monthSales(String key) {
    double sum = 0;
    for (final inv in invoices) {
      final d = inv['date']?.toString() ?? '';
      if (d.startsWith(key)) {
        sum += (inv['grandTotal'] as num?)?.toDouble() ?? 0;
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
      if (inv['partyId'] == partyId) {
        sum += (inv['grandTotal'] as num?)?.toDouble() ?? 0;
      }
    }
    for (final pay in payments) {
      if (pay['partyId'] == partyId) {
        sum -= (pay['amount'] as num?)?.toDouble() ?? 0;
      }
    }
    return sum;
  }

  List<JsonMap> overdueInvoices21Days() {
    final now = DateTime.now();
    return invoices.where((inv) {
      final d = DateTime.tryParse(inv['date']?.toString() ?? '');
      if (d == null) return false;
      final days = now.difference(d).inDays;
      final bal = partyBalance(inv['partyId']?.toString() ?? '');
      return days >= 21 && bal > 0;
    }).toList();
  }
}

Future<Uint8List> buildInvoicePdfBytes(JsonMap inv) async {
  final doc = pw.Document();
  final items = (inv['items'] as List?) ?? const [];
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(14),
            color: PdfColors.grey900,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(kFirmName,
                    style: pw.TextStyle(
                        color: PdfColors.amber,
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold)),
                pw.Text('$kFirmAddress · $kFirmPhones',
                    style: const pw.TextStyle(
                        color: PdfColors.white, fontSize: 10)),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Text(
              'Bill: ${inv['billNo']} · Party: ${inv['partyName']} · Date: ${inv['date']}'),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: ['Item', 'Qty', 'Rate', 'Amount'],
            data: items
                .map((e) => [
                      '${e['name']}',
                      '${e['qty']}',
                      fmtINR((e['rate'] as num?) ?? 0),
                      fmtINR((e['amount'] as num?) ?? 0),
                    ])
                .toList(),
          ),
          pw.SizedBox(height: 12),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
                'Net Payable: ${fmtINR((inv['netPayable'] as num?) ?? inv['grandTotal'] ?? 0)}',
                style:
                    pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          ),
        ],
      ),
    ),
  );
  return doc.save();
}

Future<Uint8List> buildStockPdfBytes(List<JsonMap> stock) async {
  final doc = pw.Document();
  final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('$kFirmName — Stock Report ($today)',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: ['Item', 'SKU', 'Qty', 'Rate', 'Value'],
            data: stock.map((s) {
              final qty = (s['qty'] as num?)?.toInt() ?? 0;
              final rate = (s['rate'] as num?)?.toDouble() ?? 0;
              return [
                '${s['name']}',
                '${s['sku'] ?? ''}',
                '$qty',
                fmtINR(rate),
                fmtINR(qty * rate),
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
  double balance,
) async {
  final doc = pw.Document();
  final rows = <List<String>>[];
  for (final b in bills) {
    rows.add([
      '${b['date']}',
      'Bill ${b['billNo']}',
      fmtINR((b['grandTotal'] as num?) ?? 0),
      '-',
    ]);
  }
  for (final p in payments) {
    rows.add([
      '${p['date']}',
      'Payment ${p['note'] ?? ''}',
      '-',
      fmtINR((p['amount'] as num?) ?? 0),
    ]);
  }
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('$kFirmName — Party Statement',
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
          pw.Text(
              'Party: ${party['name']} · Phone: ${party['phone'] ?? ''} · Opening: ${fmtINR((party['openingBalance'] as num?) ?? 0)}'),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Particulars', 'Debit', 'Credit'],
            data: rows,
          ),
          pw.SizedBox(height: 12),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text('Closing Balance: ${fmtINR(balance)}',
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
  String? _lastScheduledDay;
  final _docRef = FirebaseFirestore.instance.doc(kDocPath);

  Future<void> _save(BusinessData d) async {
    final user = FirebaseAuth.instance.currentUser;
    await _docRef.set({
      'stock': d.stock,
      'parties': d.parties,
      'invoices': d.invoices,
      'payments': d.payments,
      'partyLastRates': d.partyLastRates,
      'monthlyTargets': d.monthlyTargets,
      'settings': {'nextInvoiceSeq': d.nextInvoiceSeq},
      'ownerUid': user?.uid ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  void _syncMidnightAlarm(BusinessData d) {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    if (_lastScheduledDay == today) return;
    _lastScheduledDay = today;
    final todaySales = d.invoices
        .where((i) => i['date'] == today)
        .fold<double>(
            0, (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));
    final todayPaid = d.payments
        .where((p) => p['date'] == today)
        .fold<double>(0, (s, p) => s + ((p['amount'] as num?)?.toDouble() ?? 0));
    NotificationService.instance.scheduleMidnightSummary(
      todaySales: todaySales,
      todayCollection: todayPaid,
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<JsonMap>>(
      stream: _docRef.snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final data = BusinessData.fromMap(snap.data?.data());
        _syncMidnightAlarm(data);
        final pages = [
          DashboardTab(data: data, onSave: _save),
          StockTab(data: data, onSave: _save),
          FoldersTab(data: data, onSave: _save),
        ];
        return Scaffold(
          appBar: AppBar(
            title: Text(kFirmName),
            actions: [
              IconButton(
                icon: const Icon(Icons.nights_stay_rounded),
                tooltip: 'Midnight Summary',
                onPressed: () => _showMidnightSummary(context, data),
              ),
              IconButton(
                icon: const Icon(Icons.logout_rounded),
                onPressed: () => FirebaseAuth.instance.signOut(),
              ),
            ],
          ),
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 380),
            switchInCurve: Curves.easeOutBack,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.08, 0.03),
                  end: Offset.zero,
                ).animate(anim),
                child: child,
              ),
            ),
            child: KeyedSubtree(key: ValueKey(_tab), child: pages[_tab]),
          ),
          floatingActionButton: PulseGlowBadge(
            child: FloatingActionButton.extended(
              onPressed: () => _openQuickActions(context, data),
              icon: const Icon(Icons.add),
              label: const Text('Bill / Entry'),
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.analytics_rounded), label: 'Dashboard'),
              NavigationDestination(
                  icon: Icon(Icons.inventory_2_rounded), label: 'Stock'),
              NavigationDestination(
                  icon: Icon(Icons.folder_shared_rounded), label: 'Folders'),
            ],
          ),
        );
      },
    );
  }

  void _openQuickActions(BuildContext context, BusinessData d) {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.receipt_long, color: Colors.amber),
              title: const Text('નવું બિલ બનાવો (Create Invoice)'),
              onTap: () {
                Navigator.pop(context);
                _createInvoiceDialog(context, d);
              },
            ),
            ListTile(
              leading: const Icon(Icons.payments, color: Colors.lightBlueAccent),
              title: const Text('પેમેન્ટ / જમા નોંધો (Add Payment)'),
              onTap: () {
                Navigator.pop(context);
                _addPaymentDialog(context, d);
              },
            ),
            ListTile(
              leading: const Icon(Icons.person_add, color: Colors.greenAccent),
              title: const Text('નવી પાર્ટી ઉમેરો (Add Party)'),
              onTap: () {
                Navigator.pop(context);
                _addPartyDialog(context, d);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addPartyDialog(BuildContext context, BusinessData d) async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final openCtrl = TextEditingController(text: '0');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add Party'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Party Name')),
            TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone')),
            TextField(
                controller: openCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Opening Bal (₹)')),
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
    final list = List<JsonMap>.from(d.parties)
      ..add({
        'id': 'p_${DateTime.now().millisecondsSinceEpoch}',
        'name': nameCtrl.text.trim(),
        'phone': phoneCtrl.text.trim(),
        'openingBalance': double.tryParse(openCtrl.text.trim()) ?? 0,
      });
    await _save(d.copyWith(parties: list));
  }

  Future<void> _addPaymentDialog(BuildContext context, BusinessData d) async {
    if (d.parties.isEmpty) return;
    String partyId = d.parties.first['id'].toString();
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Add Payment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: partyId,
                items: d.parties
                    .map((p) => DropdownMenuItem(
                        value: p['id'].toString(),
                        child: Text(p['name'].toString())))
                    .toList(),
                onChanged: (v) => setLocal(() => partyId = v ?? partyId),
              ),
              TextField(
                  controller: amtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount (₹)')),
              TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'Note')),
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
    final list = List<JsonMap>.from(d.payments)
      ..insert(0, {
        'id': 'pay_${DateTime.now().millisecondsSinceEpoch}',
        'partyId': partyId,
        'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
        'amount': amt,
        'note': noteCtrl.text.trim(),
      });
    await _save(d.copyWith(payments: list));
  }

  Future<void> _createInvoiceDialog(BuildContext context, BusinessData d) async {
    if (d.parties.isEmpty || d.stock.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('પહેલાં Party અને Stock ઉમેરો')),
      );
      return;
    }
    String partyId = d.parties.first['id'].toString();
    String itemId = d.stock.first['id'].toString();
    final qtyCtrl = TextEditingController(text: '1');
    final rateCtrl = TextEditingController(
        text: ((d.stock.first['rate'] as num?) ?? 0).toString());

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('New Bill #SPT-${d.nextInvoiceSeq}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: partyId,
                items: d.parties
                    .map((p) => DropdownMenuItem(
                        value: p['id'].toString(),
                        child: Text(p['name'].toString())))
                    .toList(),
                onChanged: (v) => setLocal(() => partyId = v ?? partyId),
              ),
              DropdownButtonFormField<String>(
                value: itemId,
                items: d.stock
                    .map((s) => DropdownMenuItem(
                        value: s['id'].toString(),
                        child: Text('${s['name']} (${s['qty']})')))
                    .toList(),
                onChanged: (v) {
                  setLocal(() {
                    itemId = v ?? itemId;
                    final found = d.stock.firstWhere((e) => e['id'] == itemId,
                        orElse: () => const {});
                    rateCtrl.text = ((found['rate'] as num?) ?? 0).toString();
                  });
                },
              ),
              TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Qty')),
              TextField(
                  controller: rateCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Rate (₹)')),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Create')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
    final rate = double.tryParse(rateCtrl.text.trim()) ?? 0;
    if (qty <= 0 || rate <= 0) return;

    final party = d.parties.firstWhere((e) => e['id'] == partyId);
    final item = d.stock.firstWhere((e) => e['id'] == itemId);
    final amount = qty * rate;
    final billNo = 'SPT-${d.nextInvoiceSeq.toString().padLeft(4, '0')}';

    final inv = <String, dynamic>{
      'id': 'inv_${DateTime.now().millisecondsSinceEpoch}',
      'billNo': billNo,
      'partyId': partyId,
      'partyName': party['name'].toString(),
      'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
      'items': [
        {
          'itemId': itemId,
          'name': item['name'].toString(),
          'qty': qty,
          'rate': rate,
          'amount': amount,
        }
      ],
      'grandTotal': amount,
      'netPayable': amount,
    };

    final updatedStock = d.stock.map((s) {
      if (s['id'] != itemId) return s;
      final curQty = (s['qty'] as num?)?.toInt() ?? 0;
      return {...s, 'qty': (curQty - qty).clamp(0, 999999)};
    }).toList();

    final updatedRates = Map<String, JsonMap>.from(d.partyLastRates);
    updatedRates['${partyId}_$itemId'] = {'rate': rate};

    await _save(
      d.copyWith(
        stock: updatedStock,
        invoices: [inv, ...d.invoices],
        partyLastRates: updatedRates,
        nextInvoiceSeq: d.nextInvoiceSeq + 1,
      ),
    );
  }

  void _showMidnightSummary(BuildContext context, BusinessData d) {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final todaySales = d.invoices
        .where((i) => i['date'] == today)
        .fold<double>(
            0, (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));
    final todayPaid = d.payments
        .where((p) => p['date'] == today)
        .fold<double>(0, (s, p) => s + ((p['amount'] as num?)?.toDouble() ?? 0));

    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Daily Summary · $today',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('આજનું વેચાણ: ${fmtINR(todaySales)}'),
            Text('આજે જમા થયેલા પૈસા: ${fmtINR(todayPaid)}'),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => NotificationService.instance.showTestNow(
                todaySales: todaySales,
                todayCollection: todayPaid,
              ),
              icon: const Icon(Icons.notifications_active_outlined),
              label: const Text('Test 12:00 AM Notification Now'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () async {
                final doc = pw.Document();
                doc.addPage(
                  pw.Page(
                    build: (_) => pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('$kFirmName — Daily Closing ($today)',
                            style: pw.TextStyle(
                                fontSize: 18, fontWeight: pw.FontWeight.bold)),
                        pw.Text('Sales: ${fmtINR(todaySales)}'),
                        pw.Text('Collection: ${fmtINR(todayPaid)}'),
                      ],
                    ),
                  ),
                );
                await Printing.sharePdf(
                    bytes: await doc.save(), filename: 'closing_$today.pdf');
              },
              icon: const Icon(Icons.share),
              label: const Text('1-Click Share Closing PDF'),
            ),
          ],
        ),
      ),
    );
  }
}

class DashboardTab extends StatelessWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  const DashboardTab({super.key, required this.data, required this.onSave});

  @override
  Widget build(BuildContext context) {
    final mKey = data.currentMonthKey;
    final salesTarget = data.salesTargetForMonth(mKey);
    final colTarget = data.collectionTargetForMonth(mKey);
    final salesDone = data.monthSales(mKey);
    final colDone = data.monthCollected(mKey);
    final overdue = data.overdueInvoices21Days();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
      children: [
        if (overdue.isNotEmpty)
          PulseGlowBadge(
            child: HeavyMotionCard(
              index: 0,
              glowColor: Colors.redAccent,
              child: Card(
                color: const Color(0xFF3B1518),
                child: ListTile(
                  leading: const Icon(Icons.notifications_active,
                      color: Colors.amber),
                  title:
                      Text('21-Day Reminder: ${overdue.length} બિલની ઉઘરાણી બાકી'),
                  subtitle: Text(overdue
                      .take(2)
                      .map((e) => '${e['partyName']} (${e['billNo']})')
                      .join(', ')),
                ),
              ),
            ),
          ),
        HeavyMotionCard(
          index: 1,
          glowColor: Colors.amber,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Targets · $mKey',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      TextButton.icon(
                        onPressed: () =>
                            _editTargets(context, mKey, salesTarget, colTarget),
                        icon: const Icon(Icons.edit, size: 16),
                        label: const Text('Edit'),
                      ),
                    ],
                  ),
                  AnimatedTargetBar(
                    label: 'Sales',
                    done: salesDone,
                    target: salesTarget,
                    color: Colors.amber,
                  ),
                  const SizedBox(height: 12),
                  AnimatedTargetBar(
                    label: 'Collection',
                    done: colDone,
                    target: colTarget,
                    color: Colors.lightBlueAccent,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('Recent Invoices (1-Tap Open)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        ...data.invoices.take(15).toList().asMap().entries.map(
              (entry) => HeavyMotionCard(
                index: entry.key + 2,
                child: Card(
                  child: ListTile(
                    title: Text(
                        '${entry.value['billNo']} — ${entry.value['partyName']}'),
                    subtitle: Text(
                        '${entry.value['date']} · ${fmtINR((entry.value['grandTotal'] as num?) ?? 0)}'),
                    trailing:
                        const Icon(Icons.picture_as_pdf, color: Colors.amber),
                    onTap: () async {
                      final bytes = await buildInvoicePdfBytes(entry.value);
                      await Printing.layoutPdf(onLayout: (_) async => bytes);
                    },
                  ),
                ),
              ),
            ),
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
                decoration: const InputDecoration(labelText: 'Sales Target (₹)')),
            TextField(
                controller: cCtrl,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Collection Target (₹)')),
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
    final map = Map<String, JsonMap>.from(data.monthlyTargets);
    map[mKey] = {
      'salesTarget': double.tryParse(sCtrl.text.trim()) ?? sCur,
      'collectionTarget': double.tryParse(cCtrl.text.trim()) ?? cCur,
    };
    await onSave(data.copyWith(monthlyTargets: map));
  }
}

class StockTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  const StockTab({super.key, required this.data, required this.onSave});

  @override
  State<StockTab> createState() => _StockTabState();
}

class _StockTabState extends State<StockTab> {
  String _mode = 'all';

  @override
  Widget build(BuildContext context) {
    final soldMap = <String, int>{};
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    for (final inv in widget.data.invoices) {
      final d = DateTime.tryParse(inv['date']?.toString() ?? '');
      if (d == null || d.isBefore(cutoff)) continue;
      for (final it in ((inv['items'] as List?) ?? const [])) {
        final m = JsonMap.from(it as Map);
        final id = m['itemId']?.toString() ?? '';
        soldMap[id] = (soldMap[id] ?? 0) + ((m['qty'] as num?)?.toInt() ?? 0);
      }
    }

    final items = widget.data.stock.where((s) {
      final sold = soldMap[s['id']?.toString() ?? ''] ?? 0;
      if (_mode == 'fast') return sold >= 5;
      if (_mode == 'dead') return sold == 0;
      return true;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
          child: Row(
            children: [
              Expanded(
                child: SegmentedButton<String>(
                  selected: {_mode},
                  onSelectionChanged: (v) => setState(() => _mode = v.first),
                  segments: const [
                    ButtonSegment(value: 'all', label: Text('All')),
                    ButtonSegment(value: 'fast', label: Text('Fast')),
                    ButtonSegment(value: 'dead', label: Text('Dead')),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                icon: const Icon(Icons.picture_as_pdf),
                tooltip: 'Download/Share Stock PDF',
                onPressed: items.isEmpty
                    ? null
                    : () async {
                        final bytes = await buildStockPdfBytes(items);
                        await Printing.sharePdf(
                            bytes: bytes, filename: 'stock_report.pdf');
                      },
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                icon: const Icon(Icons.add),
                tooltip: 'Add Item',
                onPressed: () => _editStockDialog(context, null),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final s = items[i];
              final sold = soldMap[s['id']?.toString() ?? ''] ?? 0;
              return HeavyMotionCard(
                index: i,
                child: Card(
                  child: ListTile(
                    title: Text('${s['name']} (${s['sku'] ?? ''})'),
                    subtitle: Text('Stock: ${s['qty']} · 30d Sold: $sold'),
                    trailing: Text(fmtINR((s['rate'] as num?) ?? 0)),
                    onTap: () => _editStockDialog(context, s),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _editStockDialog(BuildContext context, JsonMap? existing) async {
    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final skuCtrl =
        TextEditingController(text: existing?['sku']?.toString() ?? '');
    final qtyCtrl =
        TextEditingController(text: (existing?['qty'] ?? 0).toString());
    final rateCtrl =
        TextEditingController(text: (existing?['rate'] ?? 0).toString());

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Add Stock Item' : 'Edit Stock Item'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Item Name')),
            TextField(
                controller: skuCtrl,
                decoration: const InputDecoration(labelText: 'SKU / Model')),
            TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Qty')),
            TextField(
                controller: rateCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Rate (₹)')),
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

    final nextItem = <String, dynamic>{
      'id': existing?['id'] ?? 'item_${DateTime.now().millisecondsSinceEpoch}',
      'name': nameCtrl.text.trim(),
      'sku': skuCtrl.text.trim(),
      'qty': int.tryParse(qtyCtrl.text.trim()) ?? 0,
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

class FoldersTab extends StatelessWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  const FoldersTab({super.key, required this.data, required this.onSave});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
      itemCount: data.parties.length,
      itemBuilder: (_, i) {
        final p = data.parties[i];
        final id = p['id'].toString();
        final bills =
            data.invoices.where((inv) => inv['partyId'] == id).toList();
        final pays =
            data.payments.where((pay) => pay['partyId'] == id).toList();
        final bal = data.partyBalance(id);
        return HeavyMotionCard(
          index: i,
          child: Card(
            child: ListTile(
              leading: const Icon(Icons.folder_rounded, color: Colors.amber),
              title: Text(p['name'].toString()),
              subtitle: Text('${bills.length} Bills · Bal: ${fmtINR(bal)}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.receipt_long_rounded,
                        color: Colors.lightBlueAccent),
                    tooltip: 'Share Full Ledger PDF',
                    onPressed: () async {
                      final bytes =
                          await buildPartyLedgerPdfBytes(p, bills, pays, bal);
                      await Printing.sharePdf(
                          bytes: bytes, filename: '${p['name']}_ledger.pdf');
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.share),
                    tooltip: 'Share Latest Invoice PDF',
                    onPressed: bills.isEmpty
                        ? null
                        : () async {
                            final bytes = await buildInvoicePdfBytes(bills.first);
                            await Printing.sharePdf(
                                bytes: bytes,
                                filename: '${bills.first['billNo']}.pdf');
                          },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
