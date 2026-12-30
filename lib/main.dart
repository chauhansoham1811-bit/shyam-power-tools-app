import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show FontFeature;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import 'core.dart';
import 'models.dart';
import 'pdf_engine.dart';
import 'tabs_dashboard_stock.dart';
import 'tabs_folders_payments.dart';
import 'tabs_targets.dart';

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

double _exact2(double val) => double.parse(val.toStringAsFixed(2));

String _cashCollectionId(String invId) => 'cash_bill_$invId';

bool _isCashWalkInBill(JsonMap inv) {
  if (BusinessData.isShopTransfer(inv)) return false;
  if (inv['isWalkIn'] == true || inv['isCashSale'] == true) return true;
  final pid = inv['partyId']?.toString() ?? '';
  return pid.isEmpty || pid == 'walk_in';
}

List<JsonMap> _syncCashCollectionPayments(
  List<JsonMap> payments,
  JsonMap inv, {
  required bool active,
}) {
  final payId = _cashCollectionId(inv['id'].toString());
  final filtered = payments.where((p) => p['id']?.toString() != payId).toList();
  if (!active || BusinessData.isCancelled(inv) || !_isCashWalkInBill(inv)) {
    return filtered;
  }
  final amt = _exact2((inv['grandTotal'] as num?)?.toDouble() ?? 0);
  if (amt <= 0) return filtered;
  final nowMs = DateTime.now().millisecondsSinceEpoch;
  final entry = <String, dynamic>{
    'id': payId,
    'partyId': 'walk_in',
    'partyName': '${inv['partyName'] ?? 'Cash Customer'} (Cash Bill)',
    'billNo': inv['billNo']?.toString() ?? '',
    'linkedInvoiceId': inv['id'].toString(),
    'isCashBillCollection': true,
    'amount': amt,
    'mode': 'Cash',
    'date': inv['date']?.toString() ??
        DateFormat('yyyy-MM-dd').format(todayDateOnly()),
    'note': 'Auto-credited from Cash Bill ${inv['billNo'] ?? ''}',
    'createdAtMs': inv['createdAtMs'] ?? nowMs,
    'updatedAtMs': nowMs,
  };
  return [entry, ...filtered];
}

