import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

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
  runApp(const ShyamPowerToolsApp());
}

class ShyamPowerToolsApp extends StatelessWidget {
  const ShyamPowerToolsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kFirmName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F172A),
          primary: const Color(0xFF0F172A),
          secondary: const Color(0xFFD97706),
        ),
        scaffoldBackgroundColor: const Color(0xFFF1F5F9),
        cardTheme: CardTheme(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          color: Colors.white,
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class SmoothReveal extends StatelessWidget {
  final Widget child;
  final int delayMs;
  const SmoothReveal({super.key, required this.child, this.delayMs = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + (delayMs > 400 ? 400 : delayMs)),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 14),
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
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.data == null) {
          return const LoginScreen();
        }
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
  bool _obscure = true;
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
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF090D16), Color(0xFF1E293B)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: SmoothReveal(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(Icons.handyman_rounded, color: Colors.white),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  kFirmName,
                                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  'Executive Billing · Stock · Ledger',
                                  style: TextStyle(color: Colors.grey, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      if (_error != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(_error!, style: const TextStyle(color: Colors.red)),
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _passCtrl,
                        obscureText: _obscure,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _loading ? null : _signIn,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Text(_loading ? 'Signing in...' : 'Sign In'),
                      ),
                    ],
                  ),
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
  final int nextInvoiceSeq;

  BusinessData({
    required this.stock,
    required this.parties,
    required this.invoices,
    required this.payments,
    required this.partyLastRates,
    required this.nextInvoiceSeq,
  });

  factory BusinessData.fromMap(JsonMap? raw) {
    final map = raw ?? <String, dynamic>{};
    List<JsonMap> castList(dynamic v) {
      if (v is! List) return <JsonMap>[];
      return v.map((e) => JsonMap.from(e as Map)).toList();
    }

    final rawRates = map['partyLastRates'] is Map
        ? JsonMap.from(map['partyLastRates'] as Map)
        : <String, dynamic>{};
    final parsedRates = <String, JsonMap>{};
    rawRates.forEach((k, v) {
      if (v is Map) parsedRates[k.toString()] = JsonMap.from(v);
    });

    final settings = map['settings'] is Map
        ? JsonMap.from(map['settings'] as Map)
        : <String, dynamic>{};

    return BusinessData(
      stock: castList(map['stock']),
      parties: castList(map['parties']),
      invoices: castList(map['invoices']),
      payments: castList(map['payments']),
      partyLastRates: parsedRates,
      nextInvoiceSeq: (settings['nextInvoiceSeq'] as num?)?.toInt() ?? 1,
    );
  }

  JsonMap? lastRateFor(String partyId, String itemId) {
    final direct = partyLastRates['${partyId}_$itemId'];
    if (direct != null) return direct;
    for (final inv in invoices) {
      if (inv['partyId']?.toString() == partyId) {
        final items = (inv['items'] as List?) ?? const [];
        for (final it in items) {
          final m = JsonMap.from(it as Map);
          if (m['itemId']?.toString() == itemId) {
            return {
              'rate': m['rate'],
              'date': inv['date'] ?? '',
              'billNo': inv['billNo'] ?? '',
            };
          }
        }
      }
    }
    return null;
  }

  List<JsonMap> invoicesForParty(String partyId) {
    return invoices.where((inv) => inv['partyId']?.toString() == partyId).toList();
  }

  double partyOpening(String partyId) {
    final p = parties.firstWhere(
      (e) => e['id'] == partyId,
      orElse: () => const <String, dynamic>{},
    );
    return (p['openingBalance'] as num?)?.toDouble() ?? 0;
  }

  double partyBilled(String partyId) {
    double sum = partyOpening(partyId);
    for (final inv in invoices) {
      if (inv['partyId'] == partyId) {
        sum += (inv['grandTotal'] as num?)?.toDouble() ?? 0;
      }
    }
    return sum;
  }

  double partyPaid(String partyId) {
    double sum = 0;
    for (final pay in payments) {
      if (pay['partyId'] == partyId) {
        sum += (pay['amount'] as num?)?.toDouble() ?? 0;
      }
    }
    return sum;
  }

  double partyBalance(String partyId) => partyBilled(partyId) - partyPaid(partyId);
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  final DocumentReference<JsonMap> _docRef =
      FirebaseFirestore.instance.doc(kDocPath);

  Future<void> _saveData(BusinessData data) async {
    final user = FirebaseAuth.instance.currentUser;
    await _docRef.set({
      'stock': data.stock,
      'parties': data.parties,
      'invoices': data.invoices,
      'payments': data.payments,
      'partyLastRates': data.partyLastRates,
      'settings': {'nextInvoiceSeq': data.nextInvoiceSeq},
      'updatedBy': user?.email ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<JsonMap>>(
      stream: _docRef.snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final data = BusinessData.fromMap(snap.data?.data());
        final pages = [
          DashboardTab(data: data, onGoTab: (i) => setState(() => _tab = i)),
          StockTab(data: data, onSave: _saveData),
          BillingTab(data: data, onSave: _saveData),
          LedgerTab(data: data, onSave: _saveData),
        ];

        return Scaffold(
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(70),
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF090D16), Color(0xFF1E293B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: AppBar(
                backgroundColor: Colors.transparent,
                foregroundColor: Colors.white,
                elevation: 0,
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      kFirmName,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: Colors.amber,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Live sync · Party Folders & Rate Memory',
                          style: TextStyle(fontSize: 11, color: Colors.white70),
                        ),
                      ],
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.logout_rounded),
                    tooltip: 'Sign Out',
                    onPressed: () => FirebaseAuth.instance.signOut(),
                  ),
                ],
              ),
            ),
          ),
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.03, 0),
                  end: Offset.zero,
                ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
                child: child,
              ),
            ),
            child: KeyedSubtree(key: ValueKey<int>(_tab), child: pages[_tab]),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.dashboard_rounded), label: 'Dashboard'),
              NavigationDestination(icon: Icon(Icons.inventory_2_rounded), label: 'Stock'),
              NavigationDestination(icon: Icon(Icons.receipt_long_rounded), label: 'Billing'),
              NavigationDestination(icon: Icon(Icons.folder_shared_rounded), label: 'Folders'),
            ],
          ),
        );
      },
    );
  }
}

