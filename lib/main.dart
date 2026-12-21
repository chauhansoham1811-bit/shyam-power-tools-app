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
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      border: OutlineInputBorder(),
                    ),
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
  final List<JsonMap> stock;
  final List<JsonMap> parties;
  final List<JsonMap> invoices;
  final List<JsonMap> payments;
  final int nextInvoiceSeq;

  BusinessData({
    required this.stock,
    required this.parties,
    required this.invoices,
    required this.payments,
    required this.nextInvoiceSeq,
  });

  factory BusinessData.fromMap(JsonMap? raw) {
    final map = raw ?? <String, dynamic>{};
    List<JsonMap> castList(dynamic v) {
      if (v is! List) return <JsonMap>[];
      return v.map((e) => JsonMap.from(e as Map)).toList();
    }

    final settings = map['settings'] is Map
        ? JsonMap.from(map['settings'] as Map)
        : <String, dynamic>{};
    return BusinessData(
      stock: castList(map['stock']),
      parties: castList(map['parties']),
      invoices: castList(map['invoices']),
      payments: castList(map['payments']),
      nextInvoiceSeq: (settings['nextInvoiceSeq'] as num?)?.toInt() ?? 1,
    );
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
          appBar: AppBar(
            backgroundColor: const Color(0xFF0F172A),
            foregroundColor: Colors.white,
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kFirmName,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  'Live sync active',
                  style: TextStyle(fontSize: 11, color: Colors.greenAccent),
                ),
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
              NavigationDestination(
                icon: Icon(Icons.account_balance_wallet),
                label: 'Ledger',
              ),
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
            _KpiCard(
              title: 'Stock Value',
              value: fmtINR(stockValue),
              color: const Color(0xFF0F172A),
            ),
            _KpiCard(title: 'Low Stock', value: '$lowStock', color: Colors.red.shade700),
            _KpiCard(
              title: 'Receivable',
              value: fmtINR(receivable),
              color: Colors.red.shade700,
            ),
            _KpiCard(
              title: 'Invoices',
              value: '${data.invoices.length}',
              color: Colors.green.shade700,
            ),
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
        const Text(
          'Recent Invoices',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 8),
        ...data.invoices.take(5).map(
          (inv) => Card(
            child: ListTile(
              title: Text('${inv['billNo']} — ${inv['partyName']}'),
              subtitle: Text('${inv['date'] ?? ''}'),
              trailing: Text(
                fmtINR((inv['grandTotal'] as num?) ?? 0),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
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

class StockTab extends StatelessWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  const StockTab({super.key, required this.data, required this.onSave});

  Future<void> _openStockDialog(BuildContext context, {JsonMap? existing}) async {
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
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Qty'),
              ),
              TextField(
                controller: minCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Min Stock'),
              ),
              TextField(
                controller: rateCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Sale Rate (₹)'),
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

    final list = List<JsonMap>.from(data.stock);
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

    await onSave(
      BusinessData(
        stock: list,
        parties: data.parties,
        invoices: data.invoices,
        payments: data.payments,
        nextInvoiceSeq: data.nextInvoiceSeq,
      ),
    );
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
  final List<JsonMap> _lines = <JsonMap>[];
  final _discountCtrl = TextEditingController(text: '0');
  bool _saving = false;

  Future<void> _printInvoicePdf(JsonMap inv) async {
    final doc = pw.Document();
    final items = (inv['items'] as List?) ?? const [];
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              kFirmName,
              style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
            ),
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
                  .map(
                    (e) => [
                      '${e['name']}',
                      '${e['qty']}',
                      '${e['rate']}',
                      '${e['amount']}',
                    ],
                  )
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
                  pw.Text(
                    'Net Payable: ${fmtINR((inv['netPayable'] as num?) ?? 0)}',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  Future<void> _saveInvoice() async {
    if (_selectedPartyId == null || _lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a party and add at least 1 item')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final party = widget.data.parties.firstWhere((p) => p['id'] == _selectedPartyId);
      final stockCopy = widget.data.stock.map((e) => JsonMap.from(e)).toList();
      double subtotal = 0;
      for (final line in _lines) {
        subtotal += (line['amount'] as num).toDouble();
        final idx = stockCopy.indexWhere((s) => s['id'] == line['itemId']);
        if (idx != -1) {
          final curQty = (stockCopy[idx]['qty'] as num?)?.toInt() ?? 0;
          final used = (line['qty'] as num?)?.toInt() ?? 0;
          stockCopy[idx]['qty'] = (curQty - used).clamp(0, 999999);
        }
      }

      final discount = double.tryParse(_discountCtrl.text.trim()) ?? 0;
      final grandTotal = (subtotal - discount).clamp(0, double.infinity).toDouble();
      final prevBal = widget.data.partyBalance(party['id'].toString());
      final billNo = 'SPT-${widget.data.nextInvoiceSeq.toString().padLeft(3, '0')}';

      final inv = <String, dynamic>{
        'id': 'inv_${DateTime.now().millisecondsSinceEpoch}',
        'billNo': billNo,
        'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
        'partyId': party['id'],
        'partyName': party['name'],
        'items': List<JsonMap>.from(_lines),
        'subtotal': subtotal,
        'discount': discount,
        'grandTotal': grandTotal,
        'previousBalance': prevBal,
        'netPayable': grandTotal + prevBal,
      };

      final invoicesCopy = [inv, ...widget.data.invoices];
      await widget.onSave(
        BusinessData(
          stock: stockCopy,
          parties: widget.data.parties,
          invoices: invoicesCopy,
          payments: widget.data.payments,
          nextInvoiceSeq: widget.data.nextInvoiceSeq + 1,
        ),
      );

      setState(() {
        _lines.clear();
        _discountCtrl.text = '0';
      });
      if (mounted) await _printInvoicePdf(inv);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
                DropdownButtonFormField<String>(
                  value: _selectedPartyId,
                  decoration: const InputDecoration(
                    labelText: 'Select Party',
                    border: OutlineInputBorder(),
                  ),
                  items: widget.data.parties
                      .map(
                        (p) => DropdownMenuItem(
                          value: p['id'].toString(),
                          child: Text(p['name'].toString()),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _selectedPartyId = v),
                ),
                const SizedBox(height: 8),
                Text('Previous Balance (incl. Opening): ${fmtINR(prevBal)}'),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: null,
                  hint: const Text('+ Add Stock Item to Bill'),
                  decoration: const InputDecoration(border: OutlineInputBorder()),
                  items: widget.data.stock
                      .map(
                        (s) => DropdownMenuItem(
                          value: s['id'].toString(),
                          child: Text('${s['name']} (${fmtINR((s['rate'] as num?) ?? 0)})'),
                        ),
                      )
                      .toList(),
                  onChanged: (id) {
                    if (id == null) return;
                    final s = widget.data.stock.firstWhere((e) => e['id'] == id);
                    final rate = (s['rate'] as num?)?.toDouble() ?? 0;
                    setState(() {
                      _lines.add({
                        'itemId': s['id'],
                        'sku': s['sku'],
                        'name': s['name'],
                        'qty': 1,
                        'rate': rate,
                        'amount': rate,
                      });
                    });
                  },
                ),
                const SizedBox(height: 10),
                ..._lines.map(
                  (l) => ListTile(
                    dense: true,
                    title: Text('${l['name']} x ${l['qty']}'),
                    trailing: Text(fmtINR((l['amount'] as num?) ?? 0)),
                  ),
                ),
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
                  onPressed: _saving ? null : _saveInvoice,
                  icon: const Icon(Icons.picture_as_pdf),
                  label: Text(_saving ? 'Saving...' : 'Save & Print PDF'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Saved Invoices',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        ...widget.data.invoices.map(
          (inv) => Card(
            child: ListTile(
              title: Text('${inv['billNo']} — ${inv['partyName']}'),
              subtitle: Text('${inv['date']} · ${fmtINR((inv['grandTotal'] as num?) ?? 0)}'),
              trailing: IconButton(
                icon: const Icon(Icons.print),
                onPressed: () => _printInvoicePdf(inv),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class LedgerTab extends StatelessWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  const LedgerTab({super.key, required this.data, required this.onSave});

  Future<void> _openPartyDialog(BuildContext context, {JsonMap? existing}) async {
    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone']?.toString() ?? '');
    final notesCtrl = TextEditingController(text: existing?['notes']?.toString() ?? '');
    final openingCtrl = TextEditingController(
      text: ((existing?['openingBalance'] as num?)?.toDouble() ?? 0).toString(),
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Add Party' : 'Edit Party & Opening Balance'),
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
                decoration: const InputDecoration(
                  labelText: 'Opening Balance / જૂની બાકી (₹)',
                  helperText: '+ for due, - for advance',
                ),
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

    final list = List<JsonMap>.from(data.parties);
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

    await onSave(
      BusinessData(
        stock: data.stock,
        parties: list,
        invoices: data.invoices,
        payments: data.payments,
        nextInvoiceSeq: data.nextInvoiceSeq,
      ),
    );
  }

  Future<void> _addPaymentDialog(BuildContext context, JsonMap party) async {
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Record Payment — ${party['name']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount (₹)'),
            ),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: 'Mode / Notes'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save Payment')),
        ],
      ),
    );
    if (ok != true) return;
    final amount = double.tryParse(amtCtrl.text.trim()) ?? 0;
    if (amount <= 0) return;

    final paymentsCopy = <JsonMap>[
      {
        'id': 'pay_${DateTime.now().millisecondsSinceEpoch}',
        'partyId': party['id'],
        'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
        'amount': amount,
        'mode': 'Cash/UPI',
        'note': noteCtrl.text.trim(),
      },
      ...data.payments,
    ];
    await onSave(
      BusinessData(
        stock: data.stock,
        parties: data.parties,
        invoices: data.invoices,
        payments: paymentsCopy,
        nextInvoiceSeq: data.nextInvoiceSeq,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openPartyDialog(context),
        icon: const Icon(Icons.person_add),
        label: const Text('Add Party'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: data.parties.length,
        itemBuilder: (context, i) {
          final p = data.parties[i];
          final id = p['id'].toString();
          final bal = data.partyBalance(id);
          final opening = data.partyOpening(id);
          return Card(
            child: ListTile(
              title: Text(p['name'].toString()),
              subtitle: Text('Opening: ${fmtINR(opening)} · ${p['phone'] ?? ''}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    fmtINR(bal),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: bal > 0 ? Colors.red : Colors.green.shade700,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.payments),
                    tooltip: 'Record Payment',
                    onPressed: () => _addPaymentDialog(context, p),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit),
                    tooltip: 'Edit Party',
                    onPressed: () => _openPartyDialog(context, existing: p),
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