Future<void> _commitBatchedWrites(
  FirebaseFirestore db,
  List<void Function(WriteBatch)> ops,
) async {
  if (ops.isEmpty) return;
  const chunkSize = 450;
  for (int i = 0; i < ops.length; i += chunkSize) {
    final batch = db.batch();
    for (final op in ops.sublist(i, math.min(i + chunkSize, ops.length))) {
      op(batch);
    }
    await batch.commit().timeout(const Duration(seconds: 6));
  }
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
          backgroundColor: Colors.transparent,
          foregroundColor: kInkDark,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
        dialogTheme: DialogTheme(
          backgroundColor: Colors.white.withOpacity(0.97),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: kSkyBorder, width: 1.2),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: kInkDark.withOpacity(0.92),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        cardTheme: CardTheme(
          elevation: 0,
          color: kSurfaceWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: kSkyBorder, width: 0.9),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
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
            borderSide: const BorderSide(color: kSkyPrimary, width: 1.6),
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

class _SplashGateState extends State<SplashGate>
    with SingleTickerProviderStateMixin {
  bool _done = false;
  late final AnimationController _animCtrl;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _fade = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic),
    );
    _animCtrl.forward();
    Future.delayed(const Duration(milliseconds: 480), () {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return const UpdateGate();
    return Scaffold(
      body: AmbientGlassBackground(
        child: Center(
          child: FadeTransition(
            opacity: _fade,
            child: ScaleTransition(
              scale: _scale,
              child: GlassSurface(
                radius: 28,
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF38BDF8), kSkyDark],
                        ),
                      ),
                      child: const Icon(Icons.handyman_rounded,
                          size: 44, color: Colors.white),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      kFirmName,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: kInkDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Billing Suite',
                      style: TextStyle(
                        color: kSkyDark,
                        fontWeight: FontWeight.w600,
                      ),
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

class UpdateGate extends StatelessWidget {
  const UpdateGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<JsonMap>>(
      stream: FirebaseFirestore.instance.doc(kMetaDocPath).snapshots(),
      builder: (context, snap) {
        final meta = snap.data?.data() ?? const <String, dynamic>{};
        final minVer =
            (meta['minVersionCode'] as num?)?.toInt() ?? kAppVersionCode;
        final apkUrl = meta['apkUrl']?.toString().trim() ?? '';
        final notes = meta['releaseNotes']?.toString().trim() ??
            'A mandatory new update is available. Please install it to continue using the app.';

        if (minVer > kAppVersionCode) {
          return Scaffold(
            body: AmbientGlassBackground(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: GlassSurface(
                    radius: 28,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(Icons.system_update_rounded,
                            size: 54, color: kSkyDark),
                        const SizedBox(height: 12),
                        const Text(
                          'Mandatory Update Required',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: kInkDark,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Installed: v$kAppVersionCode · Required: v$minVer',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: kSkyDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(notes, textAlign: TextAlign.center),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: kSkyPrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: apkUrl.isEmpty
                              ? null
                              : () => launchUrl(
                                    Uri.parse(apkUrl),
                                    mode: LaunchMode.externalApplication,
                                  ),
                          icon: const Icon(Icons.download_rounded),
                          label: const Text('Download & Install Update'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        return const AuthGate();
      },
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting &&
            !SessionState.papaDirectSession) {
          return const GlassShimmerLoading();
        }
        if (snap.data != null || SessionState.papaDirectSession) {
          final isOwner = snap.data != null && !SessionState.papaDirectSession;
          return HomeShell(
            roleLabel: isOwner ? 'OWNER' : kPapaUid,
            onSignOut: () async {
              SessionState.papaDirectSession = false;
              await FirebaseAuth.instance.signOut();
              if (mounted) setState(() {});
            },
          );
        }
        return LoginScreen(
          onPapaLogin: () =>
              setState(() => SessionState.papaDirectSession = true),
        );
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  final VoidCallback onPapaLogin;
  const LoginScreen({super.key, required this.onPapaLogin});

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
    if (!v.contains('@')) return kDefaultEmail;
    return raw.trim();
  }

  Future<void> _signIn() async {
    CounterFeedback.tapLight();
    final rawUid = _uidCtrl.text.trim();
    final pass = _passCtrl.text;
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });

    if (rawUid.toUpperCase() == kPapaUid && pass == kPapaPass) {
      try {
        await FirebaseAuth.instance.signInAnonymously();
      } catch (_) {}
      CounterFeedback.billSaved();
      widget.onPapaLogin();
      return;
    }

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _resolveEmail(rawUid),
        password: pass,
      );
    } on FirebaseAuthException catch (e) {
      CounterFeedback.warningMedium();
      setState(() => _error = e.message ?? 'Authentication failed');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    CounterFeedback.tapLight();
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });
    try {
      final email = _resolveEmail(_uidCtrl.text);
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      setState(() => _info = 'Password reset link sent to $email.');
    } on FirebaseAuthException catch (e) {
      setState(
        () => _error = e.message ?? 'Failed to send password reset link.',
      );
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
      body: AmbientGlassBackground(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: GlassSurface(
              radius: 28,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF38BDF8), kSkyDark],
                          ),
                        ),
                        child: const Icon(Icons.handyman_rounded,
                            color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              kFirmName,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: kInkDark,
                              ),
                            ),
                            Text(
                              'Secure Vault Sign-In',
                              style: TextStyle(
                                color: kSkyDark,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(_error!,
                          style: const TextStyle(color: Colors.redAccent)),
                    ),
                  if (_info != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        _info!,
                        style: const TextStyle(
                          color: Color(0xFF047857),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  TextField(
                    controller: _uidCtrl,
                    decoration: const InputDecoration(
                      labelText: 'User ID (or Email)',
                      hintText: 'soham or OWNER1981',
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
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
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
    );
  }
}

class HomeShell extends StatefulWidget {
  final String roleLabel;
  final Future<void> Function() onSignOut;

  const HomeShell({
    super.key,
    required this.roleLabel,
    required this.onSignOut,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  int _inFlightSaves = 0;
  bool _pinUnlocked = false;
  bool _migrating = false;
  int _localPendingSync = 0;
  String? _lastNotifiedDay;
  Future<void> _saveQueue = Future<void>.value();
  final String _deviceId =
      'dev_${DateTime.now().millisecondsSinceEpoch % 100000}';
  final _db = FirebaseFirestore.instance;
  late final DocumentReference<JsonMap> _docRef = _db.doc(kDocPath);

  bool get _saving => _inFlightSaves > 0;

  BusinessData _withLog(BusinessData d, String action) {
    final nowIso = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
    final nextLogs = [
      {'time': nowIso, 'action': action, 'by': widget.roleLabel},
      ...d.activityLogs.take(49),
    ];
    return d.copyWith(activityLogs: nextLogs);
  }

  void _toastUndo(String label, BusinessData previous, BusinessData current) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label removed.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => _save(previous, previousData: current),
        ),
      ),
    );
  }

  void _scheduleLegacyMigration(
    BusinessData legacyData,
    List<JsonMap> stockSub,
    List<JsonMap> invSub,
  ) {
    if (_migrating || legacyData.subcollectionsMigrated) return;
    if (stockSub.isNotEmpty || invSub.isNotEmpty) return;
    if (legacyData.stock.isEmpty && legacyData.invoices.isEmpty) return;

    _migrating = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final ops = <void Function(WriteBatch)>[];
        for (final s in legacyData.stock) {
          final id = s['id']?.toString() ??
              'item_${DateTime.now().microsecondsSinceEpoch}';
          final ref = _docRef.collection(kStockCol).doc(id);
          ops.add((b) => b.set(ref, {...s, 'id': id}));
        }
        for (final inv in legacyData.invoices) {
          final id = inv['id']?.toString() ??
              'inv_${DateTime.now().microsecondsSinceEpoch}';
          final ref = _docRef.collection(kInvoicesCol).doc(id);
          ops.add((b) => b.set(ref, {...inv, 'id': id}));
        }
        await _commitBatchedWrites(_db, ops);
        await _docRef.set({
          'settings': {
            'nextInvoiceSeq': legacyData.nextInvoiceSeq,
            'nextShopSeq': legacyData.nextShopSeq,
            'activeDeviceId': legacyData.activeDeviceId.isEmpty
                ? _deviceId
                : legacyData.activeDeviceId,
            'muteSound': legacyData.muteSound,
            'appPin': legacyData.appPin,
            'lastBackupDate': legacyData.lastBackupDate,
            'lastSyncTime':
                DateFormat('dd MMM, hh:mm a').format(DateTime.now()),
            'pendingSyncCount': 0,
            'subcollectionsMigrated': true,
          },
          'stock': FieldValue.delete(),
          'invoices': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (_) {
      } finally {
        _migrating = false;
      }
    });
  }

  Future<bool> _save(
    BusinessData next, {
    BusinessData? previousData,
    bool wipeAll = false,
  }) {
    final completer = Completer<bool>();
    _saveQueue = _saveQueue.then((_) async {
      final ok = await _executeSave(
        next,
        previousData: previousData,
        wipeAll: wipeAll,
      );
      if (!completer.isCompleted) completer.complete(ok);
    }).catchError((_) {
      if (!completer.isCompleted) completer.complete(false);
    });
    return completer.future;
  }

  void _saveFast(BusinessData next, {BusinessData? previousData}) {
    unawaited(_save(next, previousData: previousData));
  }

  Future<bool> _executeSave(
    BusinessData next, {
    BusinessData? previousData,
    bool wipeAll = false,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null && !SessionState.papaDirectSession) return false;
    if (mounted) {
      setState(() => _inFlightSaves++);
    } else {
      _inFlightSaves++;
    }
    try {
      final owner =
          next.ownerUid.isEmpty ? (user?.uid ?? kPapaUid) : next.ownerUid;
      final devId =
          next.activeDeviceId.isEmpty ? _deviceId : next.activeDeviceId;
      final syncStamp = DateFormat('dd MMM, hh:mm a').format(DateTime.now());
      final normalized = next.copyWith(
        ownerUid: owner,
        activeDeviceId: devId,
        lastSyncTime: syncStamp,
        pendingSyncCount: 0,
      );

      final ops = <void Function(WriteBatch)>[];

      if (wipeAll) {
        final stockSnap = await _docRef
            .collection(kStockCol)
            .get()
            .timeout(const Duration(seconds: 6));
        for (final doc in stockSnap.docs) {
          ops.add((b) => b.delete(doc.reference));
        }
        final invSnap = await _docRef
            .collection(kInvoicesCol)
            .get()
            .timeout(const Duration(seconds: 6));
        for (final doc in invSnap.docs) {
          ops.add((b) => b.delete(doc.reference));
        }
      } else {
        final prevStockById = {
          for (final s in (previousData?.stock ?? const <JsonMap>[]))
            s['id'].toString(): s
        };
        final nextStockById = {
          for (final s in normalized.stock) s['id'].toString(): s
        };
        for (final entry in nextStockById.entries) {
          final prev = prevStockById[entry.key];
          final cur = entry.value;
          if (prev == null ||
              prev['updatedAtMs'] != cur['updatedAtMs'] ||
              prev['qty'] != cur['qty'] ||
              prev['rate'] != cur['rate'] ||
              prev['name'] != cur['name']) {
            final ref = _docRef.collection(kStockCol).doc(entry.key);
            ops.add((b) => b.set(ref, cur));
          }
        }
        for (final oldId in prevStockById.keys) {
          if (!nextStockById.containsKey(oldId)) {
            final ref = _docRef.collection(kStockCol).doc(oldId);
            ops.add((b) => b.delete(ref));
          }
        }

        final prevInvById = {
          for (final i in (previousData?.invoices ?? const <JsonMap>[]))
            i['id'].toString(): i
        };
        final nextInvById = {
          for (final i in normalized.invoices) i['id'].toString(): i
        };
        for (final entry in nextInvById.entries) {
          final prev = prevInvById[entry.key];
          final cur = entry.value;
          if (prev == null ||
              prev['updatedAtMs'] != cur['updatedAtMs'] ||
              prev['status'] != cur['status'] ||
              prev['grandTotal'] != cur['grandTotal']) {
            final ref = _docRef.collection(kInvoicesCol).doc(entry.key);
            ops.add((b) => b.set(ref, cur));
          }
        }
        for (final oldId in prevInvById.keys) {
          if (!nextInvById.containsKey(oldId)) {
            final ref = _docRef.collection(kInvoicesCol).doc(oldId);
            ops.add((b) => b.delete(ref));
          }
        }
      }

      await _commitBatchedWrites(_db, ops);
      await _docRef.set({
        ...normalized.toDocMetaMap(keepLegacyArrays: false),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 6));
      _localPendingSync = 0;
      return true;
    } on TimeoutException {
      _localPendingSync++;
      return true;
    } catch (_) {
      _localPendingSync++;
      return false;
    } finally {
      _inFlightSaves = math.max(0, _inFlightSaves - 1);
      if (mounted) setState(() {});
    }
  }

  Future<bool> _verifyPinIfSet(BuildContext context, BusinessData d) async {
    if (d.appPin.isEmpty) return true;
    final ctrl = TextEditingController();
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Enter App PIN'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(labelText: 'PIN'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Verify'),
          ),
        ],
      ),
    );
    final entered = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true && entered == d.appPin) return true;
    if (ok == true && context.mounted) {
      CounterFeedback.warningMedium();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wrong PIN!')),
      );
    }
    return false;
  }

  Future<bool> _confirmCashCollectionWarning(
    BuildContext context, {
    required String billNo,
    required String partyName,
    required double amount,
    required bool isEdit,
  }) async {
    CounterFeedback.warningMedium();
    final res = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(
          isEdit
              ? 'Cash Collection Notice · $billNo'
              : 'Cash Collection Warning · $billNo',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isEdit
                  ? 'This is a Cash / Walk-in invoice for "$partyName". Any amount update will automatically adjust Daily Collection (${fmtINR(amount)}) and keep existing party ledger balances untouched.'
                  : 'This Cash / Walk-in bill (${fmtINR(amount)}) will be credited directly to Daily Collection. No party folder will be created and no edit/adjustment applies after posting.',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: const Text(
                '• Watermark: CASH PAID\n• Folder: None (Walk-in only)\n• Ledger: Existing balances unchanged',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF92400E),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Review Bill'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB45309),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(isEdit ? 'Proceed & Update' : 'Confirm & Post Cash'),
          ),
        ],
      ),
    );
    return res == true;
  }

  List<JsonMap> _restoreStockFromInvoice(
    List<JsonMap> currentStock,
    JsonMap inv,
  ) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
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
        map[id]!['updatedAtMs'] = nowMs;
      }
    }
    return map.values.toList();
  }

  List<JsonMap> _deductStockForInvoice(
    List<JsonMap> currentStock,
    JsonMap inv,
  ) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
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
        map[id]!['qty'] = (cur - qty).clamp(0, 999999);
        map[id]!['updatedAtMs'] = nowMs;
      }
    }
    return map.values.toList();
  }

  Future<void> _reopenCancelledInvoice(
    BuildContext context,
    BusinessData d,
    JsonMap inv,
  ) async {
    if (!BusinessData.isCancelled(inv)) return;
    final okPin = await _verifyPinIfSet(context, d);
    if (!okPin || !context.mounted) return;

    final isShop = BusinessData.isShopTransfer(inv);
    final isCash = _isCashWalkInBill(inv);
    final reasonCtrl = TextEditingController(text: 'Cancelled by mistake');
    final confirm = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Re-open ${inv['billNo']}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isShop
                  ? 'This will reactivate ${inv['billNo']} (Shop Transfer) and re-deduct Godown stock.'
                  : (isCash
                      ? 'This will reactivate Cash Bill ${inv['billNo']}, re-credit Daily Collection, and re-deduct stock.'
                      : 'This will reactivate ${inv['billNo']} (${inv['partyName']}), add it back to ledger, and re-deduct item stock.'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(labelText: 'Re-open Reason'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Re-open'),
          ),
        ],
      ),
    );
    final reason = reasonCtrl.text.trim();
    reasonCtrl.dispose();
    if (confirm != true) return;

    final nextStock = _deductStockForInvoice(d.stock, inv);
    final nowIso = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final reopenedInv = {
      ...inv,
      'status': 'active',
      'reopenedAt': nowIso,
      'reopenedReason': reason,
      'updatedAtMs': nowMs,
    };
    final nextInvoices =
        d.invoices.map((e) => e['id'] == inv['id'] ? reopenedInv : e).toList();
    final nextPayments = _syncCashCollectionPayments(
      d.payments,
      reopenedInv,
      active: true,
    );

    _saveFast(
      _withLog(
        d.copyWith(
          stock: nextStock,
          invoices: nextInvoices,
          payments: nextPayments,
        ),
        'Re-opened ${inv['billNo']}${reason.isNotEmpty ? ' ($reason)' : ''}',
      ),
      previousData: d,
    );
    CounterFeedback.billSaved();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${inv['billNo']} is active again.')),
      );
    }
  }

  Future<void> _permanentDeleteCancelled(
    BuildContext context,
    BusinessData d,
    JsonMap inv,
  ) async {
    if (!BusinessData.isCancelled(inv)) return;
    final okPin = await _verifyPinIfSet(context, d);
    if (!okPin || !context.mounted) return;
    CounterFeedback.warningMedium();
    final confirm = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Permanently Delete?'),
        content: Text(
          'Permanently remove cancelled record ${inv['billNo']} (${inv['partyName']})? Linked cash collection entries will remain excluded.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Delete Forever'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final nextInvoices =
        d.invoices.where((e) => e['id'] != inv['id']).toList();
    final nextPayments = _syncCashCollectionPayments(
      d.payments,
      inv,
      active: false,
    );
    _saveFast(
      _withLog(
        d.copyWith(invoices: nextInvoices, payments: nextPayments),
        'Permanently deleted cancelled ${inv['billNo']}',
      ),
      previousData: d,
    );
    CounterFeedback.billSaved();
  }

  void _showOwnShopFolderSheet(
    BuildContext context,
    BusinessData d, {
    required Future<void> Function(JsonMap, String) onCancel,
    required Future<void> Function(JsonMap) onReopen,
    required Future<void> Function(JsonMap) onEdit,
    required Future<void> Function(JsonMap) onDeleteCancelled,
  }) {
    final shopChallans =
        d.invoices.where((i) => BusinessData.isShopTransfer(i)).toList();
    final activeChallans =
        shopChallans.where((i) => !BusinessData.isCancelled(i)).toList();
    final totalQty = activeChallans.fold<int>(0, (s, i) {
      final items = (i['items'] as List?) ?? const [];
      return s +
          items.fold<int>(
              0, (q, e) => q + (((e as Map)['qty'] as num?)?.toInt() ?? 0));
    });
    final totalVal = activeChallans.fold<double>(
      0,
      (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0),
    );

    showGlassSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetCtx).size.height * 0.88,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
                child: Row(
                  children: [
                    const Icon(Icons.storefront_rounded,
                        color: Color(0xFF047857)),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            kShopPartyName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: kInkDark,
                            ),
                          ),
                          Text(
                            'Permanent Folder · Cannot be deleted',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF047857),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Active Challans',
                              style:
                                  TextStyle(fontSize: 11, color: kInkMuted)),
                          Text('${activeChallans.length} · $totalQty pcs',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF047857))),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('Total Wholesale Value',
                              style:
                                  TextStyle(fontSize: 11, color: kInkMuted)),
                          Text(fmtINR(totalVal),
                              style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF047857))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      _openCreateInvoiceSheet(
                        context,
                        d,
                        shopTransferMode: true,
                      );
                    },
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('New Shop Transfer Challan (SHP)'),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: shopChallans.isEmpty
                    ? const GlassEmptyState(
                        icon: Icons.local_shipping_rounded,
                        title: 'No Shop Challans Yet',
                        subtitle:
                            'All Godown → Retail Shop transfers appear here.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(14, 2, 14, 18),
                        itemCount: shopChallans.length,
                        itemBuilder: (_, i) {
                          final inv = shopChallans[i];
                          final cancelled = BusinessData.isCancelled(inv);
                          final items = (inv['items'] as List?) ?? const [];
                          final qty = items.fold<int>(
                              0,
                              (s, e) =>
                                  s + (((e as Map)['qty'] as num?)?.toInt() ?? 0));
                          final amt =
                              (inv['grandTotal'] as num?)?.toDouble() ?? 0;

                          return Container(
                            margin: const EdgeInsets.symmetric(vertical: 3.5),
                            padding: const EdgeInsets.fromLTRB(12, 9, 6, 4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: cancelled
                                    ? const Color(0xFFFECACA)
                                    : const Color(0xFF6EE7B7),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${inv['billNo']} · ${inv['date']}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          decoration: cancelled
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      fmtINR(amt),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: cancelled
                                            ? kInkMuted
                                            : const Color(0xFF047857),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  '${items.length} item(s) · $qty pcs${(inv['biltyNo']?.toString().isNotEmpty ?? false) ? ' · ${inv['biltyNo']}' : ''}',
                                  style: const TextStyle(
                                      fontSize: 11.5, color: kInkMuted),
                                ),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.preview_rounded,
                                          size: 19, color: kSkyDark),
                                      onPressed: () =>
                                          openInvoicePreviewDialog(
                                              sheetCtx, inv),
                                    ),
                                    if (!cancelled)
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(Icons.edit_outlined,
                                            size: 19, color: kSkyPrimary),
                                        onPressed: () {
                                          Navigator.of(sheetCtx).pop();
                                          onEdit(inv);
                                        },
                                      ),
                                    if (cancelled) ...[
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(Icons.restore_rounded,
                                            size: 19,
                                            color: Color(0xFF047857)),
                                        onPressed: () {
                                          Navigator.of(sheetCtx).pop();
                                          onReopen(inv);
                                        },
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(
                                            Icons.delete_forever_rounded,
                                            size: 19,
                                            color: Colors.redAccent),
                                        onPressed: () {
                                          Navigator.of(sheetCtx).pop();
                                          onDeleteCancelled(inv);
                                        },
                                      ),
                                    ] else
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(Icons.block_rounded,
                                            size: 19, color: Colors.redAccent),
                                        onPressed: () {
                                          Navigator.of(sheetCtx).pop();
                                          onCancel(
                                              inv, 'Cancelled from Shop Folder');
                                        },
                                      ),
                                  ],
                                ),
                              ],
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

  Future<void> _resetEntireAppDialog(
    BuildContext context,
    BusinessData d,
  ) async {
    final passCtrl = TextEditingController();
    final step1 = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Reset Entire App'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Warning: This will permanently wipe all bills, shop challans, stock, parties, payments, credit notes, purchase logs, drafts, and history.\n\nEnter your account password to continue:',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Account Password',
                prefixIcon: Icon(Icons.lock_outline),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Verify Password'),
          ),
        ],
      ),
    );
    final enteredPass = passCtrl.text;
    passCtrl.dispose();
    if (step1 != true || !context.mounted) return;

    final user = FirebaseAuth.instance.currentUser;
    bool verified = false;
    if (!SessionState.papaDirectSession && user != null && user.email != null) {
      try {
        final cred = EmailAuthProvider.credential(
          email: user.email!,
          password: enteredPass,
        );
        await user.reauthenticateWithCredential(cred);
        verified = true;
      } catch (_) {}
    } else if (enteredPass == kPapaPass) {
      verified = true;
    }

    if (!verified) {
      CounterFeedback.warningMedium();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Incorrect password. Reset cancelled.')),
        );
      }
      return;
    }

    CounterFeedback.warningMedium();
    final step2 = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Final Confirmation'),
        content: const Text(
          'All data will be permanently deleted and numbering will reset to SPT-0001 / SHP-0001. Proceed?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Wipe Everything'),
          ),
        ],
      ),
    );
    if (step2 != true) return;

    final wiped = BusinessData(
      stock: const [],
      parties: const [],
      invoices: const [],
      quotations: const [],
      payments: const [],
      creditNotes: const [],
      stockAdjustments: const [],
      purchaseLogs: const [],
      activityLogs: [
        {
          'time': DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now()),
          'action': 'Entire app reset to factory state',
          'by': widget.roleLabel,
        }
      ],
      partyLastRates: const {},
      monthlyTargets: const {},
      nextInvoiceSeq: 1,
      nextShopSeq: 1,
      ownerUid: d.ownerUid,
      activeDeviceId: _deviceId,
      muteSound: d.muteSound,
      appPin: d.appPin,
      lastBackupDate: '',
      subcollectionsMigrated: true,
    );
    await _save(wiped, previousData: d, wipeAll: true);
    CounterFeedback.billSaved();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('App has been completely reset.')),
      );
    }
  }

  Future<void> _pushUpdateDialog(BuildContext context) async {
    final snap = await _db.doc(kMetaDocPath).get();
    final meta = snap.data() ?? const <String, dynamic>{};
    final verCtrl = TextEditingController(
      text: ((meta['minVersionCode'] as num?)?.toInt() ?? kAppVersionCode)
          .toString(),
    );
    final urlCtrl =
        TextEditingController(text: meta['apkUrl']?.toString() ?? '');
    final notesCtrl = TextEditingController(
      text: meta['releaseNotes']?.toString() ??
          'New update is ready. Please install to continue.',
    );

    if (!context.mounted) {
      verCtrl.dispose();
      urlCtrl.dispose();
      notesCtrl.dispose();
      return;
    }
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Push Mandatory Update'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Current App Version: v$kAppVersionCode',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: kSkyDark,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: verCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Required Version Code (e.g. 2)',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'Direct APK Download URL',
                  hintText: 'https://github.com/.../app-release.apk',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Release Notes'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Publish Update'),
          ),
        ],
      ),
    );
    final nextVer =
        (int.tryParse(verCtrl.text.trim()) ?? kAppVersionCode).clamp(1, 9999);
    final apkUrl = urlCtrl.text.trim();
    final releaseNotes = notesCtrl.text.trim();
    verCtrl.dispose();
    urlCtrl.dispose();
    notesCtrl.dispose();
    if (ok != true) return;
    await _db.doc(kMetaDocPath).set({
      'minVersionCode': nextVer,
      'apkUrl': apkUrl,
      'releaseNotes': releaseNotes,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    CounterFeedback.billSaved();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Mandatory update v$nextVer published.')),
      );
    }
  }

  void _syncAlerts(BusinessData d) {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    if (_lastNotifiedDay == today) return;
    _lastNotifiedDay = today;

    final todaySales = d.invoices
        .where((i) =>
            !BusinessData.isCancelled(i) &&
            !BusinessData.isShopTransfer(i) &&
            i['date'] == today)
        .fold<double>(
            0, (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));
    final todayPaid = d.payments
        .where((p) => p['date'] == today)
        .fold<double>(0, (s, p) => s + ((p['amount'] as num?)?.toDouble() ?? 0));
    final overdue = d.overdueInvoices21Days();

    NotificationService.instance.scheduleMidnightSummary(
      todaySales: todaySales,
      todayCollection: todayPaid,
      overdueCount: overdue.length,
    );

    if (overdue.isNotEmpty) {
      final sample = overdue
          .take(2)
          .map((e) => '${e['partyName']} (${e['billNo']})')
          .join(', ');
      NotificationService.instance.notifyOverdue21Days(overdue.length, sample);
    }
  }

  Future<void> _openAfterPop(
    BuildContext sheetCtx,
    VoidCallback action,
  ) async {
    await Navigator.of(sheetCtx).maybePop();
    await Future.delayed(const Duration(milliseconds: 100));
    if (mounted) action();
  }

  void _showMoreSheet(BuildContext context, BusinessData data) {
    showGlassSheet(
      context: context,
      isScrollControlled: true,
      builder: (moreCtx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: kSkyBorder,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                secondary: Icon(
                  data.muteSound
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  color: kSkyDark,
                ),
                title: const Text('Mute Counter Sound'),
                subtitle: const Text('Turn off save and warning sounds'),
                value: data.muteSound,
                onChanged: (val) async {
                  CounterFeedback.soundEnabled = !val;
                  await Navigator.of(moreCtx).maybePop();
                  _saveFast(data.copyWith(muteSound: val), previousData: data);
                },
              ),
              ListTile(
                leading: const Icon(Icons.local_shipping_rounded,
                    color: Color(0xFF047857)),
                title: const Text('New Shop Transfer Challan (SHP)'),
                subtitle: const Text('Godown → Own Retail Shop'),
                onTap: () => _openAfterPop(
                  moreCtx,
                  () => _openCreateInvoiceSheet(
                    context,
                    data,
                    shopTransferMode: true,
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline_rounded, color: kSkyDark),
                title: Text(
                  data.appPin.isEmpty
                      ? 'Set App Lock PIN'
                      : 'Change / Remove PIN',
                ),
                onTap: () => _openAfterPop(
                  moreCtx,
                  () => _setPinDialog(context, data),
                ),
              ),
              ListTile(
                leading:
                    const Icon(Icons.request_quote_outlined, color: kSkyDark),
                title: Text(
                  'Quotations / Drafts (${data.quotations.length})',
                ),
                subtitle: const Text('1-Click Convert to Final Invoice'),
                onTap: () => _openAfterPop(
                  moreCtx,
                  () => _showQuotationsSheet(context, data),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.move_to_inbox_rounded,
                    color: Color(0xFF047857)),
                title: Text(
                  'Purchase / Inward History (${data.purchaseLogs.length})',
                ),
                onTap: () => _openAfterPop(
                  moreCtx,
                  () => _showPurchaseLogsSheet(context, data),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.history_rounded, color: kSkyDark),
                title: const Text('Activity Log (Audit History)'),
                onTap: () => _openAfterPop(
                  moreCtx,
                  () => _showActivityLogSheet(context, data),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.nights_stay_rounded, color: kSkyDark),
                title: const Text('Daily Closing & Overdue WhatsApp'),
                onTap: () => _openAfterPop(
                  moreCtx,
                  () => _showClosingSheet(context, data),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.download_for_offline_rounded,
                    color: kSkyDark),
                title: const Text('Export JSON Backup'),
                onTap: () => _openAfterPop(
                  moreCtx,
                  () => _shareJsonBackup(data),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.restore_rounded, color: kSkyDark),
                title: const Text('Restore JSON Backup'),
                onTap: () => _openAfterPop(
                  moreCtx,
                  () => _restoreJsonDialog(context, data),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.settings_backup_restore_rounded,
                    color: kSkyDark),
                title: const Text('Reset Bill / Challan Numbers'),
                onTap: () => _openAfterPop(
                  moreCtx,
                  () => _resetInvoiceSeqDialog(context, data),
                ),
              ),
              ListTile(
                leading:
                    const Icon(Icons.system_update_rounded, color: kSkyDark),
                title: const Text('Push Mandatory Update (Admin)'),
                onTap: () => _openAfterPop(
                  moreCtx,
                  () => _pushUpdateDialog(context),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.delete_sweep_rounded,
                    color: Colors.redAccent),
                title: const Text(
                  'Reset Entire App (Password Required)',
                  style: TextStyle(color: Colors.redAccent),
                ),
                onTap: () => _openAfterPop(
                  moreCtx,
                  () => _resetEntireAppDialog(context, data),
                ),
              ),
              ListTile(
                leading:
                    const Icon(Icons.logout_rounded, color: Colors.redAccent),
                title: const Text('Sign Out'),
                onTap: () async {
                  await Navigator.of(moreCtx).maybePop();
                  await widget.onSignOut();
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _setPinDialog(BuildContext context, BusinessData d) async {
    final ctrl = TextEditingController(text: d.appPin);
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('App Lock PIN'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(
            labelText: '4-6 Digit PIN (leave empty to disable)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Save PIN'),
          ),
        ],
      ),
    );
    final pin = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true) return;
    _saveFast(
      _withLog(
        d.copyWith(appPin: pin),
        pin.isEmpty ? 'App PIN disabled' : 'App PIN updated',
      ),
      previousData: d,
    );
  }

  void _showPurchaseLogsSheet(BuildContext context, BusinessData d) {
    showGlassSheet(
      context: context,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Purchase / Stock Inward History',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(sheetCtx).maybePop(),
                ),
              ],
            ),
            const Divider(),
            if (d.purchaseLogs.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('No purchase inward entries recorded yet.'),
              )
            else
              SizedBox(
                height: 320,
                child: ListView.builder(
                  itemCount: d.purchaseLogs.length,
                  itemBuilder: (_, i) {
                    final p = d.purchaseLogs[i];
                    return ListTile(
                      dense: true,
                      leading: const Icon(Icons.move_to_inbox_rounded,
                          color: Color(0xFF047857)),
                      title: Text(
                        '${p['itemName']} (+${p['qty']}) · ${fmtINR((p['total'] as num?) ?? 0)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${p['date']} · Rate: ${fmtINR((p['cost'] as num?) ?? 0)}${(p['supplier']?.toString().isNotEmpty ?? false) ? ' · ${p['supplier']}' : ''}${(p['billNo']?.toString().isNotEmpty ?? false) ? ' (#${p['billNo']})' : ''}',
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showActivityLogSheet(BuildContext context, BusinessData d) {
    showGlassSheet(
      context: context,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Activity Log',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(sheetCtx).maybePop(),
                ),
              ],
            ),
            const Divider(),
            if (d.activityLogs.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('No recent actions recorded.'),
              )
            else
              SizedBox(
                height: 300,
                child: ListView.builder(
                  itemCount: d.activityLogs.length,
                  itemBuilder: (_, i) {
                    final log = d.activityLogs[i];
                    return ListTile(
                      dense: true,
                      leading: const Icon(Icons.bolt_rounded, color: kSkyDark),
                      title: Text('${log['action']}'),
                      subtitle: Text(
                        '${log['time']}${(log['by'] ?? '').toString().isNotEmpty ? ' · ${log['by']}' : ''}',
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<JsonMap?> _convertDraftDirectToInvoice(
    BuildContext context,
    BusinessData d,
    JsonMap draft,
  ) async {
    final rawItems = ((draft['items'] as List?) ?? const [])
        .map((e) => JsonMap.from(e as Map))
        .toList();
    final cleanItems = rawItems
        .where((it) => ((it['qty'] as num?)?.toInt() ?? 0) > 0)
        .map((it) {
          final q = (it['qty'] as num?)?.toInt() ?? 0;
          final r = _exact2((it['rate'] as num?)?.toDouble() ?? 0);
          return {
            ...it,
            'qty': q,
            'rate': r,
            'amount': _exact2(q * r),
          };
        })
        .toList();

    if (cleanItems.isEmpty) {
      CounterFeedback.warningMedium();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Draft has no valid items with Qty > 0.'),
          ),
        );
      }
      return null;
    }

    final draftPartyId = draft['partyId']?.toString() ?? '';
    final draftPartyName = draft['partyName']?.toString().trim() ?? '';
    JsonMap matchedParty = const {};
    if (draftPartyId.isNotEmpty && draftPartyId != 'walk_in') {
      matchedParty = d.parties.firstWhere(
        (p) => p['id'].toString() == draftPartyId,
        orElse: () => const {},
      );
    }
    if (matchedParty.isEmpty && draftPartyName.isNotEmpty) {
      matchedParty = d.parties.firstWhere(
        (p) =>
            p['name'].toString().toLowerCase() == draftPartyName.toLowerCase(),
        orElse: () => const {},
      );
    }

    final isWalkIn = matchedParty.isEmpty;
    final finalPartyId = isWalkIn ? 'walk_in' : matchedParty['id'].toString();
    final finalPartyName = isWalkIn
        ? (draftPartyName.isNotEmpty ? draftPartyName : 'Cash Customer')
        : matchedParty['name'].toString();
    final finalPartyPhone = isWalkIn
        ? (draft['partyPhone']?.toString() ?? '')
        : (matchedParty['phone']?.toString() ?? '');

    final rawSum = cleanItems.fold<double>(
      0,
      (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0),
    );
    final discount = _exact2((draft['discount'] as num?)?.toDouble() ?? 0);
    final transport = _exact2((draft['transport'] as num?)?.toDouble() ?? 0);
    final billTotal =
        _exact2((rawSum - discount + transport).clamp(0.0, double.infinity));
    final prevBalance = isWalkIn
        ? 0.0
        : _exact2(d.partyBalance(finalPartyId).clamp(0.0, double.infinity));
    final netPayable = _exact2(billTotal + prevBalance);
    final billNo = 'SPT-${d.nextInvoiceSeq.toString().padLeft(4, '0')}';
    final todayIso = DateFormat('yyyy-MM-dd').format(todayDateOnly());
    final todayDisp = DateFormat('dd-MM-yyyy').format(todayDateOnly());

    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Convert to $billNo?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Party: $finalPartyName',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('Date: $todayDisp · ${cleanItems.length} item(s)'),
            const SizedBox(height: 6),
            Text('Bill Total: ${fmtINR(billTotal)}',
                style: const TextStyle(
                    fontWeight: FontWeight.w800, color: kSkyDark)),
            if (prevBalance > 0)
              Text('Net Payable (with prev due): ${fmtINR(netPayable)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            style:
                FilledButton.styleFrom(backgroundColor: const Color(0xFF059669)),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Confirm & Save Bill'),
          ),
        ],
      ),
    );
    if (confirmed != true) return null;

    if (isWalkIn && context.mounted) {
      final okCash = await _confirmCashCollectionWarning(
        context,
        billNo: billNo,
        partyName: finalPartyName,
        amount: billTotal,
        isEdit: false,
      );
      if (!okCash) return null;
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final JsonMap inv = {
      'id': 'inv_$nowMs',
      'createdAtMs': nowMs,
      'updatedAtMs': nowMs,
      'status': 'active',
      'docType': kDocTypeMarket,
      'billNo': billNo,
      'biltyNo': draft['biltyNo']?.toString() ?? '',
      'partyId': finalPartyId,
      'isWalkIn': isWalkIn,
      'isCashSale': isWalkIn,
      'partyName': finalPartyName,
      'partyPhone': finalPartyPhone,
      'date': todayIso,
      'items': cleanItems,
      'discount': discount,
      'transport': transport,
      'roundOff': 0.0,
      'grandTotal': billTotal,
      'previousBalance': prevBalance,
      'netPayable': netPayable,
    };

    final updatedStock = _deductStockForInvoice(d.stock, inv);
    final updatedRates = Map<String, JsonMap>.from(d.partyLastRates);
    if (!isWalkIn) {
      for (final it in cleanItems) {
        if (it['manual'] == true) continue;
        updatedRates['${finalPartyId}_${it['itemId']}'] = {'rate': it['rate']};
      }
    }

    final updatedParties = isWalkIn
        ? d.parties
        : (List<JsonMap>.from(d.parties)
          ..removeWhere((p) => p['id'].toString() == finalPartyId)
          ..insert(0, {...matchedParty, 'updatedAtMs': nowMs}));

    final nextPayments = _syncCashCollectionPayments(
      d.payments,
      inv,
      active: true,
    );

    final draftId = draft['id']?.toString();
    final updatedQuotes =
        d.quotations.where((e) => e['id']?.toString() != draftId).toList();

    _saveFast(
      _withLog(
        d.copyWith(
          stock: updatedStock,
          parties: updatedParties,
          invoices: [inv, ...d.invoices],
          payments: nextPayments,
          quotations: updatedQuotes,
          partyLastRates: updatedRates,
          nextInvoiceSeq: d.nextInvoiceSeq + 1,
        ),
        'Converted draft to $billNo for $finalPartyName (${fmtINR(billTotal)})',
      ),
      previousData: d,
    );
    CounterFeedback.billSaved();
    return inv;
  }

  void _showQuotationsSheet(BuildContext context, BusinessData initialData) {
    BusinessData currentData = initialData;
    String? busyDraftId;

    showGlassSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (innerCtx, setLocal) {
          final quotes = currentData.quotations;
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(innerCtx).size.height * 0.82,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Quotations / Drafts (${quotes.length})',
                            style: const TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                              color: kInkDark,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: busyDraftId != null
                              ? null
                              : () => Navigator.of(sheetCtx).maybePop(),
                        ),
                      ],
                    ),
                    const Divider(),
                    if (quotes.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            'No draft quotations saved.',
                            style: TextStyle(color: kInkMuted),
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: quotes.length,
                          itemBuilder: (_, i) {
                            final q = quotes[i];
                            final qId = q['id']?.toString() ?? 'idx_$i';
                            final isBusy = busyDraftId == qId;
                            final anyBusy = busyDraftId != null;
                            final itemCount =
                                ((q['items'] as List?) ?? const []).length;
                            final total =
                                (q['grandTotal'] as num?)?.toDouble() ?? 0;

                            return Container(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: kSkyBorder),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${q['partyName'] ?? 'Cash Customer'}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                            color: kInkDark,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Text(
                                        fmtINR(total),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                          color: kSkyDark,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    '${q['date'] ?? '-'} · $itemCount item(s)',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: kInkMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: FilledButton.icon(
                                          style: FilledButton.styleFrom(
                                            backgroundColor:
                                                const Color(0xFF059669),
                                            foregroundColor: Colors.white,
                                          ),
                                          onPressed: anyBusy
                                              ? null
                                              : () async {
                                                  setLocal(
                                                      () => busyDraftId = qId);
                                                  final createdInv =
                                                      await _convertDraftDirectToInvoice(
                                                    innerCtx,
                                                    currentData,
                                                    q,
                                                  );
                                                  if (createdInv == null) {
                                                    if (innerCtx.mounted) {
                                                      setLocal(() =>
                                                          busyDraftId = null);
                                                    }
                                                    return;
                                                  }
                                                  if (sheetCtx.mounted) {
                                                    await Navigator.of(sheetCtx)
                                                        .maybePop();
                                                  }
                                                  if (mounted &&
                                                      context.mounted) {
                                                    await openInvoicePreviewDialog(
                                                      context,
                                                      createdInv,
                                                    );
                                                  }
                                                },
                                          icon: const Icon(
                                              Icons.check_circle_rounded,
                                              size: 16),
                                          label: Text(
                                              isBusy ? '...' : 'Make Bill'),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      IconButton.filledTonal(
                                        style: IconButton.styleFrom(
                                            backgroundColor: kSkyTint),
                                        icon: const Icon(Icons.edit_outlined,
                                            size: 18, color: kSkyDark),
                                        onPressed: anyBusy
                                            ? null
                                            : () => _openAfterPop(
                                                  sheetCtx,
                                                  () => _openCreateInvoiceSheet(
                                                    context,
                                                    currentData,
                                                    initialDraft: q,
                                                  ),
                                                ),
                                      ),
                                      IconButton.filledTonal(
                                        style: IconButton.styleFrom(
                                            backgroundColor:
                                                const Color(0xFFFEF2F2)),
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: Colors.redAccent,
                                        ),
                                        onPressed: anyBusy
                                            ? null
                                            : () async {
                                                final nextQuotes = currentData
                                                    .quotations
                                                    .where((e) =>
                                                        e['id']?.toString() !=
                                                        qId)
                                                    .toList();
                                                final nextData = _withLog(
                                                  currentData.copyWith(
                                                      quotations: nextQuotes),
                                                  'Deleted draft for ${q['partyName'] ?? 'Cash'}',
                                                );
                                                _saveFast(nextData,
                                                    previousData: currentData);
                                                setLocal(() =>
                                                    currentData = nextData);
                                              },
                                      ),
                                    ],
                                  ),
                                ],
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
        },
      ),
    );
  }

  Future<void> _restoreJsonDialog(BuildContext context, BusinessData d) async {
    final ctrl = TextEditingController();
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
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
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    final rawText = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || rawText.isEmpty) return;
    try {
      final decoded = jsonDecode(rawText);
      if (decoded is! Map) throw const FormatException('Invalid JSON');
      final restored = BusinessData.fromMap(JsonMap.from(decoded));
      await _save(
        _withLog(
          restored.copyWith(
            ownerUid: d.ownerUid,
            activeDeviceId: _deviceId,
            subcollectionsMigrated: true,
          ),
          'Restored JSON backup (${restored.stock.length} SKUs)',
        ),
        previousData: d,
      );
      if (context.mounted) {
        CounterFeedback.billSaved();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup restored successfully.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        CounterFeedback.warningMedium();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid JSON backup format.')),
        );
      }
    }
  }

  Future<void> _shareJsonBackup(BusinessData d) async {
    final jsonStr = const JsonEncoder.withIndent('  ').convert(d.toJsonMap());
    final bytes = Uint8List.fromList(utf8.encode(jsonStr));
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'shyam_power_tools_backup_$stamp.json',
    );
    _saveFast(
      _withLog(d.copyWith(lastBackupDate: today), 'Exported JSON backup'),
      previousData: d,
    );
  }

  Future<void> _resetInvoiceSeqDialog(
    BuildContext context,
    BusinessData d,
  ) async {
    final ctrl = TextEditingController(text: d.nextInvoiceSeq.toString());
    final shpCtrl = TextEditingController(text: d.nextShopSeq.toString());
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Reset Bill / Challan Numbers'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Next Market Bill (SPT)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: shpCtrl,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Next Shop Challan (SHP)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    final nextSeq = (int.tryParse(ctrl.text.trim()) ?? 1).clamp(1, 9999999);
    final nextShp = (int.tryParse(shpCtrl.text.trim()) ?? 1).clamp(1, 9999999);
    ctrl.dispose();
    shpCtrl.dispose();
    if (ok != true) return;
    _saveFast(
      _withLog(
        d.copyWith(nextInvoiceSeq: nextSeq, nextShopSeq: nextShp),
        'Reset sequences to SPT-$nextSeq / SHP-$nextShp',
      ),
      previousData: d,
    );
  }

  Future<void> _editInvoiceMultiDialog(
    BuildContext context,
    BusinessData d,
    JsonMap oldInv,
  ) async {
    final isShop = BusinessData.isShopTransfer(oldInv);
    final isCash = _isCashWalkInBill(oldInv);
    DateTime selectedDate =
        parseStrictIsoDate(oldInv['date']?.toString() ?? '') ?? todayDateOnly();
    if (isFutureDate(selectedDate)) selectedDate = todayDateOnly();

    final biltyCtrl =
        TextEditingController(text: oldInv['biltyNo']?.toString() ?? '');
    final discCtrl = TextEditingController(text: '${oldInv['discount'] ?? 0}');
    final transCtrl =
        TextEditingController(text: '${oldInv['transport'] ?? 0}');
    final searchCtrl = TextEditingController();
    final items = ((oldInv['items'] as List?) ?? const [])
        .map((e) => JsonMap.from(e as Map))
        .toList();
    bool showPicker = false;

    final oldQtyById = <String, int>{};
    for (final it in items) {
      if (it['manual'] == true) continue;
      final id = it['itemId']?.toString() ?? '';
      oldQtyById[id] =
          (oldQtyById[id] ?? 0) + ((it['qty'] as num?)?.toInt() ?? 0);
    }

    await showGlassSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final q = searchCtrl.text.trim().toLowerCase();
          final matches = q.isEmpty
              ? d.stock
              : d.stock
                  .where((s) =>
                      (s['name']?.toString().toLowerCase() ?? '').contains(q) ||
                      (s['hsn']?.toString().toLowerCase() ?? '').contains(q))
                  .toList();

          final rawSum = items.fold<double>(
            0,
            (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0),
          );
          final disc =
              isShop ? 0.0 : _exact2(double.tryParse(discCtrl.text.trim()) ?? 0);
          final trans =
              isShop ? 0.0 : _exact2(double.tryParse(transCtrl.text.trim()) ?? 0);
          final exactTotal =
              _exact2((rawSum - disc + trans).clamp(0.0, double.infinity));

          void addStockItem(JsonMap stockItem) {
            final itemId = stockItem['id'].toString();
            final idx = items.indexWhere((e) => e['itemId'] == itemId);
            CounterFeedback.itemAdded();
            if (idx >= 0) {
              final nextQty = ((items[idx]['qty'] as num?)?.toInt() ?? 1) + 1;
              final curRate = (items[idx]['rate'] as num?)?.toDouble() ?? 0;
              items[idx] = {
                ...items[idx],
                'qty': nextQty,
                'amount': _exact2(nextQty * curRate),
              };
            } else {
              final rate = _exact2((stockItem['rate'] as num?)?.toDouble() ?? 0);
              items.add({
                'itemId': itemId,
                'manual': false,
                'name': stockItem['name'].toString(),
                'hsn': stockItem['hsn']?.toString() ?? '',
                'note': '',
                'category': stockItem['category']?.toString() ?? 'Tools',
                'qty': 1,
                'rate': rate,
                'amount': rate,
              });
            }
            setLocal(() {});
          }

          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.90,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                14,
                12,
                14,
                MediaQuery.of(ctx).viewInsets.bottom + 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Edit ${oldInv['billNo']} (${items.length} items)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: kInkDark,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                      ),
                    ],
                  ),
                  if (isCash)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: const Text(
                        'Cash Collection Notice: Amount updates sync directly with Daily Collection.',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.add_circle_outline, size: 17),
                          label: Text(showPicker ? 'Hide Stock' : 'Add Stock'),
                          onPressed: () =>
                              setLocal(() => showPicker = !showPicker),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.edit_note_rounded, size: 17),
                          label: const Text('Add Manual'),
                          onPressed: () => _openManualItemDialog(
                            ctx,
                            (it) => setLocal(() => items.add(it)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (showPicker) ...[
                    const SizedBox(height: 6),
                    TextField(
                      controller: searchCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Search Stock to Add',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                      ),
                      onChanged: (_) => setLocal(() {}),
                    ),
                    SizedBox(
                      height: 110,
                      child: ListView.builder(
                        itemCount: matches.length,
                        itemBuilder: (_, i) {
                          final s = matches[i];
                          return ListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            title: Text('${s['name']}',
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                                'Stk:${s['qty']} · ${fmtINR((s['rate'] as num?) ?? 0)}'),
                            trailing: const Icon(Icons.add_circle,
                                color: kSkyPrimary, size: 20),
                            onTap: () => addStockItem(s),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: biltyCtrl,
                          style: const TextStyle(fontSize: 12.5),
                          decoration: InputDecoration(
                            labelText:
                                isShop ? 'Note / Carried By' : 'Bilty / LR No.',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today, size: 14),
                        label: Text(
                          DateFormat('dd-MM-yy').format(selectedDate),
                          style: const TextStyle(fontSize: 12),
                        ),
                        onPressed: () async {
                          final today = todayDateOnly();
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: selectedDate.isAfter(today)
                                ? today
                                : selectedDate,
                            firstDate: DateTime(2024, 1, 1),
                            lastDate: today,
                          );
                          if (picked != null && !isFutureDate(picked)) {
                            setLocal(() => selectedDate = picked);
                          }
                        },
                      ),
                    ],
                  ),
                  if (!isShop) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: discCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            style: const TextStyle(fontSize: 12.5),
                            decoration: const InputDecoration(
                                labelText: 'Discount', isDense: true),
                            onChanged: (_) => setLocal(() {}),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: transCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            style: const TextStyle(fontSize: 12.5),
                            decoration: const InputDecoration(
                                labelText: 'Transport', isDense: true),
                            onChanged: (_) => setLocal(() {}),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const Divider(height: 12),
                  Expanded(
                    child: items.isEmpty
                        ? const Center(
                            child: Text(
                              'No items left. Tap "Add Stock" or "Add Manual".',
                              style: TextStyle(color: kInkMuted),
                            ),
                          )
                        : ListView.builder(
                            itemCount: items.length,
                            itemBuilder: (_, i) {
                              final it = items[i];
                              final id = it['itemId']?.toString() ?? '';
                              final stockObj = d.stock.firstWhere(
                                (s) => s['id'].toString() == id,
                                orElse: () => const {'qty': 0},
                              );
                              final avail =
                                  ((stockObj['qty'] as num?)?.toInt() ?? 0) +
                                      (oldQtyById[id] ?? 0);
                              return DraftItemTile(
                                key: ValueKey('edit_${id}_$i'),
                                item: it,
                                availableStock: avail,
                                onChanged: () => setLocal(() {}),
                                onRemove: () =>
                                    setLocal(() => items.removeAt(i)),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total: ${fmtINR(exactTotal)}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: kSkyDark,
                        ),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: kSkyPrimary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 12),
                        ),
                        onPressed: () async {
                          final cleanItems = items
                              .where((it) =>
                                  ((it['qty'] as num?)?.toInt() ?? 0) > 0)
                              .toList();
                          if (cleanItems.isEmpty) {
                            CounterFeedback.warningMedium();
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                content:
                                    Text('Keep at least 1 item with Qty > 0.'),
                              ),
                            );
                            return;
                          }

                          if (isCash) {
                            final confirmed = await _confirmCashCollectionWarning(
                              ctx,
                              billNo: oldInv['billNo']?.toString() ?? 'Bill',
                              partyName:
                                  oldInv['partyName']?.toString() ?? 'Cash',
                              amount: exactTotal,
                              isEdit: true,
                            );
                            if (!confirmed || !ctx.mounted) return;
                          }

                          final newQtyById = <String, int>{};
                          for (final it in cleanItems) {
                            if (it['manual'] == true) continue;
                            final id = it['itemId']?.toString() ?? '';
                            newQtyById[id] = (newQtyById[id] ?? 0) +
                                ((it['qty'] as num?)?.toInt() ?? 0);
                          }

                          final nowMs = DateTime.now().millisecondsSinceEpoch;
                          final nextStock = d.stock.map((s) {
                            final id = s['id'].toString();
                            final delta =
                                (newQtyById[id] ?? 0) - (oldQtyById[id] ?? 0);
                            if (delta == 0) return s;
                            final cur = (s['qty'] as num?)?.toInt() ?? 0;
                            return {
                              ...s,
                              'qty': (cur - delta).clamp(0, 999999),
                              'updatedAtMs': nowMs,
                            };
                          }).toList();

                          final prevDue = (isShop || isCash)
                              ? 0.0
                              : _exact2(
                                  (oldInv['previousBalance'] as num?)
                                          ?.toDouble() ??
                                      0);

                          final updatedInv = {
                            ...oldInv,
                            'date': DateFormat('yyyy-MM-dd')
                                .format(selectedDate),
                            'biltyNo': biltyCtrl.text.trim(),
                            'items': cleanItems,
                            'discount': disc,
                            'transport': trans,
                            'roundOff': 0.0,
                            'grandTotal': exactTotal,
                            'netPayable': _exact2(exactTotal + prevDue),
                            'updatedAtMs': nowMs,
                          };

                          final nextInvoices = d.invoices
                              .map((e) =>
                                  e['id'] == oldInv['id'] ? updatedInv : e)
                              .toList();

                          final nextPayments = _syncCashCollectionPayments(
                            d.payments,
                            updatedInv,
                            active: true,
                          );

                          _saveFast(
                            _withLog(
                              d.copyWith(
                                stock: nextStock,
                                invoices: nextInvoices,
                                payments: nextPayments,
                              ),
                              'Edited ${oldInv['billNo']} (${fmtINR(exactTotal)})',
                            ),
                            previousData: d,
                          );
                          CounterFeedback.billSaved();
                          if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                        },
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Update Bill'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    biltyCtrl.dispose();
    discCtrl.dispose();
    transCtrl.dispose();
    searchCtrl.dispose();
  }

  Future<void> _openManualItemDialog(
    BuildContext context,
    void Function(JsonMap) onAddManual,
  ) async {
    final nameCtrl = TextEditingController();
    final hsnCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final rateCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Add Manual Item (No Stock Cut)'),
        content: SingleChildScrollView(
          child: Column(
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
              const SizedBox(height: 8),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Item Note (Optional)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Add to Bill'),
          ),
        ],
      ),
    );
    final name = nameCtrl.text.trim();
    final hsn = hsnCtrl.text.trim();
    final note = noteCtrl.text.trim();
    final qty = (int.tryParse(qtyCtrl.text.trim()) ?? 0).clamp(1, 999999);
    final rate = _exact2(
      (double.tryParse(rateCtrl.text.trim()) ?? 0).clamp(0.0, 99999999.0),
    );
    nameCtrl.dispose();
    hsnCtrl.dispose();
    qtyCtrl.dispose();
    rateCtrl.dispose();
    noteCtrl.dispose();

    if (ok != true || name.isEmpty) return;

    CounterFeedback.itemAdded();
    onAddManual({
      'itemId': 'manual_${DateTime.now().microsecondsSinceEpoch}',
      'manual': true,
      'name': name,
      'hsn': hsn,
      'note': note,
      'category': 'Manual',
      'qty': qty,
      'rate': rate,
      'amount': _exact2(qty * rate),
    });
  }

  Future<void> _openCreateInvoiceSheet(
    BuildContext context,
    BusinessData d, {
    JsonMap? initialDraft,
    bool shopTransferMode = false,
  }) async {
    String? partyId = shopTransferMode
        ? kShopPartyId
        : (d.parties.isNotEmpty ? d.parties.first['id'].toString() : null);
    bool walkInMode = !shopTransferMode && d.parties.isEmpty;
    String docType = shopTransferMode
        ? kDocTypeShopTransfer
        : (initialDraft?['docType']?.toString() ?? kDocTypeMarket);
    DateTime selectedDate = todayDateOnly();
    final partySearchCtrl = TextEditingController();
    final biltyCtrl = TextEditingController(
      text: initialDraft?['biltyNo']?.toString() ?? '',
    );
    final discCtrl = TextEditingController(
      text: shopTransferMode ? '0' : '${initialDraft?['discount'] ?? 0}',
    );
    final transCtrl = TextEditingController(
      text: shopTransferMode ? '0' : '${initialDraft?['transport'] ?? 0}',
    );
    final searchCtrl = TextEditingController();
    final draftItems = ((initialDraft?['items'] as List?) ?? const [])
        .map((e) => JsonMap.from(e as Map))
        .toList();
    final loadedDraftId = initialDraft?['id']?.toString();

    if (!shopTransferMode && initialDraft != null) {
      final draftPartyId = initialDraft['partyId']?.toString() ?? '';
      final draftPartyName = initialDraft['partyName']?.toString() ?? '';
      JsonMap matchedParty = const {};
      if (draftPartyId.isNotEmpty && draftPartyId != 'walk_in') {
        matchedParty = d.parties.firstWhere(
          (p) => p['id'].toString() == draftPartyId,
          orElse: () => const {},
        );
      }
      if (matchedParty.isEmpty && draftPartyName.isNotEmpty) {
        matchedParty = d.parties.firstWhere(
          (p) =>
              p['name'].toString().toLowerCase() ==
              draftPartyName.toLowerCase(),
          orElse: () => const {},
        );
      }
      if (matchedParty.isNotEmpty) {
        partyId = matchedParty['id'].toString();
        walkInMode = false;
      } else if (draftPartyName.isNotEmpty) {
        walkInMode = true;
        partySearchCtrl.text = draftPartyName;
      }
    }

    bool showPicker = draftItems.isEmpty;
    bool sheetBusy = false;
    bool forceAllowPop = false;
    String? flashItemId;
    JsonMap? newlySavedInvoice;

    double rateForPartyItem(String? pId, JsonMap stockItem) {
      if (shopTransferMode || pId == null || pId.isEmpty) {
        return (stockItem['rate'] as num?)?.toDouble() ?? 0;
      }
      final itemId = stockItem['id'].toString();
      final saved =
          (d.partyLastRates['${pId}_$itemId']?['rate'] as num?)?.toDouble();
      return saved ?? ((stockItem['rate'] as num?)?.toDouble() ?? 0);
    }

    void triggerFlash(
      BuildContext ctx,
      void Function(void Function()) setLocal,
      String id,
    ) {
      setLocal(() => flashItemId = id);
      Future.delayed(const Duration(milliseconds: 220), () {
        if (ctx.mounted) setLocal(() => flashItemId = null);
      });
    }

    void addDraft(
      BuildContext ctx,
      void Function(void Function()) setLocal,
      JsonMap stockItem,
    ) {
      final itemId = stockItem['id'].toString();
      final rate = _exact2(
        rateForPartyItem(
            (shopTransferMode || walkInMode) ? null : partyId, stockItem),
      );
      final idx = draftItems.indexWhere((e) => e['itemId'] == itemId);
      CounterFeedback.itemAdded();
      if (idx >= 0) {
        final nextQty = ((draftItems[idx]['qty'] as num?)?.toInt() ?? 1) + 1;
        final curRate = (draftItems[idx]['rate'] as num?)?.toDouble() ?? rate;
        draftItems[idx] = {
          ...draftItems[idx],
          'qty': nextQty,
          'amount': _exact2(nextQty * curRate),
        };
      } else {
        draftItems.add({
          'itemId': itemId,
          'manual': false,
          'name': stockItem['name'].toString(),
          'hsn': stockItem['hsn']?.toString() ?? '',
          'note': '',
          'category': stockItem['category']?.toString() ?? 'Tools',
          'qty': 1,
          'rate': rate,
          'amount': rate,
        });
      }
      triggerFlash(ctx, setLocal, itemId);
    }

    const shopAccent = Color(0xFF047857);

    await showGlassSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final pq = partySearchCtrl.text.trim();
          final pqLow = pq.toLowerCase();
          final partyMatches = pqLow.isEmpty
              ? d.parties
              : d.parties
                  .where((p) => (p['name']?.toString().toLowerCase() ?? '')
                      .contains(pqLow))
                  .toList();

          final isUnlistedTyped =
              !shopTransferMode && pq.isNotEmpty && partyMatches.isEmpty;
          final effectiveWalkIn = !shopTransferMode &&
              (walkInMode || isUnlistedTyped || partyId == null);

          final partyObj = shopTransferMode
              ? const {
                  'name': kShopPartyName,
                  'phone': '',
                  'creditLimit': 0,
                }
              : (!effectiveWalkIn
                  ? d.parties.firstWhere(
                      (e) => e['id'].toString() == partyId,
                      orElse: () =>
                          const {'name': 'Cash Customer', 'phone': ''},
                    )
                  : {
                      'name': pq.isNotEmpty ? pq : 'Cash Customer',
                      'phone': '',
                      'creditLimit': 0,
                    });

          final q = searchCtrl.text.trim().toLowerCase();
          final matches = q.isEmpty
              ? d.stock
              : d.stock
                  .where((s) =>
                      (s['name']?.toString().toLowerCase() ?? '').contains(q) ||
                      (s['hsn']?.toString().toLowerCase() ?? '').contains(q))
                  .toList();

          final creditLimit =
              (partyObj['creditLimit'] as num?)?.toDouble() ?? 0;
          final prevBalance = (shopTransferMode || effectiveWalkIn)
              ? 0.0
              : _exact2(
                  d.partyBalance(partyId ?? '').clamp(0.0, double.infinity));
          final rawSum = draftItems.fold<double>(
            0,
            (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0),
          );
          final discount = shopTransferMode
              ? 0.0
              : _exact2(double.tryParse(discCtrl.text.trim()) ?? 0);
          final transport = shopTransferMode
              ? 0.0
              : _exact2(double.tryParse(transCtrl.text.trim()) ?? 0);
          final beforeRound =
              (rawSum - discount + transport).clamp(0.0, double.infinity);
          final billTotal = _exact2(beforeRound);
          final netPayable = _exact2(billTotal + prevBalance);
          final overCreditLimit =
              !shopTransferMode && creditLimit > 0 && netPayable > creditLimit;

          final billDateIso = DateFormat('yyyy-MM-dd').format(selectedDate);
          final previewNumber = shopTransferMode
              ? 'SHP-${d.nextShopSeq.toString().padLeft(4, '0')}'
              : 'SPT-${d.nextInvoiceSeq.toString().padLeft(4, '0')}';

          JsonMap buildDraftInvoice() {
            final nowMs = DateTime.now().millisecondsSinceEpoch;
            return {
              'billNo': previewNumber,
              'docType': docType,
              'partyId': shopTransferMode
                  ? kShopPartyId
                  : (effectiveWalkIn ? 'walk_in' : (partyId ?? 'walk_in')),
              'isWalkIn': !shopTransferMode && effectiveWalkIn,
              'isCashSale': !shopTransferMode && effectiveWalkIn,
              'partyName': partyObj['name'],
              'partyPhone': partyObj['phone'] ?? '',
              'date': billDateIso,
              'biltyNo': biltyCtrl.text.trim(),
              'items': draftItems.map((e) => JsonMap.from(e)).toList(),
              'discount': discount,
              'transport': transport,
              'roundOff': 0.0,
              'grandTotal': billTotal,
              'previousBalance': prevBalance,
              'netPayable': netPayable,
              'createdAtMs': initialDraft?['createdAtMs'] ?? nowMs,
              'updatedAtMs': nowMs,
            };
          }

          Future<void> saveAsDraft() async {
            if (shopTransferMode || sheetBusy || draftItems.isEmpty) return;
            setLocal(() => sheetBusy = true);
            final quoteId =
                loadedDraftId ?? 'q_${DateTime.now().millisecondsSinceEpoch}';
            final quote = {
              ...buildDraftInvoice(),
              'id': quoteId,
              'status': 'quotation',
            };
            final nextQuotes = d.quotations
                .where((e) => e['id']?.toString() != quoteId)
                .toList();
            _saveFast(
              _withLog(
                d.copyWith(quotations: [quote, ...nextQuotes]),
                'Saved Draft for ${partyObj['name']}',
              ),
              previousData: d,
            );
            CounterFeedback.billSaved();
            if (ctx.mounted) {
              setLocal(() {
                sheetBusy = false;
                forceAllowPop = true;
              });
              await Navigator.of(sheetCtx).maybePop();
            }
          }

          return PopScope(
            canPop: draftItems.isEmpty || forceAllowPop,
            onPopInvokedWithResult: (didPop, _) async {
              if (didPop || draftItems.isEmpty || forceAllowPop || sheetBusy) {
                return;
              }
              final action = await showGlassDialog<String>(
                context: ctx,
                builder: (dialogCtx) => AlertDialog(
                  title: Text(shopTransferMode
                      ? 'Unsaved Shop Challan'
                      : 'Unsaved Bill'),
                  content: Text(
                    'You have ${draftItems.length} item(s). What would you like to do?',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogCtx).pop('stay'),
                      child: const Text('Stay'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(dialogCtx).pop('discard'),
                      child: const Text('Discard',
                          style: TextStyle(color: Colors.redAccent)),
                    ),
                    if (!shopTransferMode)
                      FilledButton(
                        onPressed: () => Navigator.of(dialogCtx).pop('draft'),
                        child: const Text('Save Draft'),
                      ),
                  ],
                ),
              );
              if (action == 'discard' && ctx.mounted) {
                setLocal(() => forceAllowPop = true);
                await Navigator.of(sheetCtx).maybePop();
              } else if (action == 'draft') {
                await saveAsDraft();
              }
            },
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.92,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  14,
                  10,
                  14,
                  MediaQuery.of(ctx).viewInsets.bottom + 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: shopTransferMode
                              ? const Color(0xFF6EE7B7)
                              : kSkyBorder,
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '$previewNumber · ${draftItems.length} item(s)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    color:
                                        shopTransferMode ? shopAccent : kInkDark,
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Preview PDF',
                                icon: const Icon(Icons.preview_rounded,
                                    color: kSkyDark),
                                onPressed: () => openInvoicePreviewDialog(
                                  ctx,
                                  buildDraftInvoice(),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Close',
                                icon: const Icon(Icons.close_rounded,
                                    color: kInkMuted),
                                onPressed: () =>
                                    Navigator.of(sheetCtx).maybePop(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 6),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: sheetBusy
                                      ? null
                                      : () => _openManualItemDialog(
                                            ctx,
                                            (item) {
                                              setLocal(
                                                  () => draftItems.add(item));
                                              triggerFlash(ctx, setLocal,
                                                  item['itemId'].toString());
                                            },
                                          ),
                                  icon: const Icon(Icons.edit_note_rounded,
                                      size: 16, color: kSkyDark),
                                  label: const Text('Manual',
                                      style: TextStyle(
                                          color: kSkyDark, fontSize: 12)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 6),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: () =>
                                      setLocal(() => showPicker = !showPicker),
                                  icon: Icon(
                                    showPicker
                                        ? Icons.keyboard_arrow_up
                                        : Icons.add_circle_outline,
                                    size: 16,
                                    color: kSkyDark,
                                  ),
                                  label: Text(
                                    showPicker ? 'Hide Stock' : 'Add Stock',
                                    style: const TextStyle(
                                        color: kSkyDark, fontSize: 12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (shopTransferMode)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.local_shipping_rounded,
                                size: 17, color: shopAccent),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Godown → $kShopPartyName · Excluded from market sales',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: shopAccent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      SegmentedButton<String>(
                        style: SegmentedButton.styleFrom(
                          selectedBackgroundColor: kSkyTint,
                          selectedForegroundColor: kSkyDark,
                        ),
                        selected: {docType},
                        onSelectionChanged: (v) =>
                            setLocal(() => docType = v.first),
                        segments: const [
                          ButtonSegment(
                            value: 'tax_free',
                            label: Text('Tax-Free Bill'),
                          ),
                          ButtonSegment(
                            value: 'estimate',
                            label: Text('Estimate / Rough'),
                          ),
                        ],
                      ),
                    if (!shopTransferMode && effectiveWalkIn)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        margin: const EdgeInsets.only(top: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Cash / Walk-in Mode: CASH PAID watermark · Credits Daily Collection · No party folder created.',
                          style: TextStyle(
                            color: Color(0xFF92400E),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (overCreditLimit)
                      Container(
                        padding: const EdgeInsets.all(6),
                        margin: const EdgeInsets.only(top: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          border: Border.all(color: const Color(0xFFFECACA)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Credit Limit Alert! Limit: ${fmtINR(creditLimit)} | Net: ${fmtINR(netPayable)}',
                          style: const TextStyle(
                            color: Color(0xFF991B1B),
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    if (shopTransferMode)
                      TextField(
                        controller: biltyCtrl,
                        style: const TextStyle(fontSize: 13),
                        decoration: const InputDecoration(
                          labelText: 'Note / Carried By (Optional)',
                          isDense: true,
                        ),
                      )
                    else ...[
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: partySearchCtrl,
                              style: const TextStyle(fontSize: 13),
                              decoration: InputDecoration(
                                labelText: effectiveWalkIn
                                    ? 'Walk-in / Cash Party Name'
                                    : 'Party: ${partyObj['name']}',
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
                                labelText: 'LR No.',
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          FilterChip(
                            visualDensity: VisualDensity.compact,
                            selectedColor: const Color(0xFFFEF3C7),
                            checkmarkColor: const Color(0xFFB45309),
                            label: const Text('Cash / Walk-in Party',
                                style: TextStyle(fontSize: 11.5)),
                            selected: effectiveWalkIn,
                            onSelected: (v) => setLocal(() {
                              walkInMode = v;
                              if (!v && d.parties.isNotEmpty) {
                                partyId = d.parties.first['id'].toString();
                                partySearchCtrl.clear();
                              }
                            }),
                          ),
                        ],
                      ),
                      if (pq.isNotEmpty && partyMatches.isNotEmpty)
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
                                  walkInMode = false;
                                  partyId = p['id'].toString();
                                  partySearchCtrl.clear();
                                }),
                              );
                            },
                          ),
                        ),
                    ],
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
                        height: 92,
                        child: ListView.builder(
                          itemCount: matches.length,
                          itemBuilder: (_, i) {
                            final s = matches[i];
                            final lastR = rateForPartyItem(
                              (shopTransferMode || effectiveWalkIn)
                                  ? null
                                  : partyId,
                              s,
                            );
                            return ListTile(
                              dense: true,
                              visualDensity: VisualDensity.compact,
                              title: Text(
                                '${s['name']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                'Stk:${s['qty']} · ${fmtINR(lastR)}',
                                style: const TextStyle(fontSize: 11),
                              ),
                              trailing: Icon(
                                Icons.add_circle_outline,
                                color:
                                    shopTransferMode ? shopAccent : kSkyPrimary,
                                size: 20,
                              ),
                              onTap: () => addDraft(ctx, setLocal, s),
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
                                'Tap "Add Stock" or "Manual" above to add items.',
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
                                return DraftItemTile(
                                  key: ValueKey(
                                    'draft_${it['itemId']}_${partyId ?? 'walkin'}',
                                  ),
                                  item: it,
                                  availableStock: avail,
                                  flash: flashItemId == it['itemId'],
                                  onChanged: () => setLocal(() {}),
                                  onRemove: () =>
                                      setLocal(() => draftItems.removeAt(idx)),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: kSkyBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 10),
                                  ),
                                  icon: Icon(
                                    Icons.calendar_today,
                                    size: 14,
                                    color:
                                        shopTransferMode ? shopAccent : kSkyDark,
                                  ),
                                  label: Text(
                                    DateFormat('dd-MM-yyyy')
                                        .format(selectedDate),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: kInkDark,
                                    ),
                                  ),
                                  onPressed: () async {
                                    final today = todayDateOnly();
                                    final picked = await showDatePicker(
                                      context: ctx,
                                      initialDate: selectedDate.isAfter(today)
                                          ? today
                                          : selectedDate,
                                      firstDate: DateTime(2024, 1, 1),
                                      lastDate: today,
                                    );
                                    if (picked != null &&
                                        !isFutureDate(picked)) {
                                      setLocal(() => selectedDate = picked);
                                    }
                                  },
                                ),
                              ),
                              if (!shopTransferMode) ...[
                                const SizedBox(width: 6),
                                Expanded(
                                  child: TextField(
                                    controller: discCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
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
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
                                    style: const TextStyle(fontSize: 12.5),
                                    decoration: const InputDecoration(
                                        labelText: 'LR/Trn', isDense: true),
                                    onChanged: (_) => setLocal(() {}),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                shopTransferMode
                                    ? 'Total Qty: ${draftItems.fold<int>(0, (s, e) => s + ((e['qty'] as num?)?.toInt() ?? 0))} pcs'
                                    : 'Bill: ${fmtINR(billTotal)}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              Text(
                                shopTransferMode
                                    ? 'Wholesale: ${fmtINR(billTotal)}'
                                    : (effectiveWalkIn
                                        ? 'Cash Paid: ${fmtINR(billTotal)}'
                                        : 'Net: ${fmtINR(netPayable)}'),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: shopTransferMode
                                      ? shopAccent
                                      : (effectiveWalkIn
                                          ? const Color(0xFFB45309)
                                          : kSkyDark),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              if (!shopTransferMode) ...[
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: (draftItems.isEmpty || sheetBusy)
                                        ? null
                                        : saveAsDraft,
                                    child: const Text('Draft'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                flex: 2,
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: shopTransferMode
                                        ? const Color(0xFF059669)
                                        : kSkyPrimary,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: (draftItems.isEmpty || sheetBusy)
                                      ? null
                                      : () async {
                                          final cleanItems = draftItems
                                              .where((it) =>
                                                  ((it['qty'] as num?)
                                                          ?.toInt() ??
                                                      0) >
                                                  0)
                                              .map((it) => JsonMap.from(it))
                                              .toList();
                                          if (cleanItems.isEmpty) {
                                            CounterFeedback.warningMedium();
                                            return;
                                          }

                                          final cleanSum =
                                              cleanItems.fold<double>(
                                                  0,
                                                  (s, e) =>
                                                      s +
                                                      ((e['amount'] as num?)
                                                              ?.toDouble() ??
                                                          0));
                                          final cleanTotal = _exact2(
                                            (cleanSum - discount + transport)
                                                .clamp(0.0, double.infinity),
                                          );

                                          final finalPartyId = shopTransferMode
                                              ? kShopPartyId
                                              : (effectiveWalkIn
                                                  ? 'walk_in'
                                                  : (partyId ?? 'walk_in'));
                                          final finalPartyName =
                                              shopTransferMode
                                                  ? kShopPartyName
                                                  : (effectiveWalkIn
                                                      ? (pq.isNotEmpty
                                                          ? pq
                                                          : 'Cash Customer')
                                                      : partyObj['name']
                                                          .toString());

                                          final docNo = shopTransferMode
                                              ? 'SHP-${d.nextShopSeq.toString().padLeft(4, '0')}'
                                              : 'SPT-${d.nextInvoiceSeq.toString().padLeft(4, '0')}';

                                          if (!shopTransferMode &&
                                              effectiveWalkIn) {
                                            final okCash =
                                                await _confirmCashCollectionWarning(
                                              ctx,
                                              billNo: docNo,
                                              partyName: finalPartyName,
                                              amount: cleanTotal,
                                              isEdit: false,
                                            );
                                            if (!okCash || !ctx.mounted) return;
                                          }

                                          final nowMs = DateTime.now()
                                              .millisecondsSinceEpoch;
                                          final JsonMap inv = {
                                            'id':
                                                '${shopTransferMode ? 'shp' : 'inv'}_$nowMs',
                                            'createdAtMs': nowMs,
                                            'updatedAtMs': nowMs,
                                            'status': 'active',
                                            'docType': docType,
                                            'billNo': docNo,
                                            'biltyNo': biltyCtrl.text.trim(),
                                            'partyId': finalPartyId,
                                            'isWalkIn': !shopTransferMode &&
                                                effectiveWalkIn,
                                            'isCashSale': !shopTransferMode &&
                                                effectiveWalkIn,
                                            'partyName': finalPartyName,
                                            'partyPhone': shopTransferMode
                                                ? ''
                                                : (partyObj['phone']
                                                        ?.toString() ??
                                                    ''),
                                            'date': billDateIso,
                                            'items': cleanItems,
                                            'discount': discount,
                                            'transport': transport,
                                            'roundOff': 0.0,
                                            'grandTotal': cleanTotal,
                                            'previousBalance': prevBalance,
                                            'netPayable': _exact2(
                                                cleanTotal + prevBalance),
                                          };

                                          final updatedStock =
                                              _deductStockForInvoice(
                                            d.stock,
                                            inv,
                                          );

                                          final updatedRates =
                                              Map<String, JsonMap>.from(
                                                  d.partyLastRates);
                                          if (!shopTransferMode &&
                                              !effectiveWalkIn) {
                                            for (final it in cleanItems) {
                                              if (it['manual'] == true) {
                                                continue;
                                              }
                                              updatedRates[
                                                      '${partyId ?? ''}_${it['itemId']}'] =
                                                  {'rate': it['rate']};
                                            }
                                          }

                                          // Never create a party folder for Cash / Walk-in bills
                                          final updatedParties =
                                              (shopTransferMode ||
                                                      effectiveWalkIn)
                                                  ? d.parties
                                                  : (List<JsonMap>.from(
                                                      d.parties)
                                                    ..removeWhere((p) =>
                                                        p['id'].toString() ==
                                                        finalPartyId)
                                                    ..insert(0, {
                                                      ...partyObj,
                                                      'updatedAtMs': nowMs,
                                                    }));

                                          final nextPayments =
                                              _syncCashCollectionPayments(
                                            d.payments,
                                            inv,
                                            active: true,
                                          );

                                          final updatedQuotes = (shopTransferMode ||
                                                  loadedDraftId == null)
                                              ? d.quotations
                                              : d.quotations
                                                  .where((e) =>
                                                      e['id']?.toString() !=
                                                      loadedDraftId)
                                                  .toList();

                                          _saveFast(
                                            _withLog(
                                              d.copyWith(
                                                stock: updatedStock,
                                                parties: updatedParties,
                                                invoices: [inv, ...d.invoices],
                                                payments: nextPayments,
                                                quotations: updatedQuotes,
                                                partyLastRates: updatedRates,
                                                nextInvoiceSeq: shopTransferMode
                                                    ? d.nextInvoiceSeq
                                                    : d.nextInvoiceSeq + 1,
                                                nextShopSeq: shopTransferMode
                                                    ? d.nextShopSeq + 1
                                                    : d.nextShopSeq,
                                              ),
                                              shopTransferMode
                                                  ? 'Shop Transfer $docNo (${fmtINR(cleanTotal)})'
                                                  : (effectiveWalkIn
                                                      ? 'Cash Bill $docNo (${fmtINR(cleanTotal)}) → Daily Collection'
                                                      : 'Created $docNo for $finalPartyName (${fmtINR(cleanTotal)})'),
                                            ),
                                            previousData: d,
                                          );
                                          CounterFeedback.billSaved();
                                          newlySavedInvoice = inv;
                                          if (ctx.mounted) {
                                            setLocal(
                                                () => forceAllowPop = true);
                                            Navigator.of(sheetCtx).pop();
                                          }
                                        },
                                  icon: Icon(shopTransferMode
                                      ? Icons.local_shipping_rounded
                                      : Icons.print_rounded),
                                  label: Text(
                                    shopTransferMode
                                        ? 'Save & Print Challan'
                                        : 'Save & Print',
                                  ),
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
            ),
          );
        },
      ),
    );

    partySearchCtrl.dispose();
    biltyCtrl.dispose();
    discCtrl.dispose();
    transCtrl.dispose();
    searchCtrl.dispose();

    if (newlySavedInvoice != null && mounted && context.mounted) {
      await openInvoicePreviewDialog(context, newlySavedInvoice!);
    }
  }

  void _showClosingSheet(BuildContext context, BusinessData d) {
    final now = DateTime.now();
    final todayIso = DateFormat('yyyy-MM-dd').format(now);
    final todayDisp = DateFormat('dd-MM-yyyy').format(now);
    final mKey = d.currentMonthKey;

    final todayMarketBills = d.invoices
        .where((i) =>
            !BusinessData.isCancelled(i) &&
            !BusinessData.isShopTransfer(i) &&
            i['date'] == todayIso)
        .toList();
    final todaySales = todayMarketBills.fold<double>(
      0,
      (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0),
    );
    final todayPaid = d.payments
        .where((p) => p['date'] == todayIso)
        .fold<double>(0, (s, p) => s + ((p['amount'] as num?)?.toDouble() ?? 0));

    final monthMarketBills = d.invoices
        .where((i) =>
            !BusinessData.isShopTransfer(i) &&
            (i['date']?.toString() ?? '').startsWith(mKey))
        .toList();
    final monthCancelled =
        monthMarketBills.where((i) => BusinessData.isCancelled(i)).length;
    final totalPending = d.parties.fold<double>(
      0,
      (s, p) {
        final b = d.partyBalance(p['id'].toString());
        return s + (b > 0 ? b : 0);
      },
    );

    final todayShopBills = d.invoices
        .where((i) =>
            !BusinessData.isCancelled(i) &&
            BusinessData.isShopTransfer(i) &&
            i['date'] == todayIso)
        .toList();
    final todayShopQty = todayShopBills.fold<int>(0, (s, i) {
      final items = (i['items'] as List?) ?? const [];
      return s +
          items.fold<int>(
              0, (q, e) => q + (((e as Map)['qty'] as num?)?.toInt() ?? 0));
    });
    final todayShopValue = todayShopBills.fold<double>(
      0,
      (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0),
    );
    final monthShopChallans = d.invoices
        .where((i) =>
            !BusinessData.isCancelled(i) &&
            BusinessData.isShopTransfer(i) &&
            (i['date']?.toString() ?? '').startsWith(mKey))
        .length;
    final monthShopQty = d.monthShopTransferQty(mKey);
    final monthShopValue = d.monthShopTransferValue(mKey);

    final overdueParties = d.parties
        .where((p) =>
            d.partyBalance(p['id'].toString()) > 0 &&
            d.overdueInvoices21Days().any((i) => i['partyId'] == p['id']))
        .toList();

    showGlassSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Daily Closing — $todayDisp',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(sheetCtx).maybePop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              GlassCard(
                radius: 14,
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '1. Market / Wholesale (SPT)',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, color: kSkyDark),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Today: ${todayMarketBills.length} bills | Sales: ${fmtINR(todaySales)} | Collected: ${fmtINR(todayPaid)}',
                    ),
                    Text(
                      'Month ($mKey): ${monthMarketBills.length} bills ($monthCancelled cancelled) | Net ${fmtINR(d.monthSales(mKey))}',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              GlassCard(
                radius: 14,
                borderColor: const Color(0xFFA7F3D0),
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '2. Godown → Shop Transfer (SHP · Separate)',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF047857)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Today: ${todayShopBills.length} challan | $todayShopQty pcs | ${fmtINR(todayShopValue)}',
                    ),
                    Text(
                      'Month ($mKey): $monthShopChallans challan | $monthShopQty pcs | ${fmtINR(monthShopValue)}',
                    ),
                  ],
                ),
              ),
              if (overdueParties.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text(
                  '21+ Days Overdue WhatsApp Ready:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                ...overdueParties.take(5).map((p) {
                  final bal = d.partyBalance(p['id'].toString());
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${p['name']} (${fmtINR(bal)})'),
                    trailing: IconButton(
                      icon: const Icon(Icons.chat_rounded,
                          color: Color(0xFF059669)),
                      onPressed: () {
                        openWhatsAppDirect(
                          context: context,
                          phoneRaw: p['phone']?.toString() ?? '',
                          message: buildStylishWhatsAppReminder(
                            partyName: p['name'].toString(),
                            balance: bal,
                            extraNote: 'Overdue beyond 21-day credit cycle',
                          ),
                        );
                      },
                    ),
                  );
                }),
              ],
              const SizedBox(height: 10),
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
                  final bytes = await buildClosingSummaryPdfBytes(
                    closingDateIso: todayIso,
                    monthKey: mKey,
                    todayBillsCount: todayMarketBills.length,
                    todaySales: todaySales,
                    todayPaid: todayPaid,
                    monthBillsCount: monthMarketBills.length,
                    monthCancelledCount: monthCancelled,
                    monthNetSales: d.monthSales(mKey),
                    monthCollected: d.monthCollected(mKey),
                    totalPendingReceivable: totalPending,
                    todayShopChallans: todayShopBills.length,
                    todayShopQty: todayShopQty,
                    todayShopValue: todayShopValue,
                    monthShopChallans: monthShopChallans,
                    monthShopQty: monthShopQty,
                    monthShopValue: monthShopValue,
                  );
                  await Printing.sharePdf(
                    bytes: bytes,
                    filename: 'closing_summary_$todayIso.pdf',
                  );
                },
                icon: const Icon(Icons.picture_as_pdf_rounded),
                label: const Text('Share / Print Dated Closing PDF'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    return StreamBuilder<DocumentSnapshot<JsonMap>>(
      stream: _docRef.snapshots(),
      builder: (context, docSnap) {
        if (!docSnap.hasData) {
          return const GlassShimmerLoading();
        }
        return StreamBuilder<QuerySnapshot<JsonMap>>(
          stream: _docRef.collection(kStockCol).snapshots(),
          builder: (context, stockSnap) {
            return StreamBuilder<QuerySnapshot<JsonMap>>(
              stream: _docRef.collection(kInvoicesCol).snapshots(),
              builder: (context, invSnap) {
                final rawDoc = docSnap.data?.data();
                final stockSub = (stockSnap.data?.docs ?? const [])
                    .map((e) => {'id': e.id, ...e.data()})
                    .toList();
                final invSub = (invSnap.data?.docs ?? const [])
                    .map((e) => {'id': e.id, ...e.data()})
                    .toList();

                final legacyCheck = BusinessData.fromMap(rawDoc);
                _scheduleLegacyMigration(legacyCheck, stockSub, invSub);

                final useSubStock =
                    legacyCheck.subcollectionsMigrated || stockSub.isNotEmpty;
                final useSubInv =
                    legacyCheck.subcollectionsMigrated || invSub.isNotEmpty;

                final baseData = BusinessData.fromMap(
                  rawDoc,
                  stockOverride: useSubStock ? stockSub : null,
                  invoicesOverride: useSubInv ? invSub : null,
                );

                final fromCache =
                    (docSnap.data?.metadata.isFromCache ?? false) ||
                        (stockSnap.data?.metadata.isFromCache ?? false) ||
                        (invSnap.data?.metadata.isFromCache ?? false);
                final hasPendingWrites =
                    (docSnap.data?.metadata.hasPendingWrites ?? false) ||
                        (stockSnap.data?.metadata.hasPendingWrites ?? false) ||
                        (invSnap.data?.metadata.hasPendingWrites ?? false);
                final effectivePending =
                    _localPendingSync + (hasPendingWrites ? 1 : 0);

                final data = baseData.copyWith(
                  pendingSyncCount: effectivePending,
                );

                CounterFeedback.soundEnabled = !data.muteSound;

                if (!SessionState.papaDirectSession &&
                    currentUser != null &&
                    data.ownerUid.isNotEmpty &&
                    data.ownerUid != currentUser.uid) {
                  return Scaffold(
                    body: AmbientGlassBackground(
                      child: Center(
                        child: GlassSurface(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Unauthorized vault account.'),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: widget.onSignOut,
                                child: const Text('Sign Out'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }

                if (data.appPin.isNotEmpty && !_pinUnlocked) {
                  final pinCtrl = TextEditingController();
                  return Scaffold(
                    body: AmbientGlassBackground(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: GlassSurface(
                            radius: 28,
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.lock_rounded,
                                    size: 48, color: kSkyPrimary),
                                const SizedBox(height: 10),
                                const Text(
                                  'Enter App PIN',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  controller: pinCtrl,
                                  obscureText: true,
                                  keyboardType: TextInputType.number,
                                  decoration:
                                      const InputDecoration(labelText: 'PIN'),
                                ),
                                const SizedBox(height: 12),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                      backgroundColor: kSkyPrimary),
                                  onPressed: () {
                                    if (pinCtrl.text.trim() == data.appPin) {
                                      CounterFeedback.billSaved();
                                      setState(() => _pinUnlocked = true);
                                    } else {
                                      CounterFeedback.warningMedium();
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                            content: Text('Wrong PIN!')),
                                      );
                                    }
                                  },
                                  child: const Text('Unlock'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }

                _syncAlerts(data);

                Future<void> saveWithPrev(BusinessData next) async {
                  _saveFast(next, previousData: data);
                }

                Future<void> cancelInvoice(JsonMap inv, String reason) async {
                  final okPin = await _verifyPinIfSet(context, data);
                  if (!okPin) return;
                  CounterFeedback.warningMedium();
                  final nextStock = BusinessData.isCancelled(inv)
                      ? data.stock
                      : _restoreStockFromInvoice(data.stock, inv);
                  final nowIso =
                      DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
                  final nowMs = DateTime.now().millisecondsSinceEpoch;
                  final cancelledInv = {
                    ...inv,
                    'status': 'cancelled',
                    'cancelledAt': nowIso,
                    'cancelReason': reason,
                    'updatedAtMs': nowMs,
                  };
                  final nextInvoices = data.invoices
                      .map((e) => e['id'] == inv['id'] ? cancelledInv : e)
                      .toList();
                  final nextPayments = _syncCashCollectionPayments(
                    data.payments,
                    cancelledInv,
                    active: false,
                  );
                  _saveFast(
                    _withLog(
                      data.copyWith(
                        stock: nextStock,
                        invoices: nextInvoices,
                        payments: nextPayments,
                      ),
                      'Cancelled ${inv['billNo']} ($reason)',
                    ),
                    previousData: data,
                  );
                }

                Future<void> editInvoiceWithPin(JsonMap oldInv) async {
                  final okPin = await _verifyPinIfSet(context, data);
                  if (okPin && context.mounted) {
                    await _editInvoiceMultiDialog(context, data, oldInv);
                  }
                }

                final shopActiveCount = data.invoices
                    .where((i) =>
                        BusinessData.isShopTransfer(i) &&
                        !BusinessData.isCancelled(i))
                    .length;
                final shopTotalVal = data.invoices
                    .where((i) =>
                        BusinessData.isShopTransfer(i) &&
                        !BusinessData.isCancelled(i))
                    .fold<double>(
                        0,
                        (s, i) =>
                            s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));

                final pages = [
                  DashboardTab(
                    data: data,
                    onSave: saveWithPrev,
                    onBackupNow: () => _shareJsonBackup(data),
                    onCancelInvoice: cancelInvoice,
                    onReopenInvoice: (inv) =>
                        _reopenCancelledInvoice(context, data, inv),
                    onDeleteCancelled: (inv) =>
                        _permanentDeleteCancelled(context, data, inv),
                    onEditInvoice: editInvoiceWithPin,
                    onOpenNewBill: () => _openCreateInvoiceSheet(context, data),
                    onOpenShopTransfer: () => _openCreateInvoiceSheet(
                      context,
                      data,
                      shopTransferMode: true,
                    ),
                    onOpenClosing: () => _showClosingSheet(context, data),
                    onGoTab: (i) => setState(() => _tab = i),
                  ),
                  StockTab(
                    data: data,
                    onSave: saveWithPrev,
                    onUndo: (label, prev) => _toastUndo(label, prev, data),
                  ),
                  Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _showOwnShopFolderSheet(
                            context,
                            data,
                            onCancel: cancelInvoice,
                            onReopen: (inv) =>
                                _reopenCancelledInvoice(context, data, inv),
                            onEdit: editInvoiceWithPin,
                            onDeleteCancelled: (inv) =>
                                _permanentDeleteCancelled(context, data, inv),
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(14),
                              border:
                                  Border.all(color: const Color(0xFF6EE7B7)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF059669),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(Icons.storefront_rounded,
                                      color: Colors.white, size: 20),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        kShopPartyName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                          color: Color(0xFF065F46),
                                        ),
                                      ),
                                      Text(
                                        'Permanent Folder · $shopActiveCount challan(s) · ${fmtINR(shopTotalVal)}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF047857),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.lock_rounded,
                                    size: 16, color: Color(0xFF047857)),
                                const SizedBox(width: 4),
                                const Icon(Icons.chevron_right_rounded,
                                    color: Color(0xFF047857)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: FoldersTab(
                          data: data,
                          onSave: saveWithPrev,
                          onCancelInvoice: cancelInvoice,
                          onReopenInvoice: (inv) =>
                              _reopenCancelledInvoice(context, data, inv),
                          onEditInvoice: editInvoiceWithPin,
                          onDeleteCancelled: (inv) =>
                              _permanentDeleteCancelled(context, data, inv),
                          onUndo: (label, prev) =>
                              _toastUndo(label, prev, data),
                        ),
                      ),
                    ],
                  ),
                  PaymentsTab(data: data, onSave: saveWithPrev),
                  TargetsTab(data: data, onSave: saveWithPrev),
                ];

                final syncLabel = _saving
                    ? 'Syncing...'
                    : (effectivePending > 0
                        ? 'Pending ($effectivePending)'
                        : (fromCache
                            ? 'Offline Cache'
                            : (data.lastSyncTime.isEmpty
                                ? 'Cloud Synced'
                                : 'Synced · ${data.lastSyncTime}')));

                return Scaffold(
                  extendBodyBehindAppBar: true,
                  extendBody: true,
                  appBar: PreferredSize(
                    preferredSize: const Size.fromHeight(60),
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xF5F0F9FF),
                        border: Border(
                          bottom: BorderSide(color: kSkyBorder, width: 0.8),
                        ),
                      ),
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF38BDF8), kSkyDark],
                                  ),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: const Icon(Icons.handyman_rounded,
                                    size: 18, color: Colors.white),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _saving
                                          ? '$kFirmName (Syncing...)'
                                          : kFirmName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15.5,
                                        color: kInkDark,
                                      ),
                                    ),
                                    Text(
                                      '${widget.roleLabel} · ${data.stock.length} SKU · $syncLabel',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: _saving
                                            ? kSkyDark
                                            : ((fromCache ||
                                                    effectivePending > 0)
                                                ? const Color(0xFFB45309)
                                                : const Color(0xFF0F766E)),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Quotations / Drafts',
                                icon: Badge(
                                  isLabelVisible: data.quotations.isNotEmpty,
                                  label: Text('${data.quotations.length}'),
                                  child: const Icon(
                                    Icons.request_quote_outlined,
                                    size: 20,
                                    color: kSkyDark,
                                  ),
                                ),
                                onPressed: () =>
                                    _showQuotationsSheet(context, data),
                              ),
                              IconButton(
                                icon: Icon(
                                  data.muteSound
                                      ? Icons.volume_off_rounded
                                      : Icons.volume_up_rounded,
                                  size: 20,
                                  color: data.muteSound ? kInkMuted : kSkyDark,
                                ),
                                tooltip: data.muteSound
                                    ? 'Unmute Sound'
                                    : 'Mute Sound',
                                onPressed: () {
                                  final next = !data.muteSound;
                                  CounterFeedback.soundEnabled = !next;
                                  _saveFast(data.copyWith(muteSound: next),
                                      previousData: data);
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.more_vert_rounded,
                                    color: kInkDark),
                                tooltip: 'More Tools',
                                onPressed: () => _showMoreSheet(context, data),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  body: AmbientGlassBackground(
                    child: Padding(
                      padding: EdgeInsets.only(
                        top: MediaQuery.of(context).padding.top + 60,
                      ),
                      child: IndexedStack(
                        index: _tab,
                        children: pages,
                      ),
                    ),
                  ),
                  floatingActionButton: FloatingActionButton.extended(
                    backgroundColor: kSkyPrimary,
                    foregroundColor: Colors.white,
                    onPressed: () {
                      CounterFeedback.tapLight();
                      _openCreateInvoiceSheet(context, data);
                    },
                    icon: const Icon(Icons.receipt_long_rounded, size: 20),
                    label: const Text(
                      'New Bill',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  bottomNavigationBar: FloatingGlassNavBar(
                    currentIndex: _tab,
                    onTap: (i) {
                      CounterFeedback.tapLight();
                      setState(() => _tab = i);
                    },
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