class DashboardTab extends StatelessWidget {
  final BusinessData data;
  final void Function(int) onGoTab;
  const DashboardTab({super.key, required this.data, required this.onGoTab});

  @override
  Widget build(BuildContext context) {
    double stockValue = 0;
    int lowStock = 0;
    for (final s in data.stock) {
      final qty = (s['qty'] as num?)?.toDouble() ?? 0;
      final rate = (s['rate'] as num?)?.toDouble() ?? 0;
      final min = (s['minStock'] as num?)?.toDouble() ?? 0;
      stockValue += qty * rate;
      if (qty <= min) lowStock++;
    }

    double receivable = 0;
    for (final p in data.parties) {
      receivable += data.partyBalance(p['id'].toString());
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        SmoothReveal(
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                colors: [Color(0xFF090D16), Color(0xFF1E293B), Color(0xFF334155)],
              ),
              boxShadow: const [
                BoxShadow(color: Color(0x280F172A), blurRadius: 18, offset: Offset(0, 8)),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TOTAL RECEIVABLE',
                        style: TextStyle(color: Colors.amber, fontSize: 11, letterSpacing: 1.2),
                      ),
                      const SizedBox(height: 6),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: receivable),
                        duration: const Duration(milliseconds: 650),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, __) => Text(
                          fmtINR(v),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  onPressed: () => onGoTab(2),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('New Bill'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        SmoothReveal(
          delayMs: 80,
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _KpiCard(title: 'Stock Value', value: fmtINR(stockValue), color: const Color(0xFF0F172A)),
              _KpiCard(title: 'Low Stock', value: '$lowStock', color: Colors.red.shade700),
              _KpiCard(title: 'Party Folders', value: '${data.parties.length}', color: const Color(0xFFD97706)),
              _KpiCard(title: 'Invoices', value: '${data.invoices.length}', color: Colors.green.shade700),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Recent Invoices',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 8),
        ...data.invoices.take(6).toList().asMap().entries.map((entry) {
          final inv = entry.value;
          return SmoothReveal(
            delayMs: entry.key * 45,
            child: Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFFEF3C7),
                  child: Icon(Icons.folder_open_rounded, color: Color(0xFFD97706)),
                ),
                title: Text('${inv['billNo']} — ${inv['partyName']}'),
                subtitle: Text('${inv['date'] ?? ''}'),
                trailing: Text(
                  fmtINR((inv['grandTotal'] as num?) ?? 0),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  const _KpiCard({required this.title, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
              ),
            ),
          ],
        ),
      ),
    );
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
  String _query = '';

  Future<void> _downloadStockPdf() async {
    final doc = pw.Document();
    double totalVal = 0;
    final rows = widget.data.stock.map((s) {
      final qty = (s['qty'] as num?)?.toDouble() ?? 0;
      final rate = (s['rate'] as num?)?.toDouble() ?? 0;
      final amt = qty * rate;
      totalVal += amt;
      return [
        '${s['sku'] ?? ''}',
        '${s['name'] ?? ''}',
        '${s['category'] ?? ''}',
        '${qty.toInt()}',
        fmtINR(rate),
        fmtINR(amt),
      ];
    }).toList();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (_) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            color: PdfColors.blueGrey900,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  kFirmName.toUpperCase(),
                  style: pw.TextStyle(color: PdfColors.white, fontSize: 18, fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Stock Report · $kFirmAddress · ${DateFormat('dd-MM-yyyy').format(DateTime.now())}',
                  style: const pw.TextStyle(color: PdfColors.amber200, fontSize: 10),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: ['SKU', 'Item Name', 'Category', 'Qty', 'Rate', 'Value'],
            data: rows,
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
          ),
          pw.SizedBox(height: 12),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Total Stock Value: ${fmtINR(totalVal)}',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  Future<void> _openStockDialog({JsonMap? existing}) async {
    final skuCtrl = TextEditingController(text: existing?['sku']?.toString() ?? '');
    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final catCtrl = TextEditingController(text: existing?['category']?.toString() ?? 'Tools');
    final qtyCtrl = TextEditingController(text: (existing?['qty'] ?? 0).toString());
    final minCtrl = TextEditingController(text: (existing?['minStock'] ?? 5).toString());
    final rateCtrl = TextEditingController(text: (existing?['rate'] ?? 0).toString());

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Add Stock Item' : 'Edit Stock Item'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: skuCtrl, decoration: const InputDecoration(labelText: 'SKU')),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Item Name')),
              TextField(controller: catCtrl, decoration: const InputDecoration(labelText: 'Category')),
              TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Qty')),
              TextField(controller: minCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Min Stock')),
              TextField(controller: rateCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sale Rate (₹)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;

    final list = List<JsonMap>.from(widget.data.stock);
    final item = <String, dynamic>{
      'id': existing?['id'] ?? 'stk_${DateTime.now().millisecondsSinceEpoch}',
      'sku': skuCtrl.text.trim().toUpperCase(),
      'name': nameCtrl.text.trim(),
      'category': catCtrl.text.trim().isEmpty ? 'Tools' : catCtrl.text.trim(),
      'qty': int.tryParse(qtyCtrl.text.trim()) ?? 0,
      'minStock': int.tryParse(minCtrl.text.trim()) ?? 5,
      'rate': double.tryParse(rateCtrl.text.trim()) ?? 0,
    };

    if (existing == null) {
      list.insert(0, item);
    } else {
      final idx = list.indexWhere((e) => e['id'] == existing['id']);
      if (idx != -1) list[idx] = item;
    }

    await widget.onSave(
      BusinessData(
        stock: list,
        parties: widget.data.parties,
        invoices: widget.data.invoices,
        payments: widget.data.payments,
        partyLastRates: widget.data.partyLastRates,
        nextInvoiceSeq: widget.data.nextInvoiceSeq,
      ),
    );
  }

  Future<void> _deleteStock(JsonMap s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Stock Item?'),
        content: Text('${s['name']} ને સ્ટોકમાંથી કાઢી નાખવું છે?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final list = widget.data.stock.where((e) => e['id'] != s['id']).toList();
    await widget.onSave(
      BusinessData(
        stock: list,
        parties: widget.data.parties,
        invoices: widget.data.invoices,
        payments: widget.data.payments,
        partyLastRates: widget.data.partyLastRates,
        nextInvoiceSeq: widget.data.nextInvoiceSeq,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = widget.data.stock.where((s) {
      if (q.isEmpty) return true;
      return '${s['name'] ?? ''} ${s['sku'] ?? ''} ${s['category'] ?? ''}'.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openStockDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Item'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search item / SKU...',
                      prefixIcon: Icon(Icons.search),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _downloadStockPdf,
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text('PDF'),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 84),
              itemCount: filtered.length,
              itemBuilder: (context, i) {
                final s = filtered[i];
                final qty = (s['qty'] as num?)?.toInt() ?? 0;
                final min = (s['minStock'] as num?)?.toInt() ?? 0;
                final isLow = qty <= min;
                return SmoothReveal(
                  delayMs: i * 25,
                  child: Card(
                    child: ListTile(
                      title: Text('${s['name']} (${s['sku']})'),
                      subtitle: Text('${s['category']} · Rate: ${fmtINR((s['rate'] as num?) ?? 0)}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$qty',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isLow ? Colors.red : Colors.green.shade700,
                            ),
                          ),
                          IconButton(icon: const Icon(Icons.edit), onPressed: () => _openStockDialog(existing: s)),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () => _deleteStock(s),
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
      ),
    );
  }
}

class BillingTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  const BillingTab({super.key, required this.data, required this.onSave});

  @override
  State<BillingTab> createState() => _BillingTabState();
}

class _BillingTabState extends State<BillingTab> {
  String? _selectedPartyId;
  final List<JsonMap> _lines = <JsonMap>[];
  final _discountCtrl = TextEditingController(text: '0');
  bool _saving = false;

  Future<void> _pickPartyDialog() async {
    String q = '';
    final picked = await showDialog<JsonMap>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setSt) {
          final list = widget.data.parties.where((p) {
            if (q.trim().isEmpty) return true;
            return '${p['name'] ?? ''} ${p['phone'] ?? ''}'.toLowerCase().contains(q.toLowerCase());
          }).toList();
          return AlertDialog(
            title: const Text('Select Party'),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    autofocus: true,
                    decoration: const InputDecoration(hintText: 'Search party name/phone...'),
                    onChanged: (v) => setSt(() => q = v),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final p = list[i];
                        return ListTile(
                          leading: const Icon(Icons.folder_rounded, color: Color(0xFFD97706)),
                          title: Text(p['name'].toString()),
                          subtitle: Text(p['phone']?.toString() ?? ''),
                          onTap: () => Navigator.pop(context, p),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (picked != null) {
      final partyId = picked['id'].toString();
      setState(() {
        _selectedPartyId = partyId;
        for (var i = 0; i < _lines.length; i++) {
          final itemId = _lines[i]['itemId'].toString();
          final last = widget.data.lastRateFor(partyId, itemId);
          if (last != null) {
            final lastRate = (last['rate'] as num?)?.toDouble() ?? ((_lines[i]['rate'] as num?)?.toDouble() ?? 0);
            final qty = (_lines[i]['qty'] as num?)?.toInt() ?? 1;
            _lines[i] = {
              ..._lines[i],
              'rate': lastRate,
              'amount': qty * lastRate,
              'lastRateInfo': '${fmtINR(lastRate)} (${last['date'] ?? ''})',
            };
          }
        }
      });
    }
  }

  Future<void> _pickItemDialog() async {
    String q = '';
    final picked = await showDialog<JsonMap>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setSt) {
          final list = widget.data.stock.where((s) {
            if (q.trim().isEmpty) return true;
            return '${s['name'] ?? ''} ${s['sku'] ?? ''}'.toLowerCase().contains(q.toLowerCase());
          }).toList();
          return AlertDialog(
            title: const Text('Add Stock Item'),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    autofocus: true,
                    decoration: const InputDecoration(hintText: 'Search item or SKU...'),
                    onChanged: (v) => setSt(() => q = v),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final s = list[i];
                        final last = _selectedPartyId == null
                            ? null
                            : widget.data.lastRateFor(_selectedPartyId!, s['id'].toString());
                        return ListTile(
                          title: Text('${s['name']} (${s['sku']})'),
                          subtitle: Text(
                            last != null
                                ? 'Stock: ${s['qty']} · Last given: ${fmtINR((last['rate'] as num?) ?? 0)} (${last['date'] ?? ''})'
                                : 'Stock: ${s['qty']} · Rate: ${fmtINR((s['rate'] as num?) ?? 0)}',
                          ),
                          onTap: () => Navigator.pop(context, s),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (picked == null) return;
    final defaultRate = (picked['rate'] as num?)?.toDouble() ?? 0;
    final last = _selectedPartyId == null
        ? null
        : widget.data.lastRateFor(_selectedPartyId!, picked['id'].toString());
    final rate = last != null ? ((last['rate'] as num?)?.toDouble() ?? defaultRate) : defaultRate;

    setState(() {
      _lines.add({
        'itemId': picked['id'],
        'sku': picked['sku'],
        'name': picked['name'],
        'qty': 1,
        'rate': rate,
        'amount': rate,
        'defaultRate': defaultRate,
        'lastRateInfo': last != null ? '${fmtINR(rate)} (${last['date'] ?? ''})' : null,
      });
    });
  }

  Future<void> _editLineDialog(int index) async {
    final line = _lines[index];
    final qtyCtrl = TextEditingController(text: (line['qty'] ?? 1).toString());
    final rateCtrl = TextEditingController(text: (line['rate'] ?? 0).toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Edit ${line['name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Quantity'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: rateCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Rate (₹)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Apply')),
        ],
      ),
    );
    if (ok != true) return;
    final qty = (int.tryParse(qtyCtrl.text.trim()) ?? 1).clamp(1, 999999);
    final rate = (double.tryParse(rateCtrl.text.trim()) ?? 0).clamp(0, 999999999).toDouble();
    setState(() {
      _lines[index] = {
        ...line,
        'qty': qty,
        'rate': rate,
        'amount': qty * rate,
      };
    });
  }

  Future<void> _printInvoicePdf(JsonMap inv) async {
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
              padding: const pw.EdgeInsets.all(16),
              color: PdfColors.blueGrey900,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    kFirmName.toUpperCase(),
                    style: pw.TextStyle(color: PdfColors.white, fontSize: 20, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.Text(
                    '$kFirmAddress | Mo: $kFirmPhones',
                    style: const pw.TextStyle(color: PdfColors.amber200, fontSize: 10),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Bill To: ${inv['partyName']}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                pw.Text('Bill No: ${inv['billNo']}  |  Date: ${inv['date']}'),
              ],
            ),
            pw.SizedBox(height: 12),
            pw.TableHelper.fromTextArray(
              headers: ['SKU', 'Item', 'Qty', 'Rate', 'Amount'],
              headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
              data: items
                  .map(
                    (e) => [
                      '${e['sku'] ?? ''}',
                      '${e['name']}',
                      '${e['qty']}',
                      fmtINR((e['rate'] as num?) ?? 0),
                      fmtINR((e['amount'] as num?) ?? 0),
                    ],
                  )
                  .toList(),
            ),
            pw.SizedBox(height: 14),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Container(
                width: 220,
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400)),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Subtotal: ${fmtINR((inv['subtotal'] as num?) ?? 0)}'),
                    pw.Text('Discount: ${fmtINR((inv['discount'] as num?) ?? 0)}'),
                    pw.Text('Invoice Total: ${fmtINR((inv['grandTotal'] as num?) ?? 0)}'),
                    pw.Text('Previous Balance: ${fmtINR((inv['previousBalance'] as num?) ?? 0)}'),
                    pw.Divider(),
                    pw.Text(
                      'Net Payable: ${fmtINR((inv['netPayable'] as num?) ?? 0)}',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  Future<void> _previewAndSaveInvoice() async {
    if (_selectedPartyId == null || _lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('પાર્ટી પસંદ કરો અને ઓછામાં ઓછી 1 આઇટમ ઉમેરો')),
      );
      return;
    }

    final party = widget.data.parties.firstWhere((p) => p['id'] == _selectedPartyId);
    double subtotal = 0;
    for (final line in _lines) {
      subtotal += (line['amount'] as num).toDouble();
    }
    final discount = double.tryParse(_discountCtrl.text.trim()) ?? 0;
    final grandTotal = (subtotal - discount).clamp(0, double.infinity).toDouble();
    final prevBal = widget.data.partyBalance(party['id'].toString());
    final billNo = 'SPT-${widget.data.nextInvoiceSeq.toString().padLeft(3, '0')}';
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

    final inv = <String, dynamic>{
      'id': 'inv_${DateTime.now().millisecondsSinceEpoch}',
      'billNo': billNo,
      'date': today,
      'partyId': party['id'],
      'partyName': party['name'],
      'items': List<JsonMap>.from(_lines),
      'subtotal': subtotal,
      'discount': discount,
      'grandTotal': grandTotal,
      'previousBalance': prevBal,
      'netPayable': grandTotal + prevBal,
    };

    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Invoice Preview · $billNo', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text('Folder: ${party['name']}'),
            const Divider(),
            ..._lines.map(
              (l) => Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: Text('${l['name']} (${l['qty']} x ${fmtINR((l['rate'] as num?) ?? 0)})')),
                  Text(fmtINR((l['amount'] as num?) ?? 0)),
                ],
              ),
            ),
            const Divider(),
            Text(
              'Net Payable: ${fmtINR(grandTotal + prevBal)}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, 'save_pdf'),
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Save in Party Folder & Print PDF'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.pop(context, 'save_only'),
              child: const Text('Save in Party Folder'),
            ),
          ],
        ),
      ),
    );
    if (action == null) return;

    setState(() => _saving = true);
    try {
      final stockCopy = widget.data.stock.map((e) => JsonMap.from(e)).toList();
      final ratesCopy = Map<String, JsonMap>.from(widget.data.partyLastRates);
      final partyId = party['id'].toString();

      for (final line in _lines) {
        final itemId = line['itemId'].toString();
        ratesCopy['${partyId}_$itemId'] = {
          'rate': line['rate'],
          'date': today,
          'billNo': billNo,
        };
        final idx = stockCopy.indexWhere((s) => s['id'] == line['itemId']);
        if (idx != -1) {
          final curQty = (stockCopy[idx]['qty'] as num?)?.toInt() ?? 0;
          final used = (line['qty'] as num?)?.toInt() ?? 0;
          stockCopy[idx]['qty'] = (curQty - used).clamp(0, 999999);
        }
      }

      await widget.onSave(
        BusinessData(
          stock: stockCopy,
          parties: widget.data.parties,
          invoices: [inv, ...widget.data.invoices],
          payments: widget.data.payments,
          partyLastRates: ratesCopy,
          nextInvoiceSeq: widget.data.nextInvoiceSeq + 1,
        ),
      );

      setState(() {
        _lines.clear();
        _discountCtrl.text = '0';
      });
      if (action == 'save_pdf' && mounted) {
        await _printInvoicePdf(inv);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final partyName = _selectedPartyId == null
        ? 'Select Party'
        : widget.data.parties
            .firstWhere((p) => p['id'].toString() == _selectedPartyId, orElse: () => const {'name': 'Select Party'})['name']
            .toString();
    final prevBal = _selectedPartyId == null ? 0.0 : widget.data.partyBalance(_selectedPartyId!);
    double subtotal = 0;
    for (final l in _lines) {
      subtotal += (l['amount'] as num).toDouble();
    }
    final discount = double.tryParse(_discountCtrl.text.trim()) ?? 0;
    final grand = (subtotal - discount).clamp(0, double.infinity).toDouble();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: _pickPartyDialog,
                  icon: const Icon(Icons.folder_shared_rounded),
                  label: Text('Party Folder: $partyName'),
                ),
                const SizedBox(height: 6),
                Text('Previous Balance: ${fmtINR(prevBal)}', style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  onPressed: _pickItemDialog,
                  icon: const Icon(Icons.add_shopping_cart),
                  label: const Text('Search & Add Item (Auto Last Rate)'),
                ),
                const SizedBox(height: 8),
                ...List.generate(_lines.length, (i) {
                  final l = _lines[i];
                  final lastInfo = l['lastRateInfo']?.toString();
                  return Card(
                    color: const Color(0xFFF8FAFC),
                    child: ListTile(
                      dense: true,
                      title: Text('${l['name']}'),
                      subtitle: Text(
                        lastInfo != null
                            ? 'Qty: ${l['qty']} × Rate: ${fmtINR((l['rate'] as num?) ?? 0)} · Old: $lastInfo'
                            : 'Qty: ${l['qty']} × Rate: ${fmtINR((l['rate'] as num?) ?? 0)}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(fmtINR((l['amount'] as num?) ?? 0), style: const TextStyle(fontWeight: FontWeight.bold)),
                          IconButton(icon: const Icon(Icons.edit, size: 18), onPressed: () => _editLineDialog(i)),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                            onPressed: () => setState(() => _lines.removeAt(i)),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                TextField(
                  controller: _discountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Discount (₹)'),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                Text(
                  'Net Payable: ${fmtINR(grand + prevBal)}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _saving ? null : _previewAndSaveInvoice,
                  icon: const Icon(Icons.visibility),
                  label: Text(_saving ? 'Saving...' : 'Preview & Save Bill'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class LedgerTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  const LedgerTab({super.key, required this.data, required this.onSave});

  @override
  State<LedgerTab> createState() => _LedgerTabState();
}

class _LedgerTabState extends State<LedgerTab> {
  String _query = '';

  Future<void> _openPartyFolder(JsonMap party) async {
    final partyId = party['id'].toString();
    final bills = widget.data.invoicesForParty(partyId);
    final bal = widget.data.partyBalance(partyId);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        builder: (_, ctrl) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.folder_open_rounded, color: Color(0xFFD97706), size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${party['name']} Folder', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        Text('Bills: ${bills.length} · Balance: ${fmtINR(bal)}', style: const TextStyle(color: Colors.grey)),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(),
              Expanded(
                child: bills.isEmpty
                    ? const Center(child: Text('આ પાર્ટીના ફોલ્ડરમાં હજી કોઈ બિલ નથી.'))
                    : ListView.builder(
                        controller: ctrl,
                        itemCount: bills.length,
                        itemBuilder: (_, i) {
                          final inv = bills[i];
                          return Card(
                            child: ListTile(
                              leading: const Icon(Icons.receipt_long_rounded),
                              title: Text('${inv['billNo']} · ${inv['date'] ?? ''}'),
                              subtitle: Text('Net Payable: ${fmtINR((inv['netPayable'] as num?) ?? inv['grandTotal'] ?? 0)}'),
                              trailing: IconButton(
                                icon: const Icon(Icons.picture_as_pdf),
                                onPressed: () async {
                                  final doc = pw.Document();
                                  final items = (inv['items'] as List?) ?? const [];
                                  doc.addPage(
                                    pw.Page(
                                      pageFormat: PdfPageFormat.a4,
                                      build: (_) => pw.Column(
                                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                                        children: [
                                          pw.Text(kFirmName, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
                                          pw.Text('Folder: ${inv['partyName']} · Bill: ${inv['billNo']} · Date: ${inv['date']}'),
                                          pw.Divider(),
                                          pw.TableHelper.fromTextArray(
                                            headers: ['Item', 'Qty', 'Rate', 'Amount'],
                                            data: items
                                                .map((e) => ['${e['name']}', '${e['qty']}', '${e['rate']}', '${e['amount']}'])
                                                .toList(),
                                          ),
                                          pw.SizedBox(height: 12),
                                          pw.Text('Grand Total: ${fmtINR((inv['grandTotal'] as num?) ?? 0)}'),
                                        ],
                                      ),
                                    ),
                                  );
                                  await Printing.layoutPdf(onLayout: (_) async => doc.save());
                                },
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openPartyDialog({JsonMap? existing}) async {
    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone']?.toString() ?? '');
    final notesCtrl = TextEditingController(text: existing?['notes']?.toString() ?? '');
    final openingCtrl = TextEditingController(
      text: ((existing?['openingBalance'] as num?)?.toDouble() ?? 0).toString(),
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Add Party Folder' : 'Edit Party'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Party Name')),
              TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
              TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'Area / Notes')),
              TextField(
                controller: openingCtrl,
                keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
                decoration: const InputDecoration(labelText: 'Opening Balance (₹)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;

    final list = List<JsonMap>.from(widget.data.parties);
    final party = <String, dynamic>{
      'id': existing?['id'] ?? 'party_${DateTime.now().millisecondsSinceEpoch}',
      'name': nameCtrl.text.trim(),
      'phone': phoneCtrl.text.trim(),
      'notes': notesCtrl.text.trim(),
      'openingBalance': double.tryParse(openingCtrl.text.trim()) ?? 0,
    };

    if (existing == null) {
      list.insert(0, party);
    } else {
      final idx = list.indexWhere((e) => e['id'] == existing['id']);
      if (idx != -1) list[idx] = party;
    }

    await widget.onSave(
      BusinessData(
        stock: widget.data.stock,
        parties: list,
        invoices: widget.data.invoices,
        payments: widget.data.payments,
        partyLastRates: widget.data.partyLastRates,
        nextInvoiceSeq: widget.data.nextInvoiceSeq,
      ),
    );
  }

  Future<void> _deleteParty(JsonMap p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Party Folder?'),
        content: Text('${p['name']} ને પાર્ટી લિસ્ટમાંથી કાઢી નાખવું છે?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final list = widget.data.parties.where((e) => e['id'] != p['id']).toList();
    await widget.onSave(
      BusinessData(
        stock: widget.data.stock,
        parties: list,
        invoices: widget.data.invoices,
        payments: widget.data.payments,
        partyLastRates: widget.data.partyLastRates,
        nextInvoiceSeq: widget.data.nextInvoiceSeq,
      ),
    );
  }

  Future<void> _addPaymentDialog(JsonMap party) async {
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String mode = 'UPI';
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setSt) => AlertDialog(
          title: Text('Payment — ${party['name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (₹)')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: mode,
                items: const [
                  DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                  DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                  DropdownMenuItem(value: 'Bank', child: Text('Bank')),
                ],
                onChanged: (v) => setSt(() => mode = v ?? 'UPI'),
              ),
              TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'Notes')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final amount = double.tryParse(amtCtrl.text.trim()) ?? 0;
    if (amount <= 0) return;

    await widget.onSave(
      BusinessData(
        stock: widget.data.stock,
        parties: widget.data.parties,
        invoices: widget.data.invoices,
        payments: [
          {
            'id': 'pay_${DateTime.now().millisecondsSinceEpoch}',
            'partyId': party['id'],
            'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
            'amount': amount,
            'mode': mode,
            'note': noteCtrl.text.trim(),
          },
          ...widget.data.payments,
        ],
        partyLastRates: widget.data.partyLastRates,
        nextInvoiceSeq: widget.data.nextInvoiceSeq,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = widget.data.parties.where((p) {
      if (q.isEmpty) return true;
      return '${p['name'] ?? ''} ${p['phone'] ?? ''}'.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openPartyDialog(),
        icon: const Icon(Icons.create_new_folder_rounded),
        label: const Text('New Folder'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search party folder or phone...',
                prefixIcon: Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 84),
              itemCount: filtered.length,
              itemBuilder: (context, i) {
                final p = filtered[i];
                final id = p['id'].toString();
                final bal = widget.data.partyBalance(id);
                final billCount = widget.data.invoicesForParty(id).length;
                return SmoothReveal(
                  delayMs: i * 25,
                  child: Card(
                    child: ListTile(
                      onTap: () => _openPartyFolder(p),
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFFEF3C7),
                        child: Icon(Icons.folder_rounded, color: Color(0xFFD97706)),
                      ),
                      title: Text(p['name'].toString()),
                      subtitle: Text('$billCount Bills · Bal: ${fmtINR(bal)}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(icon: const Icon(Icons.payments), onPressed: () => _addPaymentDialog(p)),
                          IconButton(icon: const Icon(Icons.edit), onPressed: () => _openPartyDialog(existing: p)),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () => _deleteParty(p),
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
      ),
    );
  }
}
