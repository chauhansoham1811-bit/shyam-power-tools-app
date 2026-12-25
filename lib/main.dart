import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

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
import 'package:url_launcher/url_launcher.dart';

typedef JsonMap = Map<String, dynamic>;

const String kFirmName = 'Shyam Power Tools';
const String kFirmAddress = 'Katargam, Surat - 395004';
const String kFirmPhones = '93289 40531 | 94262 32123';
const String kDocPath = 'businesses/shyam_power_tools';
const String kMetaDocPath = 'businesses/shyam_power_tools_meta';

const int kAppVersionCode = 1;
const String kDefaultUserId = 'soham';
const String kDefaultEmail = 'chauhansoham1811@gmail.com';
const String kPapaUid = 'OWNER1981';
const String kPapaPass = '26011981';

const Color kBgWhite = Color(0xFFF4F9FF);
const Color kSurfaceWhite = Color(0xFFFFFFFF);
const Color kSkyTint = Color(0xFFDCF2FF);
const Color kSkyLight = Color(0xFFEFF8FF);
const Color kSkyBorder = Color(0xFFBAE6FD);
const Color kSkyPrimary = Color(0xFF0284C7);
const Color kSkyDark = Color(0xFF0369A1);
const Color kInkDark = Color(0xFF0F172A);
const Color kInkMuted = Color(0xFF475569);

const List<String> kFixedCategories = ['Tools', 'Spare Parts', 'Accessories'];
const int kLowStockThreshold = 2;

enum PrintFormat {
  a4Duplicate('A4 (2x A5: Original + Duplicate)', PdfPageFormat.a4),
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

final NumberFormat _inrFmt =
    NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final NumberFormat _pdfRsFmt =
    NumberFormat.currency(locale: 'en_IN', symbol: 'Rs. ', decimalDigits: 0);

String fmtINR(num value) => _inrFmt.format(value);
String fmtPdfRs(num value) => _pdfRsFmt.format(value);

class CounterFeedback {
  static bool soundEnabled = true;

  static Future<void> tapLight() => HapticFeedback.lightImpact();

  static Future<void> warningMedium() async {
    await HapticFeedback.mediumImpact();
    if (soundEnabled) await SystemSound.play(SystemSoundType.alert);
  }

  static Future<void> itemAdded() async {
    await HapticFeedback.selectionClick();
    if (soundEnabled) await SystemSound.play(SystemSoundType.click);
  }

  static Future<void> billSaved() async {
    await HapticFeedback.lightImpact();
    if (soundEnabled) await SystemSound.play(SystemSoundType.click);
  }
}

class SessionState {
  static bool papaDirectSession = false;
}

class GlassSurface extends StatelessWidget {
  final Widget child;
  final double radius;
  final double blur;
  final EdgeInsetsGeometry padding;

