import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'notification_service.dart';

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
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFF1F2937)),
          ),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class MotionSlideReveal extends StatelessWidget {
  final Widget child;
  final int delayMs;
  const MotionSlideReveal({super.key, required this.child, this.delayMs = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: (320 + delayMs).clamp(320, 700)),
      curve: Curves.easeOutExpo,
      builder: (context, t, _) {
        return Opacity(
          opacity: t.clamp(0, 1),
          child: Transform.translate(
            offset: Offset((1 - t) * 18, (1 - t) * 10),
            child: child,
          ),
        );
      },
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
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(kFirmName, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const Text('Locked Vault · Dark Mode', style: TextStyle(color: Colors.amber)),
                  const SizedBox(height: 16),
                  if (_error != null) Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                  TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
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
    List<JsonMap> castList(dynamic v) =>
        v is! List ? <JsonMap>[] : v.map((e) => JsonMap.from(e as Map)).toList();

    Map<String, JsonMap> castMap(dynamic v) {
      if (v is! Map) return <String, JsonMap>{};
      final out = <String, JsonMap>{};
      v.forEach((k, val) {
        if (val is Map) out[k.toString()] = JsonMap.from(val);
      });
      return out;
    }

    final settings = map['settings'] is Map ? JsonMap.from(map['settings'] as Map) : <String, dynamic>{};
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

  String get currentMonthKey => DateFormat('yyyy-MM').format(DateTime.now());

  double salesTargetForMonth(String key) =>
      (monthlyTargets[key]?['salesTarget'] as num?)?.toDouble() ?? 500000;

  double collectionTargetForMonth(String key) =>
      (monthlyTargets[key]?['collectionTarget'] as num?)?.toDouble() ?? 400000;

  double monthSales(String key) {
    double sum = 0;
    for (final inv in invoices) {
      final d = inv['date']?.toString() ?? '';
      if (d.startsWith(key)) sum += (inv['grandTotal'] as num?)?.toDouble() ?? 0;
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
    final p = parties.firstWhere((e) => e['id'] == partyId, orElse: () => const {});
    double sum = (p['openingBalance'] as num?)?.toDouble() ?? 0;
    for (final inv in invoices) {
      if (inv['partyId'] == partyId) sum += (inv['grandTotal'] as num?)?.toDouble() ?? 0;
    }
    for (final pay in payments) {
      if (pay['partyId'] == partyId) sum -= (pay['amount'] as num?)?.toDouble() ?? 0;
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
                pw.Text(kFirmName, style: pw.TextStyle(color: PdfColors.amber, fontSize: 20, fontWeight: pw.FontWeight.bold)),
                pw.Text('$kFirmAddress · $kFirmPhones', style: const pw.TextStyle(color: PdfColors.white, fontSize: 10)),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Text('Bill: ${inv['billNo']} · Party: ${inv['partyName']} · Date: ${inv['date']}'),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: ['Item', 'Qty', 'Rate', 'Amount'],
            data: items.map((e) => ['${e['name']}', '${e['qty']}', fmtINR((e['rate'] as num?) ?? 0), fmtINR((e['amount'] as num?) ?? 0)]).toList(),
          ),
          pw.SizedBox(height: 12),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text('Net Payable: ${fmtINR((inv['netPayable'] as num?) ?? inv['grandTotal'] ?? 0)}',
                style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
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
        .fold<double>(0, (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));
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
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final data = BusinessData.fromMap(snap.data?.data());
        _syncMidnightAlarm(data);
        final pages = [
          DashboardTab(data: data, onSave: _save),
          StockTab(data: data),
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
            duration: const Duration(milliseconds: 240),
            child: KeyedSubtree(key: ValueKey(_tab), child: pages[_tab]),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.analytics_rounded), label: 'Dashboard'),
              NavigationDestination(icon: Icon(Icons.speed_rounded), label: 'Stock'),
              NavigationDestination(icon: Icon(Icons.folder_shared_rounded), label: 'Folders'),
            ],
          ),
        );
      },
    );
  }

  void _showMidnightSummary(BuildContext context, BusinessData d) {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final todaySales = d.invoices
        .where((i) => i['date'] == today)
        .fold<double>(0, (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));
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
            Text('Daily Summary · $today', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('આજનું વેચાણ: ${fmtINR(todaySales)}'),
            Text('આજે જમા થયેલા પૈસા: ${fmtINR(todayPaid)}'),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                await NotificationService.instance.showTestNow(
                  todaySales: todaySales,
                  todayCollection: todayPaid,
                );
              },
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
                        pw.Text('$kFirmName — Daily Closing ($today)', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                        pw.Text('Sales: ${fmtINR(todaySales)}'),
                        pw.Text('Collection: ${fmtINR(todayPaid)}'),
                      ],
                    ),
                  ),
                );
                await Printing.sharePdf(bytes: await doc.save(), filename: 'closing_$today.pdf');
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
      padding: const EdgeInsets.all(14),
      children: [
        if (overdue.isNotEmpty)
          MotionSlideReveal(
            child: Card(
              color: const Color(0xFF3B1518),
              child: ListTile(
                leading: const Icon(Icons.notifications_active, color: Colors.amber),
                title: Text('21-Day Reminder: ${overdue.length} બિલની ઉઘરાણી બાકી'),
                subtitle: Text(overdue.take(2).map((e) => '${e['partyName']} (${e['billNo']})').join(', ')),
              ),
            ),
          ),
        MotionSlideReveal(
          delayMs: 60,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Targets · $mKey', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      TextButton.icon(
                        onPressed: () => _editTargets(context, mKey, salesTarget, colTarget),
                        icon: const Icon(Icons.edit, size: 16),
                        label: const Text('Edit'),
                      ),
                    ],
                  ),
                  Text('Sales Left: ${fmtINR((salesTarget - salesDone).clamp(0, double.infinity))} / ${fmtINR(salesTarget)}'),
                  LinearProgressIndicator(value: salesTarget == 0 ? 0 : (salesDone / salesTarget).clamp(0, 1)),
                  const SizedBox(height: 10),
                  Text('Collection Left: ${fmtINR((colTarget - colDone).clamp(0, double.infinity))} / ${fmtINR(colTarget)}'),
                  LinearProgressIndicator(value: colTarget == 0 ? 0 : (colDone / colTarget).clamp(0, 1)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('Recent Invoices (1-Tap Open)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        ...data.invoices.take(10).map(
          (inv) => Card(
            child: ListTile(
              title: Text('${inv['billNo']} — ${inv['partyName']}'),
              subtitle: Text('${inv['date']} · ${fmtINR((inv['grandTotal'] as num?) ?? 0)}'),
              trailing: const Icon(Icons.picture_as_pdf, color: Colors.amber),
              onTap: () async {
                final bytes = await buildInvoicePdfBytes(inv);
                await Printing.layoutPdf(onLayout: (_) async => bytes);
              },
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _editTargets(BuildContext context, String mKey, double sCur, double cCur) async {
    final sCtrl = TextEditingController(text: sCur.toInt().toString());
    final cCtrl = TextEditingController(text: cCur.toInt().toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Edit Targets ($mKey)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: sCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sales Target (₹)')),
            TextField(controller: cCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Collection Target (₹)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    final map = Map<String, JsonMap>.from(data.monthlyTargets);
    map[mKey] = {
      'salesTarget': double.tryParse(sCtrl.text.trim()) ?? sCur,
      'collectionTarget': double.tryParse(cCtrl.text.trim()) ?? cCur,
    };
    await onSave(
      BusinessData(
        stock: data.stock,
        parties: data.parties,
        invoices: data.invoices,
        payments: data.payments,
        partyLastRates: data.partyLastRates,
        monthlyTargets: map,
        nextInvoiceSeq: data.nextInvoiceSeq,
      ),
    );
  }
}

class StockTab extends StatefulWidget {
  final BusinessData data;
  const StockTab({super.key, required this.data});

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
          padding: const EdgeInsets.all(10),
          child: SegmentedButton<String>(
            selected: {_mode},
            onSelectionChanged: (v) => setState(() => _mode = v.first),
            segments: const [
              ButtonSegment(value: 'all', label: Text('All')),
              ButtonSegment(value: 'fast', label: Text('Fast-Moving')),
              ButtonSegment(value: 'dead', label: Text('Dead Stock')),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: items.length,
            itemBuilder: (_, i) {
              final s = items[i];
              final sold = soldMap[s['id']?.toString() ?? ''] ?? 0;
              return Card(
                child: ListTile(
                  title: Text('${s['name']} (${s['sku']})'),
                  subtitle: Text('Stock: ${s['qty']} · 30d Sold: $sold'),
                  trailing: Text(fmtINR((s['rate'] as num?) ?? 0)),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class FoldersTab extends StatelessWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  const FoldersTab({super.key, required this.data, required this.onSave});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: data.parties.length,
      itemBuilder: (_, i) {
        final p = data.parties[i];
        final id = p['id'].toString();
        final bills = data.invoices.where((inv) => inv['partyId'] == id).toList();
        final bal = data.partyBalance(id);
        return Card(
          child: ListTile(
            leading: const Icon(Icons.folder_rounded, color: Colors.amber),
            title: Text(p['name'].toString()),
            subtitle: Text('${bills.length} Bills · Bal: ${fmtINR(bal)}'),
            trailing: IconButton(
              icon: const Icon(Icons.share),
              tooltip: '1-Click Share Latest PDF',
              onPressed: bills.isEmpty
                  ? null
                  : () async {
                      final bytes = await buildInvoicePdfBytes(bills.first);
                      await Printing.sharePdf(bytes: bytes, filename: '${bills.first['billNo']}.pdf');
                    },
            ),
          ),
        );
      },
    );
  }
}
