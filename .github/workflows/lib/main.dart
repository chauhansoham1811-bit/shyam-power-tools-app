import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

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
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F172A)),
        scaffoldBackgroundColor: const Color(0xFFF1F5F9),
      ),
      home: const AuthGate(),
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
      backgroundColor: const Color(0xFF0F172A),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    kFirmName,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Sign in for crash-free cloud sync',
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      color: const Color(0xFFFEF2F2),
                      child: Text(_error!, style: const TextStyle(color: Colors.red)),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _loading ? null : _signIn,
                    child: Text(_loading ? 'Signing in...' : 'Sign In'),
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
  final List> stock;
  final List> parties;
  final List> invoices;
  final List> payments;
  final int nextInvoiceSeq;

  BusinessData({
    required this.stock,
    required this.parties,
    required this.invoices,
    required this.payments,
    required this.nextInvoiceSeq,
  });

  factory BusinessData.fromMap(Map<String, dynamic>? raw) {
    final map = raw ?? {};
    List> castList(dynamic v) {
      if (v is! List) return [];
      return v.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }

    final settings = map['settings'] is Map ? Map<String, dynamic>.from(map['settings'] as Map) : {};
    return BusinessData(
      stock: castList(map['stock']),
      parties: castList(map['parties']),
      invoices: castList(map['invoices']),
      payments: castList(map['payments']),
      nextInvoiceSeq: (settings['nextInvoiceSeq'] as num?)?.toInt() ?? 1,
    );
  }

  double partyOpening(String partyId) {
    final p = parties.firstWhere((e) => e['id'] == partyId, orElse: () => const {});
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
  final DocumentReference> _docRef =
      FirebaseFirestore.instance.doc(kDocPath);

  Future<void> _saveData(BusinessData data) async {
    final user = FirebaseAuth.instance.currentUser;
    await _docRef.set({
      'stock': data.stock,
      'parties': data.parties,
      'invoices': data.invoices,
      'payments': data.payments,
      'settings': {'nextInvoiceSeq': data.nextInvoiceSeq},
      'updatedBy': user?.email ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>>(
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
          appBar: AppBar(
            backgroundColor: const Color(0xFF0F172A),
            foregroundColor: Colors.white,
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(kFirmName, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Text('Live sync active', style: TextStyle(fontSize: 11, color: Colors.greenAccent)),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.logout),
                tooltip: 'Sign Out',
                onPressed: () => FirebaseAuth.instance.signOut(),
              ),
            ],
          ),
          body: pages[_tab],
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.dashboard), label: 'Dashboard'),
              NavigationDestination(icon: Icon(Icons.inventory_2), label: 'Stock'),
              NavigationDestination(icon: Icon(Icons.receipt_long), label: 'Billing'),
              NavigationDestination(icon: Icon(Icons.account_balance_wallet), label: 'Ledger'),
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
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            _KpiCard(title: 'Stock Value', value: fmtINR(stockValue), color: const Color(0xFF0F172A)),
            _KpiCard(title: 'Low Stock', value: '$lowStock', color: Colors.red.shade700),
            _KpiCard(title: 'Receivable', value: fmtINR(receivable), color: Colors.red.shade700),
            _KpiCard(title: 'Invoices', value: '${data.invoices.length}', color: Colors.green.shade700),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => onGoTab(2),
              icon: const Icon(Icons.add),
              label: const Text('New Invoice'),
            ),
            OutlinedButton.icon(
              onPressed: () => onGoTab(1),
              icon: const Icon(Icons.inventory),
              label: const Text('Manage Stock'),
            ),
            OutlinedButton.icon(
              onPressed: () => onGoTab(3),
              icon: const Icon(Icons.people),
              label: const Text('Party Ledger'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text('Recent Invoices', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        ...data.invoices.take(5).map(
          (inv) => Card(
            child: ListTile(
              title: Text('${inv['billNo']} — ${inv['partyName']}'),
              subtitle: Text('${inv['date'] ?? ''}'),
              trailing: Text(fmtINR((inv['grandTotal'] as num?) ?? 0),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ),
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
              child: Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
            ),
          ],
        ),
      ),
    );
  }
}

class StockTab extends StatelessWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  const StockTab({super.key, required this.data, required this.onSave});

  Future<void> _openStockDialog(BuildContext context, {Map<String, dynamic>? existing}) async {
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

    final list = List>.from(data.stock);
    final item = {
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

    await onSave(BusinessData(
      stock: list,
      parties: data.parties,
      invoices: data.invoices,
      payments: data.payments,
      nextInvoiceSeq: data.nextInvoiceSeq,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openStockDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Item'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: data.stock.length,
        itemBuilder: (context, i) {
          final s = data.stock[i];
          final qty = (s['qty'] as num?)?.toInt() ?? 0;
          final min = (s['minStock'] as num?)?.toInt() ?? 0;
          final isLow = qty <= min;
          return Card(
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
                  IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () => _openStockDialog(context, existing: s),
                  ),
                ],
              ),
            ),
          );
        },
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
  final List> _lines = [];
  final _discountCtrl = TextEditingController(text: '0');
  bool _saving = false;

  Future<void> _printInvoicePdf(Map<String, dynamic> inv) async {
    final doc = pw.Document();
    final items = (inv['items'] as List?) ?? [];
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(kFirmName, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
            pw.Text('$kFirmAddress | Mo: $kFirmPhones'),
            pw.Divider(),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Bill To: ${inv['partyName']}'),
                pw.Text('Bill No: ${inv['billNo']}  |  Date: ${inv['date']}'),
              ],
            ),
            pw.SizedBox(height: 12),
            pw.TableHelper.fromTextArray(
              headers: ['Item', 'Qty', 'Rate', 'Amount'],
              data: items
                  .map((e) => [
                        '${e['name']}',
                        '${e['qty']}',
                        '${e['rate']}',
                        '${e['amount']}',
                      ])
                  .toList(),
            ),
            pw.SizedBox(height: 12),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Invoice Total: ${fmtINR((inv['grandTotal'] as num?) ?? 0)}'),
                  pw.Text('Previous Balance: ${fmtINR((inv['previousBalance'] as num?) ?? 0)}'),
                  pw.Text('Net Payable: ${fmtINR((inv['netPayable'] as num?) ?? 0)}',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold)