  const GlassSurface({
    super.key,
    required this.child,
    this.radius = 20,
    this.blur = 14,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.86),
                  kSkyLight.withValues(alpha: 0.74),
                  kSkyTint.withValues(alpha: 0.62),
                ],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.85)),
              boxShadow: [
                BoxShadow(
                  color: kSkyDark.withValues(alpha: 0.06),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

Future<bool> openWhatsAppDirect({
  required BuildContext context,
  required String phoneRaw,
  required String message,
}) async {
  var digits = phoneRaw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('91') && digits.length > 10) {
    digits = digits.substring(digits.length - 10);
  }
  final encoded = Uri.encodeComponent(message);
  final waUri = digits.isEmpty
      ? Uri.parse('https://wa.me/?text=$encoded')
      : Uri.parse('https://wa.me/91$digits?text=$encoded');

  try {
    final launched =
        await launchUrl(waUri, mode: LaunchMode.externalApplication);
    if (launched) return true;
  } catch (_) {}

  await Clipboard.setData(ClipboardData(text: message));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Could not open WhatsApp directly. Message copied to clipboard.',
        ),
      ),
    );
  }
  return false;
}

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
    required int overdueCount,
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
      'Sales: ${fmtINR(todaySales)} | Collected: ${fmtINR(todayCollection)} | Overdue 21d+: $overdueCount',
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
          backgroundColor: Colors.transparent,
          foregroundColor: kInkDark,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.transparent,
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
          color: kSurfaceWhite.withValues(alpha: 0.88),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: kSkyBorder),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.88),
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
      duration: const Duration(milliseconds: 500),
    );
    _fade = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutBack),
    );
    _animCtrl.forward();
    Future.delayed(const Duration(milliseconds: 650), () {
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
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFBAE6FD), kSkyLight, kBgWhite],
          ),
        ),
        child: Center(
          child: FadeTransition(
            opacity: _fade,
            child: ScaleTransition(
              scale: _scale,
              child: GlassSurface(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        gradient: const LinearGradient(
                          colors: [Color(0xFF38BDF8), kSkyDark],
                        ),
                      ),
                      child: const Icon(Icons.handyman_rounded,
                          size: 44, color: Colors.white),
                    ),
                    const SizedBox(height: 14),
                    const Text(kFirmName,
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: kInkDark)),
                    const Text('Counter-First Glass Billing',
                        style: TextStyle(
                            color: kSkyDark, fontWeight: FontWeight.w600)),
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
            'A mandatory update is available. Please install it to continue.';

        if (minVer > kAppVersionCode) {
          return Scaffold(
            body: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFBAE6FD), kSkyLight, kBgWhite],
                ),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: GlassSurface(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(Icons.system_update_rounded,
                            size: 48, color: kSkyDark),
                        const SizedBox(height: 10),
                        const Text('Update Required',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        Text(notes, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                              backgroundColor: kSkyPrimary),
                          onPressed: apkUrl.isEmpty
                              ? null
                              : () => launchUrl(
                                    Uri.parse(apkUrl),
                                    mode: LaunchMode.externalApplication,
                                  ),
                          icon: const Icon(Icons.download_rounded),
                          label: const Text('Download & Install APK'),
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
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        if (snap.data != null || SessionState.papaDirectSession) {
          return HomeShell(
            role: snap.data != null ? 'OWNER' : 'PAPA_DIRECT',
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
          () => _error = e.message ?? 'Failed to send password reset link.');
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
            child: GlassSurface(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(kFirmName,
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: kInkDark)),
                  const Text('Secure Vault Sign-In (UID / Email)',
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
                        icon: Icon(_obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _loading ? null : _forgotPassword,
                      child: const Text('Forgot Password?',
                          style: TextStyle(
                              color: kSkyDark, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(height: 4),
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
    );
  }
}

class SmoothInrText extends StatelessWidget {
  final double value;
  final TextStyle? style;
  const SmoothInrText({super.key, required this.value, this.style});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text(fmtINR(v), style: style),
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
  final List<JsonMap> activityLogs;
  final Map<String, JsonMap> partyLastRates;
  final Map<String, JsonMap> monthlyTargets;
  final int nextInvoiceSeq;
  final String ownerUid;
  final String activeDeviceId;
  final bool muteSound;
  final String appPin;
  final String lastBackupDate;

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
      activityLogs: castList(map['activityLogs']),
      partyLastRates: castMap(map['partyLastRates']),
      monthlyTargets: castMap(map['monthlyTargets']),
      nextInvoiceSeq: (settings['nextInvoiceSeq'] as num?)?.toInt() ?? 1,
      ownerUid: map['ownerUid']?.toString() ?? '',
      activeDeviceId: settings['activeDeviceId']?.toString() ?? '',
      muteSound: settings['muteSound'] == true,
      appPin: settings['appPin']?.toString() ?? '',
      lastBackupDate: settings['lastBackupDate']?.toString() ?? '',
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
    final p =
        parties.firstWhere((e) => e['id'] == partyId, orElse: () => const {});
    double sum = (p['openingBalance'] as num?)?.toDouble() ?? 0;
    for (final inv in invoices) {
      if (!isCancelled(inv) && inv['partyId'] == partyId) {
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
      return now.difference(d).inDays >= 21 &&
          partyBalance(inv['partyId']?.toString() ?? '') > 0;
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

class _DraftItemTile extends StatefulWidget {
  final JsonMap item;
  final int availableStock;
  final bool flash;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  const _DraftItemTile({
    super.key,
    required this.item,
    required this.availableStock,
    this.flash = false,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  State<_DraftItemTile> createState() => _DraftItemTileState();
}

class _DraftItemTileState extends State<_DraftItemTile> {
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
      duration: const Duration(milliseconds: 220),
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: widget.flash
            ? const Color(0xFFBAE6FD)
            : (overStock
                ? const Color(0xFFFEF2F2)
                : (zeroRate ? const Color(0xFFFFFBEB) : kSkyLight)),
        borderRadius: BorderRadius.circular(12),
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
                      color: kInkDark),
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
              Text(fmtINR(qty * rate),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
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
          const SizedBox(height: 4),
          TextField(
            controller: _noteCtrl,
            style: const TextStyle(fontSize: 11),
            decoration: const InputDecoration(
              hintText: 'Item note (e.g. Warranty 6M, Open Box)',
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            ),
            onChanged: (_) => _recalc(),
          ),
        ],
      ),
    );
  }
}

List<List<JsonMap>> _chunkItemsSmart(List<JsonMap> items, int baseChunkSize) {
  final hasLongNames = items.any((e) =>
      ('${e['name'] ?? ''} ${e['hsn'] ?? ''} ${e['note'] ?? ''}').length > 34);
  final effectiveSize =
      hasLongNames ? math.max(10, baseChunkSize - 3) : baseChunkSize;
  final out = <List<JsonMap>>[];
  for (int i = 0; i < items.length; i += effectiveSize) {
    out.add(items.sublist(i, math.min(i + effectiveSize, items.length)));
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
  final parsedDate =
      DateTime.tryParse(inv['date']?.toString() ?? '') ?? DateTime.now();
  final displayDate = DateFormat('dd-MM-yyyy').format(parsedDate);
  final billNo = inv['billNo']?.toString() ?? 'SPT-0001';
  final cancelled = BusinessData.isCancelled(inv);
  final isEstimate =
      inv['docType'] == 'estimate' || inv['status'] == 'quotation';

  return pw.Container(
    padding: pw.EdgeInsets.all(compact ? 6 : 14),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: PdfColors.grey500, width: 0.7),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              cancelled
                  ? 'INVOICE (CANCELLED)'
                  : (isEstimate ? 'ESTIMATE / QUOTATION' : 'TAX-FREE INVOICE'),
              style: pw.TextStyle(
                  fontSize: compact ? 13 : 22, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text('$copyTag · $pageNo/$totalPages',
                style: pw.TextStyle(fontSize: compact ? 7 : 9)),
          ],
        ),
        pw.SizedBox(height: 3),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('$kFirmName | $kFirmPhones',
                style: pw.TextStyle(fontSize: compact ? 7 : 9)),
            pw.Text(
                'Bill: $billNo | Party: ${inv['partyName'] ?? ''} | $displayDate',
                style: pw.TextStyle(fontSize: compact ? 7 : 9)),
          ],
        ),
        pw.Divider(thickness: 0.7),
        ...slipItems.asMap().entries.map((entry) {
          final idx = startIndex + entry.key + 1;
          final e = entry.value;
          return pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
            child: pw.Row(
              children: [
                pw.Expanded(
                    flex: 5,
                    child: pw.Text('$idx. ${e['name'] ?? ''}',
                        style: pw.TextStyle(fontSize: compact ? 7 : 9))),
                pw.Expanded(
                    flex: 2,
                    child: pw.Text('${e['qty']}',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: compact ? 7 : 9))),
                pw.Expanded(
                    flex: 2,
                    child: pw.Text(fmtPdfRs((e['rate'] as num?) ?? 0),
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: compact ? 7 : 9))),
                pw.Expanded(
                    flex: 2,
                    child: pw.Text(fmtPdfRs((e['amount'] as num?) ?? 0),
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(fontSize: compact ? 7 : 9))),
              ],
            ),
          );
        }),
        if (showTotals) ...[
          pw.Divider(thickness: 0.7),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                  'Disc: ${fmtPdfRs(discount)} | Trn: ${fmtPdfRs(transport)} | Rnd: ${fmtPdfRs(roundOff)}',
                  style: pw.TextStyle(fontSize: compact ? 7 : 8.5)),
              pw.Text(
                  'Bill: ${fmtPdfRs(billTotal)} | Net: ${fmtPdfRs(netPayable)}',
                  style: pw.TextStyle(
                      fontSize: compact ? 8 : 10,
                      fontWeight: pw.FontWeight.bold)),
            ],
          ),
        ],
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
    final chunks = _chunkItemsSmart(allItems, 16);
    int startIdx = 0;
    for (int i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      final curStart = startIdx;
      final isLast = i == chunks.length - 1;
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(12),
          build: (_) => pw.Column(
            children: [
              pw.Expanded(
                child: _invoiceSlip(inv, chunk,
                    startIndex: curStart,
                    pageNo: i + 1,
                    totalPages: chunks.length,
                    showTotals: isLast,
                    copyTag: 'ORIGINAL (A5)',
                    compact: true),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 3),
                child: pw.Text('- - - CUT HERE (2x A5 ON A4) - - -',
                    style: const pw.TextStyle(fontSize: 7)),
              ),
              pw.Expanded(
                child: _invoiceSlip(inv, chunk,
                    startIndex: curStart,
                    pageNo: i + 1,
                    totalPages: chunks.length,
                    showTotals: isLast,
                    copyTag: 'DUPLICATE (A5)',
                    compact: true),
              ),
            ],
          ),
        ),
      );
      startIdx += chunk.length;
    }
  } else {
    final chunks = _chunkItemsSmart(allItems, 24);
    int startIdx = 0;
    for (int i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      final curStart = startIdx;
      doc.addPage(
        pw.Page(
          pageFormat: format.pageFormat,
          margin: const pw.EdgeInsets.all(14),
          build: (_) => _invoiceSlip(inv, chunk,
              startIndex: curStart,
              pageNo: i + 1,
              totalPages: chunks.length,
              showTotals: i == chunks.length - 1,
              copyTag: format.name.toUpperCase(),
              compact: format != PrintFormat.a4Single),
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
    backgroundColor: Colors.transparent,
    builder: (_) => StatefulBuilder(
      builder: (ctx, setLocal) => GlassSurface(
        radius: 26,
        padding: const EdgeInsets.all(10),
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.88,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<PrintFormat>(
                      value: selected,
                      decoration: const InputDecoration(
                          labelText: 'Print Format', isDense: true),
                      items: PrintFormat.values
                          .map((f) => DropdownMenuItem(
                              value: f, child: Text(f.label)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setLocal(() => selected = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: kSkyPrimary),
                    icon: const Icon(Icons.share, color: Colors.white),
                    onPressed: () async {
                      final bytes =
                          await buildInvoicePdfBytes(inv, format: selected);
                      await Printing.sharePdf(
                          bytes: bytes, filename: '${inv['billNo']}.pdf');
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: PdfPreview(
                  key: ValueKey(selected),
                  build: (_) => buildInvoicePdfBytes(inv, format: selected),
                  canChangePageFormat: false,
                  canChangeOrientation: false,
                  canDebug: false,
                ),
              ),
            ],
          ),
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
          pw.Text('$kFirmName - Stock ($titleLabel) - $today',
              style:
                  pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: ['Item', 'Qty', 'Rate', 'Value'],
            data: stock.map((s) {
              final qty = (s['qty'] as num?)?.toInt() ?? 0;
              final rate = (s['rate'] as num?)?.toDouble() ?? 0;
              return ['${s['name']}', '$qty', fmtPdfRs(rate), fmtPdfRs(qty * rate)];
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
  String rangeLabel = 'FY 2026-27',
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
  for (final b in bills.where((x) => inRange(x['date']))) {
    final cancelled = BusinessData.isCancelled(b);
    rows.add([
      '${b['date']}',
      'Invoice ${b['billNo']}${cancelled ? ' [CANCELLED]' : ''}',
      fmtPdfRs(cancelled ? 0 : ((b['grandTotal'] as num?)?.toDouble() ?? 0)),
      '-',
    ]);
  }
  for (final p in payments.where((x) => inRange(x['date']))) {
    rows.add(['${p['date']}', 'Payment ${p['note'] ?? ''}', '-', fmtPdfRs((p['amount'] as num?) ?? 0)]);
  }
  for (final cn in returns.where((x) => inRange(x['date']))) {
    rows.add(['${cn['date']}', 'Credit Note ${cn['reason'] ?? ''}', '-', fmtPdfRs((cn['amount'] as num?) ?? 0)]);
  }

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('$kFirmName - ${party['name']} Ledger ($rangeLabel)',
              style:
                  pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Particulars', 'Debit', 'Credit'],
            data: rows,
          ),
          pw.SizedBox(height: 10),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text('Closing Balance: ${fmtPdfRs(balance)}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          ),
        ],
      ),
    ),
  );
  return doc.save();
}

class HomeShell extends StatefulWidget {
  final String role;
  final Future<void> Function() onSignOut;
  const HomeShell({super.key, required this.role, required this.onSignOut});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  bool _saving = false;
  bool _pinUnlocked = false;
  String? _lastNotifiedDay;
  final String _deviceId = 'dev_${DateTime.now().millisecondsSinceEpoch % 100000}';
  final _docRef = FirebaseFirestore.instance.doc(kDocPath);

  BusinessData _withLog(BusinessData d, String action) {
    final nowIso = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
    return d.copyWith(activityLogs: [
      {'time': nowIso, 'action': action, 'by': widget.role},
      ...d.activityLogs.take(49),
    ]);
  }

  void _toastUndo(String label, BusinessData previous) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label removed.'),
        action: SnackBarAction(label: 'Undo', onPressed: () => _save(previous)),
      ),
    );
  }

  Future<void> _save(BusinessData d) async {
    if (_saving) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null && !SessionState.papaDirectSession) return;
    setState(() => _saving = true);
    try {
      final owner = d.ownerUid.isEmpty ? (user?.uid ?? kPapaUid) : d.ownerUid;
      final devId = d.activeDeviceId.isEmpty ? _deviceId : d.activeDeviceId;
      await _docRef.set({
        ...d.copyWith(ownerUid: owner, activeDeviceId: devId).toJsonMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Saved offline. Will sync when online.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _verifyPinIfSet(BuildContext context, BusinessData d) async {
    if (d.appPin.isEmpty) return true;
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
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
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Verify')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim() == d.appPin) return true;
    if (ok == true && context.mounted) {
      CounterFeedback.warningMedium();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Wrong PIN!')));
    }
    return false;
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
        map[id]!['qty'] = ((map[id]!['qty'] as num?)?.toInt() ?? 0) + qty;
      }
    }
    return map.values.toList();
  }

  Future<void> _permanentDeleteCancelled(
      BuildContext context, BusinessData d, JsonMap inv) async {
    CounterFeedback.warningMedium();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Permanently Delete Cancelled Bill?'),
        content: Text(
          'Are you sure you want to permanently delete ${inv['billNo']} (${inv['partyName']})? This cannot be undone.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete Forever'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final nextInvoices =
        d.invoices.where((e) => e['id'] != inv['id']).toList();
    await _save(_withLog(
      d.copyWith(invoices: nextInvoices),
      'Permanently deleted cancelled bill ${inv['billNo']}',
    ));
  }

  Future<void> _resetEntireApp(BuildContext context, BusinessData d) async {
    final passCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Reset Entire App'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'This will delete all bills, stock, parties, payments, and logs. Enter your password to confirm.',
            ),
            const SizedBox(height: 10),
            TextField(
              controller: passCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset App'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final user = FirebaseAuth.instance.currentUser;
    var verified = false;
    if (user != null && user.email != null) {
      try {
        final cred = EmailAuthProvider.credential(
            email: user.email!, password: passCtrl.text);
        await user.reauthenticateWithCredential(cred);
        verified = true;
      } catch (_) {}
    } else if (passCtrl.text == kPapaPass) {
      verified = true;
    }

    if (!verified) {
      CounterFeedback.warningMedium();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password verification failed.')),
        );
      }
      return;
    }

    final empty = BusinessData(
      stock: const [],
      parties: const [],
      invoices: const [],
      quotations: const [],
      payments: const [],
      creditNotes: const [],
      stockAdjustments: const [],
      activityLogs: [
        {
          'time': DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now()),
          'action': 'Full app reset executed',
          'by': widget.role,
        }
      ],
      partyLastRates: const {},
      monthlyTargets: const {},
      nextInvoiceSeq: 1,
      ownerUid: d.ownerUid,
      activeDeviceId: _deviceId,
      muteSound: d.muteSound,
      appPin: d.appPin,
      lastBackupDate: '',
    );
    await _save(empty);
    CounterFeedback.billSaved();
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

  void _showMoreSheet(BuildContext context, BusinessData data) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => GlassSurface(
        radius: 26,
        child: SafeArea(
          child: Wrap(
            children: [
              SwitchListTile(
                secondary: Icon(
                    data.muteSound
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    color: kSkyDark),
                title: const Text('Mute Counter Sound'),
                value: data.muteSound,
                onChanged: (val) async {
                  CounterFeedback.soundEnabled = !val;
                  await _save(data.copyWith(muteSound: val));
                  if (context.mounted) Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline_rounded, color: kSkyDark),
                title: Text(
                    data.appPin.isEmpty ? 'Set App Lock PIN' : 'Change PIN'),
                onTap: () {
                  Navigator.pop(context);
                  _setPinDialog(context, data);
                },
              ),
              ListTile(
                leading: const Icon(Icons.history_rounded, color: kSkyDark),
                title: const Text('Activity Log'),
                onTap: () {
                  Navigator.pop(context);
                  _showActivityLogSheet(context, data);
                },
              ),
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
                title: const Text('Daily Closing'),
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
                leading: const Icon(Icons.restart_alt_rounded,
                    color: Colors.redAccent),
                title: const Text('Reset Entire App (Password)'),
                onTap: () {
                  Navigator.pop(context);
                  _resetEntireApp(context, data);
                },
              ),
              ListTile(
                leading: const Icon(Icons.logout_rounded, color: kSkyDark),
                title: const Text('Sign Out'),
                onTap: () {
                  Navigator.pop(context);
                  widget.onSignOut();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _setPinDialog(BuildContext context, BusinessData d) async {
    final ctrl = TextEditingController(text: d.appPin);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('App Lock PIN'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(labelText: '4-6 Digit PIN'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save PIN')),
        ],
      ),
    );
    if (ok != true) return;
    await _save(_withLog(d.copyWith(appPin: ctrl.text.trim()), 'Updated PIN'));
  }

  void _showActivityLogSheet(BuildContext context, BusinessData d) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => GlassSurface(
        radius: 26,
        child: SizedBox(
          height: 320,
          child: ListView.builder(
            itemCount: d.activityLogs.length,
            itemBuilder: (_, i) {
              final log = d.activityLogs[i];
              return ListTile(
                dense: true,
                title: Text('${log['action']}'),
                subtitle: Text('${log['time']} · ${log['by'] ?? ''}'),
              );
            },
          ),
        ),
      ),
    );
  }

  void _showQuotationsSheet(BuildContext context, BusinessData d) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => GlassSurface(
        radius: 26,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Saved Drafts / Quotations',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ...d.quotations.take(10).map((q) => ListTile(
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

  Future<void> _shareJsonBackup(BusinessData d) async {
    final jsonStr = const JsonEncoder.withIndent('  ').convert(d.toJsonMap());
    final bytes = Uint8List.fromList(utf8.encode(jsonStr));
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'shyam_power_tools_backup_$stamp.json',
    );
    await _save(_withLog(
        d.copyWith(lastBackupDate: today), 'Exported JSON backup'));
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
          decoration: const InputDecoration(hintText: 'Paste JSON here...'),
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
    final decoded = jsonDecode(ctrl.text.trim());
    if (decoded is! Map) return;
    final restored = BusinessData.fromMap(JsonMap.from(decoded));
    await _save(_withLog(
      restored.copyWith(ownerUid: d.ownerUid, activeDeviceId: _deviceId),
      'Restored JSON backup',
    ));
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

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add Manual Item (No Stock Cut)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Item Name')),
              const SizedBox(height: 6),
              TextField(
                  controller: hsnCtrl,
                  decoration: const InputDecoration(labelText: 'HSN / Code')),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: qtyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Qty'))),
                  const SizedBox(width: 6),
                  Expanded(
                      child: TextField(
                          controller: rateCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Rate'))),
                ],
              ),
              const SizedBox(height: 6),
              TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'Note')),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add')),
        ],
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;
    final qty = (int.tryParse(qtyCtrl.text.trim()) ?? 1).clamp(1, 999999);
    final rate = (double.tryParse(rateCtrl.text.trim()) ?? 0).clamp(0, 99999999);
    CounterFeedback.itemAdded();
    onAddManual({
      'itemId': 'manual_${DateTime.now().microsecondsSinceEpoch}',
      'manual': true,
      'name': nameCtrl.text.trim(),
      'hsn': hsnCtrl.text.trim(),
      'note': noteCtrl.text.trim(),
      'category': 'Manual',
      'qty': qty,
      'rate': rate,
      'amount': qty * rate,
    });
  }

  Future<void> _openCreateInvoiceSheet(
      BuildContext context, BusinessData d) async {
    String? partyId =
        d.parties.isNotEmpty ? d.parties.first['id'].toString() : '__WALK_IN__';
    String docType = 'tax_free';
    final dateCtrl =
        TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
    final partySearchCtrl = TextEditingController();
    final walkInCtrl = TextEditingController();
    final biltyCtrl = TextEditingController();
    final discCtrl = TextEditingController(text: '0');
    final transCtrl = TextEditingController(text: '0');
    final searchCtrl = TextEditingController();
    final draftItems = <JsonMap>[];
    bool showPicker = true;
    String? flashItemId;

    double rateForPartyItem(String pId, JsonMap stockItem) {
      final itemId = stockItem['id'].toString();
      final saved =
          (d.partyLastRates['${pId}_$itemId']?['rate'] as num?)?.toDouble();
      return saved ?? ((stockItem['rate'] as num?)?.toDouble() ?? 0);
    }

    void addDraft(void Function(void Function()) setLocal, JsonMap s) {
      final itemId = s['id'].toString();
      final rate = rateForPartyItem(partyId ?? '', s);
      final idx = draftItems.indexWhere((e) => e['itemId'] == itemId);
      CounterFeedback.itemAdded();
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
          'name': s['name'].toString(),
          'hsn': s['hsn']?.toString() ?? '',
          'note': '',
          'category': s['category']?.toString() ?? 'Tools',
          'qty': 1,
          'rate': rate,
          'amount': rate,
        });
      }
      setLocal(() => flashItemId = itemId);
      Future.delayed(const Duration(milliseconds: 260), () {
        if (context.mounted) setLocal(() => flashItemId = null);
      });
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final isWalkIn = partyId == '__WALK_IN__' || d.parties.isEmpty;
          final partyObj = !isWalkIn
              ? d.parties.firstWhere((e) => e['id'].toString() == partyId,
                  orElse: () => const {'name': 'Cash Customer', 'phone': ''})
              : const {'name': 'Cash Customer', 'phone': ''};

          final pq = partySearchCtrl.text.trim().toLowerCase();
          final partyMatches = pq.isEmpty
              ? d.parties
              : d.parties
                  .where((p) =>
                      (p['name']?.toString().toLowerCase() ?? '').contains(pq))
                  .toList();

          final q = searchCtrl.text.trim().toLowerCase();
          final matches = q.isEmpty
              ? d.stock
              : d.stock
                  .where((s) =>
                      (s['name']?.toString().toLowerCase() ?? '').contains(q))
                  .toList();

          final prevBalance = isWalkIn
              ? 0.0
              : d.partyBalance(partyId!).clamp(0.0, double.infinity);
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

          return GlassSurface(
            radius: 26,
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.92,
              child: Padding(
                padding: EdgeInsets.only(
                    bottom: MediaQuery.of(ctx).viewInsets.bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Bill #SPT-${d.nextInvoiceSeq} · ${draftItems.length}',
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w800)),
                        Row(
                          children: [
                            TextButton.icon(
                              onPressed: () => _openManualItemDialog(
                                  ctx, (it) => setLocal(() => draftItems.add(it))),
                              icon: const Icon(Icons.edit_note_rounded, size: 17),
                              label: const Text('Manual'),
                            ),
                            TextButton.icon(
                              onPressed: () =>
                                  setLocal(() => showPicker = !showPicker),
                              icon: Icon(showPicker
                                  ? Icons.keyboard_arrow_up
                                  : Icons.add_circle_outline),
                              label: Text(showPicker ? 'Hide' : 'Stock'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    SegmentedButton<String>(
                      selected: {docType},
                      onSelectionChanged: (v) =>
                          setLocal(() => docType = v.first),
                      segments: const [
                        ButtonSegment(
                            value: 'tax_free', label: Text('Tax-Free Bill')),
                        ButtonSegment(
                            value: 'estimate', label: Text('Estimate / Rough')),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<String>(
                            value: isWalkIn ? '__WALK_IN__' : partyId,
                            decoration: const InputDecoration(
                                labelText: 'Party', isDense: true),
                            items: [
                              const DropdownMenuItem(
                                  value: '__WALK_IN__',
                                  child: Text('Cash / Walk-in Party')),
                              ...d.parties.map((p) => DropdownMenuItem(
                                    value: p['id'].toString(),
                                    child: Text(p['name'].toString()),
                                  )),
                            ],
                            onChanged: (v) => setLocal(() => partyId = v),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: biltyCtrl,
                            decoration: const InputDecoration(
                                labelText: 'LR No.', isDense: true),
                          ),
                        ),
                      ],
                    ),
                    if (isWalkIn) ...[
                      const SizedBox(height: 6),
                      TextField(
                        controller: walkInCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Cash Party Name (Not in List)',
                            isDense: true),
                      ),
                    ],
                    if (showPicker) ...[
                      const SizedBox(height: 6),
                      TextField(
                        controller: searchCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Search Stock Item',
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
                            return ListTile(
                              dense: true,
                              title: Text('${s['name']}'),
                              subtitle: Text('Stk:${s['qty']} · ${fmtINR((s['rate'] as num?) ?? 0)}'),
                              trailing: const Icon(Icons.add_circle_outline,
                                  color: kSkyPrimary),
                              onTap: () => addDraft(setLocal, s),
                            );
                          },
                        ),
                      ),
                    ],
                    Expanded(
                      child: draftItems.isEmpty
                          ? const Center(
                              child: Text(
                                  'Select a Stock item above or tap "Manual".'))
                          : ListView.builder(
                              itemCount: draftItems.length,
                              itemBuilder: (_, idx) {
                                final it = draftItems[idx];
                                final stockObj = d.stock.firstWhere(
                                  (s) => s['id'] == it['itemId'],
                                  orElse: () => const {'qty': 0},
                                );
                                return _DraftItemTile(
                                  key: ValueKey('draft_${it['itemId']}_$idx'),
                                  item: it,
                                  availableStock:
                                      (stockObj['qty'] as num?)?.toInt() ?? 0,
                                  flash: flashItemId == it['itemId'],
                                  onChanged: () => setLocal(() {}),
                                  onRemove: () =>
                                      setLocal(() => draftItems.removeAt(idx)),
                                );
                              },
                            ),
                    ),
                    Row(
                      children: [
                        Expanded(
                            child: TextField(
                                controller: dateCtrl,
                                decoration: const InputDecoration(
                                    labelText: 'Date', isDense: true))),
                        const SizedBox(width: 6),
                        Expanded(
                            child: TextField(
                                controller: discCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                    labelText: 'Disc', isDense: true),
                                onChanged: (_) => setLocal(() {}))),
                        const SizedBox(width: 6),
                        Expanded(
                            child: TextField(
                                controller: transCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                    labelText: 'Trn', isDense: true),
                                onChanged: (_) => setLocal(() {}))),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Bill: ${fmtINR(billTotal)}',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('Net: ${fmtINR(netPayable)}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, color: kSkyDark)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: kSkyPrimary),
                      onPressed: draftItems.isEmpty
                          ? null
                          : () async {
                              var finalPartyName = partyObj['name'].toString();
                              var finalPartyId = partyId ?? 'walk_in';
                              var finalPhone = partyObj['phone']?.toString() ?? '';

                              if (isWalkIn) {
                                final typed = walkInCtrl.text.trim();
                                if (typed.isNotEmpty) {
                                  CounterFeedback.warningMedium();
                                  final proceed = await showDialog<bool>(
                                    context: ctx,
                                    builder: (_) => AlertDialog(
                                      title: const Text('Party Not in List'),
                                      content: Text(
                                        'This party ("$typed") is not in your list. Do you want to create a bill under this name?',
                                      ),
                                      actions: [
                                        TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, false),
                                            child: const Text('Cancel')),
                                        FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, true),
                                            child: const Text('Create Bill')),
                                      ],
                                    ),
                                  );
                                  if (proceed != true) return;
                                  finalPartyName = typed;
                                } else {
                                  finalPartyName = 'Cash Customer';
                                }
                                finalPartyId = 'walk_in';
                              }

                              final zeroItems = draftItems
                                  .where((it) =>
                                      ((it['rate'] as num?)?.toDouble() ?? 0) <=
                                      0)
                                  .toList();
                              if (zeroItems.isNotEmpty) {
                                CounterFeedback.warningMedium();
                                final proceed = await showDialog<bool>(
                                  context: ctx,
                                  builder: (_) => AlertDialog(
                                    title: const Text('₹0 Rate Warning!'),
                                    content: Text(
                                      '${zeroItems.length} item(s) have a ₹0 rate:\n${zeroItems.map((e) => e['name']).join(', ')}\n\nAre you sure you want to save?',
                                    ),
                                    actions: [
                                      TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, false),
                                          child: const Text('Check Again')),
                                      FilledButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, true),
                                          child: const Text('Save Anyway')),
                                    ],
                                  ),
                                );
                                if (proceed != true) return;
                              }

                              final billNo =
                                  'SPT-${d.nextInvoiceSeq.toString().padLeft(4, '0')}';
                              final inv = <String, dynamic>{
                                'id':
                                    'inv_${DateTime.now().millisecondsSinceEpoch}',
                                'status': 'active',
                                'docType': docType,
                                'billNo': billNo,
                                'biltyNo': biltyCtrl.text.trim(),
                                'partyId': finalPartyId,
                                'partyName': finalPartyName,
                                'partyPhone': finalPhone,
                                'date': billDate,
                                'items': List<JsonMap>.from(draftItems),
                                'discount': discount,
                                'transport': transport,
                                'roundOff': roundOff,
                                'grandTotal': billTotal,
                                'previousBalance': prevBalance,
                                'netPayable': netPayable,
                              };

                              final updatedStock = d.stock.map((s) {
                                final sold = draftItems.firstWhere(
                                  (e) =>
                                      e['manual'] != true &&
                                      e['itemId'] == s['id'],
                                  orElse: () => const {},
                                );
                                if (sold.isEmpty) return s;
                                final cur = (s['qty'] as num?)?.toInt() ?? 0;
                                final used = (sold['qty'] as num?)?.toInt() ?? 0;
                                return {
                                  ...s,
                                  'qty': (cur - used).clamp(0, 999999)
                                };
                              }).toList();

                              await _save(_withLog(
                                d.copyWith(
                                  stock: updatedStock,
                                  invoices: [inv, ...d.invoices],
                                  nextInvoiceSeq: d.nextInvoiceSeq + 1,
                                ),
                                'Created $billNo for $finalPartyName',
                              ));
                              CounterFeedback.billSaved();
                              if (context.mounted) {
                                Navigator.pop(context);
                                await openInvoicePreviewDialog(context, inv);
                              }
                            },
                      icon: const Icon(Icons.print_rounded),
                      label: const Text('Save & Print 2x A5'),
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

  void _showClosingSheet(BuildContext context, BusinessData d) {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final todaySales = d.invoices
        .where((i) => !BusinessData.isCancelled(i) && i['date'] == today)
        .fold<double>(
            0, (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));
    final todayPaid = d.payments
        .where((p) => p['date'] == today)
        .fold<double>(0, (s, p) => s + ((p['amount'] as num?)?.toDouble() ?? 0));

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => GlassSurface(
        radius: 26,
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
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => NotificationService.instance.showTestNow(
                  todaySales: todaySales, todayCollection: todayPaid),
              icon: const Icon(Icons.notifications_active),
              label: const Text('Test 12:00 AM Notification'),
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
        CounterFeedback.soundEnabled = !data.muteSound;

        if (currentUser != null &&
            data.ownerUid.isNotEmpty &&
            data.ownerUid != currentUser.uid) {
          return Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: widget.onSignOut,
                child: const Text('Sign Out'),
              ),
            ),
          );
        }

        if (data.appPin.isNotEmpty && !_pinUnlocked) {
          final pinCtrl = TextEditingController();
          return Scaffold(
            body: Center(
              child: GlassSurface(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_rounded, size: 48, color: kSkyPrimary),
                    const SizedBox(height: 10),
                    const Text('Enter App PIN',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: 220,
                      child: TextField(
                        controller: pinCtrl,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'PIN'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () {
                        if (pinCtrl.text.trim() == data.appPin) {
                          setState(() => _pinUnlocked = true);
                        } else {
                          CounterFeedback.warningMedium();
                        }
                      },
                      child: const Text('Unlock'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        _syncAlerts(data);

        Future<void> cancelInvoice(JsonMap inv, String reason) async {
          final okPin = await _verifyPinIfSet(context, data);
          if (!okPin) return;
          CounterFeedback.warningMedium();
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
          await _save(_withLog(
            data.copyWith(stock: nextStock, invoices: nextInvoices),
            'Cancelled ${inv['billNo']} ($reason)',
          ));
        }

        final pages = [
          DashboardTab(
            data: data,
            onSave: _save,
            onBackupNow: () => _shareJsonBackup(data),
            onCancelInvoice: cancelInvoice,
            onDeleteCancelled: (inv) =>
                _permanentDeleteCancelled(context, data, inv),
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
          extendBodyBehindAppBar: true,
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(64),
            child: GlassSurface(
              radius: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: SafeArea(
                bottom: false,
                child: Row(
                  children: [
                    const Icon(Icons.handyman_rounded, color: kSkyDark),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _saving
                                ? '$kFirmName (Saving...)'
                                : '$kFirmName · ${widget.role}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                          Text(
                            fromCache ? 'Offline Cache' : 'Cloud Synced',
                            style: const TextStyle(
                                fontSize: 10.5, color: kSkyDark),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.more_vert_rounded),
                      onPressed: () => _showMoreSheet(context, data),
                    ),
                  ],
                ),
              ),
            ),
          ),
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFBAE6FD), kSkyLight, kBgWhite],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 76),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 160),
                child: KeyedSubtree(key: ValueKey(_tab), child: pages[_tab]),
              ),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: kSkyPrimary,
            foregroundColor: Colors.white,
            onPressed: () => _openCreateInvoiceSheet(context, data),
            icon: const Icon(Icons.receipt_long),
            label: const Text('New Bill'),
          ),
          bottomNavigationBar: GlassSurface(
            radius: 0,
            padding: EdgeInsets.zero,
            child: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) {
                CounterFeedback.tapLight();
                setState(() => _tab = i);
              },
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
          ),
        );
      },
    );
  }
}

class DashboardTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  final VoidCallback onBackupNow;
  final Future<void> Function(JsonMap, String) onCancelInvoice;
  final Future<void> Function(JsonMap) onDeleteCancelled;
  final VoidCallback onOpenNewBill;
  final VoidCallback onOpenClosing;
  final ValueChanged<int> onGoTab;

  const DashboardTab({
    super.key,
    required this.data,
    required this.onSave,
    required this.onBackupNow,
    required this.onCancelInvoice,
    required this.onDeleteCancelled,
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

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final todayBills = data.invoices
        .where((i) => !BusinessData.isCancelled(i) && i['date'] == today)
        .toList();
    final todaySales = todayBills.fold<double>(
        0, (s, i) => s + ((i['grandTotal'] as num?)?.toDouble() ?? 0));
    final totalPending = data.parties.fold<double>(0, (s, p) {
      final b = data.partyBalance(p['id'].toString());
      return s + (b > 0 ? b : 0);
    });
    final stockValue = data.stock.fold<double>(
        0,
        (s, item) =>
            s +
            (((item['qty'] as num?)?.toInt() ?? 0) *
                ((item['rate'] as num?)?.toDouble() ?? 0)));

    final q = _search.trim().toLowerCase();
    final filteredBills = data.invoices.where((inv) {
      final cancelled = BusinessData.isCancelled(inv);
      if (_statusFilter == 'active' && cancelled) return false;
      if (_statusFilter == 'cancelled' && !cancelled) return false;
      if (q.isNotEmpty) {
        final hay =
            '${inv['billNo']} ${inv['partyName']} ${inv['biltyNo'] ?? ''}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return ListView.builder(
      cacheExtent: 600,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
      itemCount: filteredBills.length + 1,
      itemBuilder: (context, idx) {
        if (idx == 0) {
          return Column(
            children: [
              if (data.needsWeeklyBackup)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassSurface(
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.backup_outlined,
                          color: Color(0xFFB45309)),
                      title: const Text('Weekly JSON Backup Reminder'),
                      trailing: const Icon(Icons.download_rounded),
                      onTap: widget.onBackupNow,
                    ),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: GlassSurface(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Pending Receivable',
                              style: TextStyle(fontSize: 12, color: kInkMuted)),
                          SmoothInrText(
                              value: totalPending,
                              style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: kSkyDark)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GlassSurface(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Today Sales',
                              style: TextStyle(fontSize: 12, color: kInkMuted)),
                          SmoothInrText(
                              value: todaySales,
                              style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: kSkyPrimary)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              GlassSurface(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Stock Value: ${fmtINR(stockValue)}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextButton(
                        onPressed: widget.onOpenClosing,
                        child: const Text('Closing')),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Search Bill No., Party or LR',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _search = v),
              ),
              const SizedBox(height: 6),
              SegmentedButton<String>(
                selected: {_statusFilter},
                onSelectionChanged: (v) =>
                    setState(() => _statusFilter = v.first),
                segments: const [
                  ButtonSegment(value: 'all', label: Text('All')),
                  ButtonSegment(value: 'active', label: Text('Active')),
                  ButtonSegment(value: 'cancelled', label: Text('Cancelled')),
                ],
              ),
              const SizedBox(height: 6),
            ],
          );
        }

        final inv = filteredBills[idx - 1];
        final cancelled = BusinessData.isCancelled(inv);
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                cancelled ? Icons.block : Icons.receipt_long,
                color: cancelled ? Colors.redAccent : kSkyDark,
              ),
              title: Text(
                '${inv['billNo']} · ${inv['partyName']}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  decoration: cancelled ? TextDecoration.lineThrough : null,
                ),
              ),
              subtitle: Text(
                '${inv['date']} · ${fmtINR((inv['grandTotal'] as num?) ?? 0)}${cancelled ? ' · CANCELLED' : ''}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (cancelled)
                    IconButton(
                      tooltip: 'Permanently Delete Cancelled Bill',
                      icon: const Icon(Icons.delete_forever_rounded,
                          color: Colors.redAccent),
                      onPressed: () => widget.onDeleteCancelled(inv),
                    )
                  else
                    IconButton(
                      tooltip: 'Cancel Bill',
                      icon: const Icon(Icons.block, color: Colors.orange),
                      onPressed: () =>
                          widget.onCancelInvoice(inv, 'Cancelled from list'),
                    ),
                  IconButton(
                    icon: const Icon(Icons.picture_as_pdf, color: kSkyDark),
                    onPressed: () => openInvoicePreviewDialog(context, inv),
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

class StockTab extends StatefulWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  final void Function(String, BusinessData) onUndo;
  const StockTab(
      {super.key,
      required this.data,
      required this.onSave,
      required this.onUndo});
  @override
  State<StockTab> createState() => _StockTabState();
}

class _StockTabState extends State<StockTab> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final q = _search.trim().toLowerCase();
    final items = widget.data.stock
        .where((s) =>
            q.isEmpty || (s['name']?.toString().toLowerCase() ?? '').contains(q))
        .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                      labelText: 'Search Stock',
                      prefixIcon: Icon(Icons.search),
                      isDense: true),
                  onChanged: (v) => setState(() => _search = v),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                icon: const Icon(Icons.picture_as_pdf, color: kSkyDark),
                onPressed: () async {
                  final bytes = await buildStockPdfBytes(items, 'All');
                  await Printing.sharePdf(bytes: bytes, filename: 'stock.pdf');
                },
              ),
              IconButton.filledTonal(
                icon: const Icon(Icons.add, color: kSkyDark),
                onPressed: () => _addStockDialog(context),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final s = items[i];
              final qty = (s['qty'] as num?)?.toInt() ?? 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: GlassSurface(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${s['name']}'),
                    subtitle: Text(
                        '${s['category'] ?? 'Tools'} · Qty: $qty · Rate: ${fmtINR((s['rate'] as num?) ?? 0)}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.redAccent),
                      onPressed: () async {
                        final prev = widget.data;
                        final next = widget.data.stock
                            .where((e) => e['id'] != s['id'])
                            .toList();
                        await widget.onSave(widget.data.copyWith(stock: next));
                        widget.onUndo('${s['name']}', prev);
                      },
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

  Future<void> _addStockDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final rateCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add Stock Item'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Name')),
            TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Qty')),
            TextField(
                controller: rateCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Rate')),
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
    final next = [
      ...widget.data.stock,
      {
        'id': 'item_${DateTime.now().millisecondsSinceEpoch}',
        'name': nameCtrl.text.trim(),
        'category': 'Tools',
        'qty': int.tryParse(qtyCtrl.text.trim()) ?? 0,
        'rate': double.tryParse(rateCtrl.text.trim()) ?? 0,
      }
    ];
    await widget.onSave(widget.data.copyWith(stock: next));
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

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final parties = widget.data.parties
        .where((p) =>
            q.isEmpty || (p['name']?.toString().toLowerCase() ?? '').contains(q))
        .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                      labelText: 'Search Party',
                      prefixIcon: Icon(Icons.search),
                      isDense: true),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                icon: const Icon(Icons.person_add, color: kSkyDark),
                onPressed: () => _addPartyDialog(context),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
            itemCount: parties.length,
            itemBuilder: (_, i) {
              final p = parties[i];
              final id = p['id'].toString();
              final bal = widget.data.partyBalance(id);
              final bills = widget.data.invoices
                  .where((inv) => inv['partyId'] == id)
                  .toList();
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: GlassSurface(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.folder_rounded, color: kSkyPrimary),
                    title: Text('${p['name']}'),
                    subtitle: Text('Bal: ${fmtINR(bal)} · Bills: ${bills.length}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.picture_as_pdf, color: kSkyDark),
                      onPressed: () async {
                        final bytes = await buildPartyLedgerPdfBytes(
                            p, bills, const [], const [], bal);
                        await Printing.sharePdf(
                            bytes: bytes, filename: '${p['name']}_ledger.pdf');
                      },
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

  Future<void> _addPartyDialog(BuildContext context) async {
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
                decoration: const InputDecoration(labelText: 'Phone')),
            TextField(
                controller: openCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Opening Balance')),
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
    final next = [
      ...widget.data.parties,
      {
        'id': 'p_${DateTime.now().millisecondsSinceEpoch}',
        'name': nameCtrl.text.trim(),
        'phone': phoneCtrl.text.trim(),
        'openingBalance': double.tryParse(openCtrl.text.trim()) ?? 0,
      }
    ];
    await widget.onSave(widget.data.copyWith(parties: next));
  }
}

class PaymentsTab extends StatelessWidget {
  final BusinessData data;
  final Future<void> Function(BusinessData) onSave;
  const PaymentsTab({super.key, required this.data, required this.onSave});

  @override
  Widget build(BuildContext context) {
    final buckets = data.agingBuckets();
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
      children: [
        GlassSurface(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('0-21d: ${fmtINR(buckets['0-21'] ?? 0)}'),
              Text('22-45d: ${fmtINR(buckets['22-45'] ?? 0)}'),
              Text('45+d: ${fmtINR(buckets['45+'] ?? 0)}'),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ...data.parties.map((p) {
          final bal = data.partyBalance(p['id'].toString());
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: GlassSurface(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${p['name']}'),
                subtitle: Text('Pending: ${fmtINR(bal)}'),
                trailing: IconButton(
                  icon: const Icon(Icons.chat_rounded, color: Color(0xFF059669)),
                  onPressed: () => openWhatsAppDirect(
                    context: context,
                    phoneRaw: p['phone']?.toString() ?? '',
                    message:
                        'Dear ${p['name']}, pending balance at $kFirmName is ${fmtINR(bal)}.',
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
