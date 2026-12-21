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
        cardTheme: CardThemeData(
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
        const Text('Recent Invoices', style: TextStyle(font
