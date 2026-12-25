import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show FontFeature, ImageFilter;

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

const Color kBgWhite = Color(0xFFF3F8FF);
const Color kSurfaceWhite = Color(0xFFFFFFFF);
const Color kSkyTint = Color(0xFFDCF2FF);
const Color kSkyLight = Color(0xFFEFF8FF);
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

class SessionState {
  static bool papaDirectSession = false;
}

class CounterFeedback {
  static bool soundEnabled = true;

  static Future<void> tapLight() async {
    await HapticFeedback.lightImpact();
  }

  static Future<void> warningMedium() async {
    await HapticFeedback.mediumImpact();
    if (soundEnabled) {
      await SystemSound.play(SystemSoundType.alert);
    }
  }

  static Future<void> itemAdded() async {
    await HapticFeedback.selectionClick();
    if (soundEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
  }

  static Future<void> billSaved() async {
    await HapticFeedback.lightImpact();
    if (soundEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
  }
}

// Soft ambient sky-blue + white radial depth canvas (static RepaintBoundary for 120 FPS)
class AmbientGlassBackground extends StatelessWidget {
  final Widget child;
  const AmbientGlassBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: RepaintBoundary(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFC7E9FF),
                    Color(0xFFE6F4FF),
                    kBgWhite,
                    Colors.white,
                  ],
                  stops: [0.0, 0.35, 0.72, 1.0],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: -70,
          right: -60,
          child: RepaintBoundary(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF38BDF8).withOpacity(0.28),
                    const Color(0xFF38BDF8).withOpacity(0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 40,
          left: -80,
          child: RepaintBoundary(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF7DD3FC).withOpacity(0.24),
                    const Color(0xFF7DD3FC).withOpacity(0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

// Live BackdropFilter glass (used ONLY for overlays, bars, login, splash, modals)
class GlassSurface extends StatelessWidget {
  final Widget child;
  final double radius;
  final double blur;
  final EdgeInsetsGeometry padding;
  final Color? tintColor;
  final Color? borderColor;

  const GlassSurface({
    super.key,
    required this.child,
    this.radius = 22,
    this.blur = 16,
    this.padding = const EdgeInsets.all(14),
    this.tintColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final c1 = (tintColor ?? Colors.white).withOpacity(0.86);
    final c2 = (tintColor ?? kSkyLight).withOpacity(0.76);
    final c3 = (tintColor ?? kSkyTint).withOpacity(0.66);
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
                colors: [c1, c2, c3],
              ),
              border: Border.all(
                color: borderColor ?? Colors.white.withOpacity(0.92),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: kSkyDark.withOpacity(0.08),
                  blurRadius: 20,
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

// High-FPS frosted glass card for scrollable lists (no per-card BackdropFilter GPU stall)
class GlassCard extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? tintColor;
  final Color? borderColor;

  const GlassCard({
    super.key,
    required this.child,
    this.radius = 20,
    this.padding = const EdgeInsets.all(14),
    this.tintColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final base = tintColor;
    final colors = base != null
        ? [
            base.withOpacity(0.92),
            base.withOpacity(0.84),
          ]
        : [
            Colors.white.withOpacity(0.90),
            kSkyLight.withOpacity(0.80),
            kSkyTint.withOpacity(0.55),
          ];
    return RepaintBoundary(
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          border: Border.all(
            color: borderColor ?? Colors.white.withOpacity(0.95),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: kSkyDark.withOpacity(0.06),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: Colors.white.withOpacity(0.65),
              blurRadius: 1,
              offset: const Offset(0, -1),
            ),
          ],
        ),
        child: child,
      ),
    );
  }
}

// Zero-conflict spring press bounce (uses Listener so scroll & InkWell stay silky)
class BouncyTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius borderRadius;

  const BouncyTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
  });

  @override
  State<BouncyTap> createState() => _BouncyTapState();
}

class _BouncyTapState extends State<BouncyTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return Listener(
      onPointerDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onPointerUp: enabled ? (_) => setState(() => _pressed = false) : null,
      onPointerCancel: enabled ? (_) => setState(() => _pressed = false) : null,
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 115),
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          borderRadius: widget.borderRadius,
          child: InkWell(
            borderRadius: widget.borderRadius,
            splashColor: kSkyPrimary.withOpacity(0.12),
            highlightColor: kSkyTint.withOpacity(0.16),
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

// Pill status badge for Cancelled / Estimate / Walk-in / Active
class StatusBadge extends StatelessWidget {
  final String label;
  final Color bgColor;
  final Color borderColor;
  final Color textColor;

  const StatusBadge({
    super.key,
    required this.label,
    required this.bgColor,
    required this.borderColor,
    required this.textColor,
  });

  factory StatusBadge.cancelled() => const StatusBadge(
        label: 'CANCELLED',
        bgColor: Color(0xFFFEF2F2),
        borderColor: Color(0xFFFECACA),
        textColor: Color(0xFFB91C1C),
      );

  factory StatusBadge.estimate() => const StatusBadge(
        label: 'ESTIMATE',
        bgColor: Color(0xFFFFFBEB),
        borderColor: Color(0xFFFDE68A),
        textColor: Color(0xFFB45309),
      );

  factory StatusBadge.walkIn() => const StatusBadge(
        label: 'WALK-IN',
        bgColor: Color(0xFFE0F2FE),
        borderColor: Color(0xFF7DD3FC),
        textColor: kSkyDark,
      );

  factory StatusBadge.settled() => const StatusBadge(
        label: 'SETTLED',
        bgColor: Color(0xFFECFDF5),
        borderColor: Color(0xFFA7F3D0),
        textColor: Color(0xFF047857),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor, width: 0.9),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
          color: textColor,
        ),
      ),
    );
  }
}

// Animated light-blue glass Shimmer loading placeholder
class GlassShimmerLoading extends StatefulWidget {
  const GlassShimmerLoading({super.key});

  @override
  State<GlassShimmerLoading> createState() => _GlassShimmerLoadingState();
}

class _GlassShimmerLoadingState extends State<GlassShimmerLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AmbientGlassBackground(
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (_, __) {
              final alpha = 0.45 + (_ctrl.value * 0.4);
              Widget bar(double h, {double? w}) => Container(
                    height: h,
                    width: w,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(alpha),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withOpacity(0.85)),
                    ),
                  );
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    bar(54),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(child: bar(96)),
                        const SizedBox(width: 10),
                        Expanded(child: bar(96)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: bar(96)),
                        const SizedBox(width: 10),
                        Expanded(child: bar(96)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    bar(66),
                    const SizedBox(height: 10),
                    bar(66),
                    const SizedBox(height: 10),
                    bar(66),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// Clean illustrated empty state card
class GlassEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const GlassEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: kSkyTint,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(icon, size: 28, color: kSkyDark),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: kInkDark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, color: kInkMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Frosted glass "Bill Saved!" checkmark pop before PDF preview
Future<void> showBillSavedPop(BuildContext context, String billNo) async {
  if (!context.mounted) return;
  showGeneralDialog(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0x300369A1),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, __) {
      Future.delayed(const Duration(milliseconds: 620), () {
        if (ctx.mounted && Navigator.of(ctx).canPop()) {
          Navigator.of(ctx).pop();
        }
      });
      return Center(
        child: Material(
          color: Colors.transparent,
          child: GlassSurface(
            radius: 28,
            blur: 18,
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFF34D399), Color(0xFF059669)],
                    ),
                  ),
                  child: const Icon(Icons.check_rounded,
                      size: 38, color: Colors.white),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Bill Saved!',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: kInkDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  billNo,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: kSkyDark,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
    transitionBuilder: (_, anim, __, child) => FadeTransition(
      opacity: anim,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.84, end: 1.0).animate(
          CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
        ),
        child: child,
      ),
    ),
  );
  await Future.delayed(const Duration(milliseconds: 680));
}

// Floating Glass Pill Bottom Navigation Bar (iOS style)
class FloatingGlassNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const FloatingGlassNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const _items = [
    (icon: Icons.dashboard_rounded, label: 'Dashboard'),
    (icon: Icons.inventory_2_rounded, label: 'Stock'),
    (icon: Icons.folder_shared_rounded, label: 'Folders'),
    (icon: Icons.payments_rounded, label: 'Payments'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: GlassSurface(
          radius: 30,
          blur: 18,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            children: List.generate(_items.length, (i) {
              final item = _items[i];
              final selected = i == currentIndex;
              return Expanded(
                child: BouncyTap(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => onTap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: selected
                          ? const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF38BDF8), kSkyPrimary],
                            )
                          : null,
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: kSkyPrimary.withOpacity(0.28),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.icon,
                          size: 21,
                          color: selected ? Colors.white : kInkMuted,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w600,
                            color: selected ? Colors.white : kInkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// Blurs everything behind any opened dialog
Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: const Color(0x380369A1),
    builder: (ctx) => BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: builder(ctx),
    ),
  );
}

// Blurs everything behind any opened bottom sheet
Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool enableDrag = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    enableDrag: enableDrag,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x380369A1),
    builder: (ctx) => BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withOpacity(0.93),
                kSkyLight.withOpacity(0.90),
                kSkyTint.withOpacity(0.86),
              ],
            ),
            border: Border(
              top: BorderSide(color: Colors.white.withOpacity(0.95), width: 1.4),
            ),
          ),
          child: builder(ctx),
        ),
      ),
    ),
  );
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
    final launched = await launchUrl(
      waUri,
      mode: LaunchMode.externalApplication,
    );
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
        dialogTheme: DialogTheme(
          backgroundColor: Colors.white.withOpacity(0.94),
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
          color: kSurfaceWhite.withOpacity(0.86),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: Colors.white.withOpacity(0.92), width: 1.1),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white.withOpacity(0.88),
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
      duration: const Duration(milliseconds: 520),
    );
    _fade = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutBack),
    );
    _animCtrl.forward();
    Future.delayed(const Duration(milliseconds: 680), () {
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
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF38BDF8), kSkyDark],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: kSkyPrimary.withOpacity(0.32),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.handyman_rounded,
                          size: 46, color: Colors.white),
                    ),
                    const SizedBox(height: 16),
                    const Text(kFirmName,
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: kInkDark)),
                    const SizedBox(height: 2),
                    const Text('Glass Billing Suite',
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
                              color: kInkDark),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Installed: v$kAppVersionCode · Required: v$minVer',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: kSkyDark, fontWeight: FontWeight.w600),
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
                            Text(kFirmName,
                                style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: kInkDark)),
                            Text('Secure Vault Sign-In',
                                style: TextStyle(
                                    color: kSkyDark,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600)),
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
                          borderRadius: BorderRadius.circular(16)),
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

// Smooth INR counter with Tabular Figures (digits stay rock-steady while animating)
class SmoothInrText extends StatelessWidget {
  final double value;
  final TextStyle? style;
  const SmoothInrText({super.key, required this.value, this.style});

  @override
  Widget build(BuildContext context) {
    final mergedStyle = (style ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text(fmtINR(v), style: mergedStyle),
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
    if (partyId.isEmpty || partyId == 'walk_in') return 0;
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
      final days = now.difference(d).inDays;
      final bal = partyBalance(inv['partyId']?.toString() ?? '');
      return days >= 21 && bal > 0;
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
    final noteStr = '${widget.item['note'] ?? ''}';
    if (_noteCtrl.text != noteStr && !FocusScope.of(context).hasFocus) {
      _noteCtrl.text = noteStr;
    }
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
      margin: const EdgeInsets.symmetric(vertical: 2.5),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: widget.flash
            ? const Color(0xFFBAE6FD)
            : (overStock
                ? const Color(0xFFFEF2F2)
                : (zeroRate
                    ? const Color(0xFFFFFBEB)
                    : Colors.white.withOpacity(0.88))),
        borderRadius: BorderRadius.circular(14),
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
              Text(
                fmtINR(qty * rate),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 11.5,
                  color: kSkyDark,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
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
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _noteCtrl,
                  style: const TextStyle(fontSize: 11),
                  decoration: const InputDecoration(
                    hintText: 'Item note (e.g. Warranty 6M, Open Box)',
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  ),
                  onChanged: (_) => _recalc(),
                ),
              ),
              if (overStock)
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Text('Over Stock!',
                      style: TextStyle(
                          color: Colors.redAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.bold)),
                ),
              if (zeroRate && !overStock)
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Text('₹0 Rate!',
                      style: TextStyle(
                          color: Color(0xFFB45309),
                          fontSize: 10,
                          fontWeight: FontWeight.bold)),
                ),
            ],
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

  final rawDate = inv['date']?.toString() ?? '';
  final parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
  final dueDate = parsedDate.add(const Duration(days: 21));
  final displayDate = DateFormat('dd-MM-yyyy').format(parsedDate);
  final displayDueDate = DateFormat('dd-MM-yyyy').format(dueDate);
  final topDate = DateFormat('dd MMM yyyy').format(parsedDate);
  final billNo = inv['billNo']?.toString() ?? 'SPT-0001';
  final cancelled = BusinessData.isCancelled(inv);
  final isEstimate =
      inv['docType'] == 'estimate' || inv['status'] == 'quotation';

  final double titleSize = compact ? 14 : 24;
  final double pad = compact ? 6 : 14;
  final double cellPad = compact ? 1.6 : 4.5;

  return pw.Container(
    padding: pw.EdgeInsets.all(pad),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: PdfColors.grey500, width: 0.7),
    ),
    child: pw.Stack(
      children: [
        if (isEstimate)
          pw.Positioned.fill(
            child: pw.Center(
              child: pw.Transform.rotate(
                angle: -0.35,
                child: pw.Text(
                  'ESTIMATE / ROUGH BILL',
                  style: pw.TextStyle(
                    fontSize: compact ? 22 : 42,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey200,
                  ),
                ),
              ),
            ),
          ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      cancelled
                          ? 'INVOICE (CANCELLED)'
                          : (isEstimate
                              ? 'ESTIMATE / QUOTATION'
                              : 'TAX-FREE INVOICE'),
                      style: pw.TextStyle(
                          fontSize: titleSize, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Text(
                      pageNo > 1
                          ? '$copyTag  |  Continued Page $pageNo/$totalPages'
                          : '$copyTag  |  Page $pageNo/$totalPages',
                      style: pw.TextStyle(
                          fontSize: compact ? 7.0 : 9,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey700),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(topDate,
                        style: pw.TextStyle(fontSize: compact ? 7.6 : 10)),
                    pw.Text('Invoice No. $billNo',
                        style: pw.TextStyle(
                            fontSize: compact ? 7.6 : 10,
                            fontStyle: pw.FontStyle.italic)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: compact ? 3 : 8),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(kFirmName,
                          style: pw.TextStyle(
                              fontSize: compact ? 7.8 : 10.5,
                              fontWeight: pw.FontWeight.bold)),
                      pw.Text('$kFirmAddress | $kFirmPhones',
                          style: pw.TextStyle(fontSize: compact ? 6.8 : 8.8)),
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
                              fontSize: compact ? 7.8 : 10,
                              fontWeight: pw.FontWeight.bold)),
                      pw.Text(
                          'Date: $displayDate | Due: $displayDueDate${(inv['biltyNo']?.toString() ?? '').isNotEmpty ? ' | LR: ${inv['biltyNo']}' : ''}',
                          style: pw.TextStyle(fontSize: compact ? 6.8 : 8.8)),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: compact ? 3 : 5),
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
                              fontSize: compact ? 7.0 : 9,
                              fontWeight: pw.FontWeight.bold))),
                  pw.Expanded(
                      flex: 2,
                      child: pw.Text('QTY',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                              fontSize: compact ? 7.0 : 9,
                              fontWeight: pw.FontWeight.bold))),
                  pw.Expanded(
                      flex: 2,
                      child: pw.Text('RATE',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                              fontSize: compact ? 7.0 : 9,
                              fontWeight: pw.FontWeight.bold))),
                  pw.Expanded(
                      flex: 2,
                      child: pw.Text('AMOUNT',
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(
                              fontSize: compact ? 7.0 : 9,
                              fontWeight: pw.FontWeight.bold))),
                ],
              ),
            ),
            ...slipItems.asMap().entries.map((entry) {
              final idx = startIndex + entry.key + 1;
              final e = entry.value;
              final hsn =
                  (e['hsn']?.toString() ?? '').isEmpty ? '' : ' [${e['hsn']}]';
              final note = (e['note']?.toString() ?? '').isEmpty
                  ? ''
                  : ' (${e['note']})';
              return pw.Padding(
                padding: pw.EdgeInsets.symmetric(vertical: cellPad),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                        flex: 5,
                        child: pw.Text('$idx. ${e['name'] ?? ''}$hsn$note',
                            maxLines: 1,
                            style:
                                pw.TextStyle(fontSize: compact ? 7.0 : 9.0))),
                    pw.Expanded(
                        flex: 2,
                        child: pw.Text('${e['qty']}',
                            textAlign: pw.TextAlign.center,
                            style:
                                pw.TextStyle(fontSize: compact ? 7.0 : 9.0))),
                    pw.Expanded(
                        flex: 2,
                        child: pw.Text(fmtPdfRs((e['rate'] as num?) ?? 0),
                            textAlign: pw.TextAlign.center,
                            style:
                                pw.TextStyle(fontSize: compact ? 7.0 : 9.0))),
                    pw.Expanded(
                        flex: 2,
                        child: pw.Text(fmtPdfRs((e['amount'] as num?) ?? 0),
                            textAlign: pw.TextAlign.right,
                            style:
                                pw.TextStyle(fontSize: compact ? 7.0 : 9.0))),
                  ],
                ),
              );
            }),
            if (showTotals) ...[
              pw.Divider(color: PdfColors.black, thickness: 0.8),
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Container(
                    width: compact ? 130 : 170,
                    padding: const pw.EdgeInsets.all(4),
                    decoration: pw.BoxDecoration(
                      border:
                          pw.Border.all(color: PdfColors.grey400, width: 0.5),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('For $kFirmName',
                            style: pw.TextStyle(
                                fontSize: compact ? 6.5 : 8,
                                fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: compact ? 14 : 24),
                        pw.Text('Authorised Sign & Stamp',
                            style: pw.TextStyle(
                                fontSize: compact ? 6.0 : 7.5,
                                color: PdfColors.grey700)),
                      ],
                    ),
                  ),
                  pw.SizedBox(
                    width: compact ? 175 : 225,
                    child: pw.Column(
                      children: [
                        if (discount > 0)
                          pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('DISCOUNT',
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                              pw.Text('-${fmtPdfRs(discount)}',
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                            ],
                          ),
                        if (transport > 0)
                          pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('TRANSPORT',
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                              pw.Text(fmtPdfRs(transport),
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                            ],
                          ),
                        if (roundOff != 0)
                          pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('ROUND OFF',
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                              pw.Text(fmtPdfRs(roundOff),
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                            ],
                          ),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text('BILL TOTAL',
                                style: pw.TextStyle(
                                    fontSize: compact ? 7.6 : 10,
                                    fontWeight: pw.FontWeight.bold)),
                            pw.Text(fmtPdfRs(billTotal),
                                style: pw.TextStyle(
                                    fontSize: compact ? 7.6 : 10,
                                    fontWeight: pw.FontWeight.bold)),
                          ],
                        ),
                        if (prevDue > 0) ...[
                          pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('PREVIOUS DUE',
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                              pw.Text(fmtPdfRs(prevDue),
                                  style: pw.TextStyle(
                                      fontSize: compact ? 7.0 : 9)),
                            ],
                          ),
                          pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('NET PAYABLE',
                                  style: pw.TextStyle(
                                      fontSize: compact ? 8.0 : 10.5,
                                      fontWeight: pw.FontWeight.bold)),
                              pw.Text(fmtPdfRs(netPayable),
                                  style: pw.TextStyle(
                                      fontSize: compact ? 8.0 : 10.5,
                                      fontWeight: pw.FontWeight.bold)),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ] else
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text('Continued on next page...',
                    style: pw.TextStyle(
                        fontSize: compact ? 7.0 : 8.5,
                        fontStyle: pw.FontStyle.italic,
                        color: PdfColors.grey700)),
              ),
          ],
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
    final chunks = _chunkItemsSmart(allItems, 16);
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
    final baseSize = format == PrintFormat.thermal80
        ? 22
        : (format == PrintFormat.a5 ? 20 : 32);
    final chunks = _chunkItemsSmart(allItems, baseSize);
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
  await showGlassSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => StatefulBuilder(
      builder: (ctx, setLocal) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.88,
        child: Column(
          children: [
            Padding(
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
                      CounterFeedback.tapLight();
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
              style:
                  pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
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
              style:
                  pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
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
  bool _saving = false;
  bool _pinUnlocked = false;
  String? _lastNotifiedDay;
  final String _deviceId =
      'dev_${DateTime.now().millisecondsSinceEpoch % 100000}';
  final _docRef = FirebaseFirestore.instance.doc(kDocPath);

  BusinessData _withLog(BusinessData d, String action) {
    final nowIso = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
    final nextLogs = [
      {'time': nowIso, 'action': action, 'by': widget.roleLabel},
      ...d.activityLogs.take(49),
    ];
    return d.copyWith(activityLogs: nextLogs);
  }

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
            content:
                Text('Saved offline. Will sync automatically when online.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _verifyPinIfSet(BuildContext context, BusinessData d) async {
    if (d.appPin.isEmpty) return true;
    final ctrl = TextEditingController();
    final ok = await showGlassDialog<bool>(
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wrong PIN!')),
      );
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
        final cur = (map[id]!['qty'] as num?)?.toInt() ?? 0;
        map[id]!['qty'] = cur + qty;
      }
    }
    return map.values.toList();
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
      builder: (_) => AlertDialog(
        title: const Text('Permanently Delete Bill?'),
        content: Text(
          'Are you sure you want to permanently delete cancelled bill ${inv['billNo']} (${inv['partyName']})?\n\nThis action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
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
    CounterFeedback.billSaved();
  }

  Future<void> _resetEntireAppDialog(
    BuildContext context,
    BusinessData d,
  ) async {
    final passCtrl = TextEditingController();
    final step1 = await showGlassDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Reset Entire App'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Warning: This will permanently wipe all bills, stock, parties, payments, credit notes, drafts, and history.\n\nEnter your account password to continue:',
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
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Verify Password'),
          ),
        ],
      ),
    );
    if (step1 != true || !context.mounted) return;

    final user = FirebaseAuth.instance.currentUser;
    bool verified = false;
    if (!SessionState.papaDirectSession && user != null && user.email != null) {
      try {
        final cred = EmailAuthProvider.credential(
          email: user.email!,
          password: passCtrl.text,
        );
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
          const SnackBar(content: Text('Incorrect password. Reset cancelled.')),
        );
      }
      return;
    }

    CounterFeedback.warningMedium();
    final step2 = await showGlassDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Final Confirmation'),
        content: const Text(
          'All data will be permanently deleted and invoice numbering will reset to SPT-0001. Proceed?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(context, true),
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
      ownerUid: d.ownerUid,
      activeDeviceId: _deviceId,
      muteSound: d.muteSound,
      appPin: d.appPin,
      lastBackupDate: '',
    );
    await _save(wiped);
    CounterFeedback.billSaved();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('App has been completely reset.')),
      );
    }
  }

  Future<void> _pushUpdateDialog(BuildContext context) async {
    final snap = await FirebaseFirestore.instance.doc(kMetaDocPath).get();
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

    if (!context.mounted) return;
    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Push Mandatory Update'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Current App Version: v$kAppVersionCode',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, color: kSkyDark)),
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
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Publish Update'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final nextVer =
        (int.tryParse(verCtrl.text.trim()) ?? kAppVersionCode).clamp(1, 9999);
    await FirebaseFirestore.instance.doc(kMetaDocPath).set({
      'minVersionCode': nextVer,
      'apkUrl': urlCtrl.text.trim(),
      'releaseNotes': notesCtrl.text.trim(),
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
    showGlassSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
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
                  await _save(data.copyWith(muteSound: val));
                  if (context.mounted) Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline_rounded, color: kSkyDark),
                title: Text(
                  data.appPin.isEmpty
                      ? 'Set App Lock PIN'
                      : 'Change / Remove PIN',
                ),
                onTap: () {
                  Navigator.pop(context);
                  _setPinDialog(context, data);
                },
              ),
              ListTile(
                leading: const Icon(Icons.history_rounded, color: kSkyDark),
                title: const Text('Activity Log (Audit History)'),
                onTap: () {
                  Navigator.pop(context);
                  _showActivityLogSheet(context, data);
                },
              ),
              ListTile(
                leading:
                    const Icon(Icons.request_quote_outlined, color: kSkyDark),
                title: const Text('Quotations / Drafts'),
                onTap: () {
                  Navigator.pop(context);
                  _showQuotationsSheet(context, data);
                },
              ),
              ListTile(
                leading: const Icon(Icons.nights_stay_rounded, color: kSkyDark),
                title: const Text('Daily Closing & Overdue WhatsApp'),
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
                leading:
                    const Icon(Icons.system_update_rounded, color: kSkyDark),
                title: const Text('Push Mandatory Update (Admin)'),
                onTap: () {
                  Navigator.pop(context);
                  _pushUpdateDialog(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_sweep_rounded,
                    color: Colors.redAccent),
                title: const Text('Reset Entire App (Password Required)',
                    style: TextStyle(color: Colors.redAccent)),
                onTap: () {
                  Navigator.pop(context);
                  _resetEntireAppDialog(context, data);
                },
              ),
              ListTile(
                leading:
                    const Icon(Icons.logout_rounded, color: Colors.redAccent),
                title: const Text('Sign Out'),
                onTap: () {
                  Navigator.pop(context);
                  widget.onSignOut();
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
      builder: (_) => AlertDialog(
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
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save PIN')),
        ],
      ),
    );
    if (ok != true) return;
    await _save(_withLog(
      d.copyWith(appPin: ctrl.text.trim()),
      ctrl.text.trim().isEmpty ? 'App PIN disabled' : 'App PIN updated',
    ));
  }

  void _showActivityLogSheet(BuildContext context, BusinessData d) {
    showGlassSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Activity Log',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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
                  physics: const BouncingScrollPhysics(),
                  itemCount: d.activityLogs.length,
                  itemBuilder: (_, i) {
                    final log = d.activityLogs[i];
                    return ListTile(
                      dense: true,
                      leading: const Icon(Icons.bolt_rounded, color: kSkyDark),
                      title: Text('${log['action']}'),
                      subtitle: Text(
                          '${log['time']}${(log['by'] ?? '').toString().isNotEmpty ? ' · ${log['by']}' : ''}'),
                    );
                  },
                ),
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
          return const GlassShimmerLoading();
        }
        final fromCache = snap.data?.metadata.isFromCache ?? false;
        final data = BusinessData.fromMap(snap.data?.data());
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
                        const Text('Enter App PIN',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 12),
                        TextField(
                          controller: pinCtrl,
                          obscureText: true,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'PIN'),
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
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Wrong PIN!')),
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
            onEditInvoice: (oldInv) async {
              final okPin = await _verifyPinIfSet(context, data);
              if (okPin && context.mounted) {
                await _editInvoiceMultiDialog(context, data, oldInv);
              }
            },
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
            onDeleteCancelled: (inv) =>
                _permanentDeleteCancelled(context, data, inv),
            onUndo: (label, prev) => _toastUndo(label, prev),
          ),
          PaymentsTab(data: data, onSave: _save),
        ];

        return Scaffold(
          extendBodyBehindAppBar: true,
          extendBody: true,
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(62),
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Colors.white.withOpacity(0.84),
                        kSkyLight.withOpacity(0.78),
                        kSkyTint.withOpacity(0.70),
                      ],
                    ),
                    border: Border(
                      bottom: BorderSide(color: Colors.white.withOpacity(0.92)),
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
                              boxShadow: [
                                BoxShadow(
                                  color: kSkyPrimary.withOpacity(0.25),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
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
                                      ? '$kFirmName (Saving...)'
                                      : kFirmName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15.5,
                                      color: kInkDark),
                                ),
                                Text(
                                  '${widget.roleLabel} · ${_saving ? 'Syncing...' : (fromCache ? 'Offline Cache' : 'Cloud Synced')}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: _saving
                                        ? kSkyDark
                                        : (fromCache
                                            ? const Color(0xFFB45309)
                                            : const Color(0xFF0F766E)),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              data.muteSound
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              size: 20,
                              color: data.muteSound ? kInkMuted : kSkyDark,
                            ),
                            tooltip:
                                data.muteSound ? 'Unmute Sound' : 'Mute Sound',
                            onPressed: () {
                              final next = !data.muteSound;
                              CounterFeedback.soundEnabled = !next;
                              _save(data.copyWith(muteSound: next));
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
            ),
          ),
          body: AmbientGlassBackground(
            child: Padding(
              padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 62),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 190),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.985, end: 1.0).animate(anim),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(key: ValueKey(_tab), child: pages[_tab]),
              ),
            ),
          ),
          floatingActionButton: BouncyTap(
            borderRadius: BorderRadius.circular(18),
            onTap: _saving
                ? null
                : () {
                    CounterFeedback.tapLight();
                    _openCreateInvoiceSheet(context, data);
                  },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF38BDF8), kSkyPrimary, kSkyDark],
                ),
                boxShadow: [
                  BoxShadow(
                    color: kSkyPrimary.withOpacity(0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.receipt_long_rounded,
                      color: Colors.white, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'New Bill',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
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
  }

  void _showQuotationsSheet(BuildContext context, BusinessData d) {
    showGlassSheet(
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
    final ok = await showGlassDialog<bool>(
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
      await _save(_withLog(
        restored.copyWith(ownerUid: d.ownerUid, activeDeviceId: _deviceId),
        'Restored JSON backup',
      ));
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
    await _save(_withLog(
      d.copyWith(lastBackupDate: today),
      'Exported JSON backup',
    ));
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

    final ok = await showGlassDialog<bool>(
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
                  decoration:
                      const InputDecoration(labelText: 'Bilty / LR No.'),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: discCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Discount'),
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

    await _save(_withLog(
      d.copyWith(stock: nextStock, invoices: nextInvoices),
      'Edited ${oldInv['billNo']}',
    ));
    CounterFeedback.billSaved();
  }

  Future<void> _resetInvoiceSeqDialog(
      BuildContext context, BusinessData d) async {
    final ctrl = TextEditingController(text: d.nextInvoiceSeq.toString());
    final ok = await showGlassDialog<bool>(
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
    await _save(_withLog(
      d.copyWith(nextInvoiceSeq: nextSeq),
      'Reset invoice sequence to $nextSeq',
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

    final ok = await showGlassDialog<bool>(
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
                  hintText: 'e.g. Warranty 6M, Exchange',
                ),
              ),
            ],
          ),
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
    final rate =
        (double.tryParse(rateCtrl.text.trim()) ?? 0).clamp(0.0, 99999999.0);
    if (name.isEmpty) return;

    CounterFeedback.itemAdded();
    onAddManual({
      'itemId': 'manual_${DateTime.now().microsecondsSinceEpoch}',
      'manual': true,
      'name': name,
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
        d.parties.isNotEmpty ? d.parties.first['id'].toString() : null;
    bool walkInMode = d.parties.isEmpty;
    String docType = 'tax_free';
    final dateCtrl = TextEditingController(
        text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
    final partySearchCtrl = TextEditingController();
    final biltyCtrl = TextEditingController();
    final discCtrl = TextEditingController(text: '0');
    final transCtrl = TextEditingController(text: '0');
    final searchCtrl = TextEditingController();
    final draftItems = <JsonMap>[];
    bool showPicker = true;
    String? flashItemId;

    double rateForPartyItem(String? pId, JsonMap stockItem) {
      if (pId == null || pId.isEmpty) {
        return (stockItem['rate'] as num?)?.toDouble() ?? 0;
      }
      final itemId = stockItem['id'].toString();
      final saved =
          (d.partyLastRates['${pId}_$itemId']?['rate'] as num?)?.toDouble();
      return saved ?? ((stockItem['rate'] as num?)?.toDouble() ?? 0);
    }

    void triggerFlash(void Function(void Function()) setLocal, String id) {
      setLocal(() => flashItemId = id);
      Future.delayed(const Duration(milliseconds: 280), () {
        if (context.mounted) setLocal(() => flashItemId = null);
      });
    }

    void addDraft(
      void Function(void Function()) setLocal,
      JsonMap stockItem,
    ) {
      final itemId = stockItem['id'].toString();
      final rate = rateForPartyItem(walkInMode ? null : partyId, stockItem);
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
          'name': stockItem['name'].toString(),
          'hsn': stockItem['hsn']?.toString() ?? '',
          'note': '',
          'category': stockItem['category']?.toString() ?? 'Tools',
          'qty': 1,
          'rate': rate,
          'amount': rate,
        });
      }
      triggerFlash(setLocal, itemId);
    }

    await showGlassSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final pq = partySearchCtrl.text.trim();
          final pqLow = pq.toLowerCase();
          final partyMatches = pqLow.isEmpty
              ? d.parties
              : d.parties
                  .where((p) => (p['name']?.toString().toLowerCase() ?? '')
                      .contains(pqLow))
                  .toList();

          final isUnlistedTyped = pq.isNotEmpty && partyMatches.isEmpty;
          final effectiveWalkIn =
              walkInMode || isUnlistedTyped || partyId == null;

          final partyObj = !effectiveWalkIn
              ? d.parties.firstWhere(
                  (e) => e['id'].toString() == partyId,
                  orElse: () => const {'name': 'Cash Customer', 'phone': ''},
                )
              : {
                  'name': pq.isNotEmpty ? pq : 'Cash Customer',
                  'phone': '',
                  'creditLimit': 0,
                };

          final q = searchCtrl.text.trim().toLowerCase();
          final matches = q.isEmpty
              ? d.stock
              : d.stock
                  .where((s) =>
                      (s['name']?.toString().toLowerCase() ?? '').contains(q))
                  .toList();

          final creditLimit =
              (partyObj['creditLimit'] as num?)?.toDouble() ?? 0;
          final prevBalance = effectiveWalkIn
              ? 0.0
              : d.partyBalance(partyId ?? '').clamp(0.0, double.infinity);
          final rawSum = draftItems.fold<double>(
              0, (s, e) => s + ((e['amount'] as num?)?.toDouble() ?? 0));
          final discount = double.tryParse(discCtrl.text.trim()) ?? 0;
          final transport = double.tryParse(transCtrl.text.trim()) ?? 0;
          final beforeRound =
              (rawSum - discount + transport).clamp(0.0, double.infinity);
          final billTotal = beforeRound.roundToDouble();
          final roundOff = billTotal - beforeRound;
          final netPayable = billTotal + prevBalance;
          final overCreditLimit = creditLimit > 0 && netPayable > creditLimit;

          final billDate = dateCtrl.text.trim().isEmpty
              ? DateFormat('yyyy-MM-dd').format(DateTime.now())
              : dateCtrl.text.trim();
          final hasDuplicateBill = !effectiveWalkIn &&
              d.invoices.any((inv) =>
                  !BusinessData.isCancelled(inv) &&
                  inv['partyId'] == partyId &&
                  inv['date'] == billDate &&
                  (((inv['grandTotal'] as num?)?.toDouble() ?? 0) - billTotal)
                          .abs() <
                      1);

          final lastPartyBill = effectiveWalkIn
              ? const <String, dynamic>{}
              : d.invoices.firstWhere(
                  (inv) =>
                      !BusinessData.isCancelled(inv) &&
                      inv['partyId'] == partyId,
                  orElse: () => const {},
                );

          JsonMap buildDraftInvoice() => {
                'billNo':
                    'SPT-${d.nextInvoiceSeq.toString().padLeft(4, '0')}',
                'docType': docType,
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

          return PopScope(
            canPop: draftItems.isEmpty,
            onPopInvokedWithResult: (didPop, _) async {
              if (didPop || draftItems.isEmpty) return;
              final action = await showGlassDialog<String>(
                context: ctx,
                builder: (_) => AlertDialog(
                  title: const Text('Unsaved Bill'),
                  content: Text(
                    'Your bill has ${draftItems.length} item(s). What would you like to do?',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, 'stay'),
                      child: const Text('Stay'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, 'discard'),
                      child: const Text('Discard',
                          style: TextStyle(color: Colors.redAccent)),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, 'draft'),
                      child: const Text('Save Draft'),
                    ),
                  ],
                ),
              );
              if (action == 'discard' && ctx.mounted) {
                Navigator.pop(ctx);
              } else if (action == 'draft') {
                final quote = {
                  ...buildDraftInvoice(),
                  'id': 'q_${DateTime.now().millisecondsSinceEpoch}',
                  'status': 'quotation',
                };
                await _save(d.copyWith(quotations: [quote, ...d.quotations]));
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.92,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                    14, 12, 14, MediaQuery.of(ctx).viewInsets.bottom + 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    GlassCard(
                      radius: 16,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                              'Bill #SPT-${d.nextInvoiceSeq} · ${draftItems.length}',
                              style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: kInkDark)),
                          Row(
                            children: [
                              TextButton.icon(
                                onPressed: () => _openManualItemDialog(
                                  ctx,
                                  (item) {
                                    setLocal(() => draftItems.add(item));
                                    triggerFlash(
                                      setLocal,
                                      item['itemId'].toString(),
                                    );
                                  },
                                ),
                                icon: const Icon(Icons.edit_note_rounded,
                                    size: 17, color: kSkyDark),
                                label: const Text('Manual',
                                    style: TextStyle(
                                        color: kSkyDark, fontSize: 12)),
                              ),
                              TextButton.icon(
                                onPressed: () =>
                                    setLocal(() => showPicker = !showPicker),
                                icon: Icon(
                                    showPicker
                                        ? Icons.keyboard_arrow_up
                                        : Icons.add_circle_outline,
                                    size: 17,
                                    color: kSkyDark),
                                label: Text(showPicker ? 'Hide' : 'Stock',
                                    style: const TextStyle(
                                        color: kSkyDark, fontSize: 12)),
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
                    const SizedBox(height: 6),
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
                            value: 'tax_free', label: Text('Tax-Free Bill')),
                        ButtonSegment(
                            value: 'estimate', label: Text('Estimate / Rough')),
                      ],
                    ),
                    if (hasDuplicateBill)
                      Container(
                        padding: const EdgeInsets.all(6),
                        margin: const EdgeInsets.only(top: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Warning: Similar bill already exists for this party today.',
                          style: TextStyle(
                              color: Color(0xFF92400E), fontSize: 11.5),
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
                              color: Color(0xFF991B1B), fontSize: 11.5),
                        ),
                      ),
                    const SizedBox(height: 6),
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
                              hintText: 'Search saved or type new cash name',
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
                    Row(
                      children: [
                        FilterChip(
                          visualDensity: VisualDensity.compact,
                          selectedColor: kSkyTint,
                          checkmarkColor: kSkyDark,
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
                        if (lastPartyBill.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          Expanded(
                            child: TextButton.icon(
                              onPressed: () {
                                final prevItems =
                                    ((lastPartyBill['items'] as List?) ??
                                            const [])
                                        .map((e) => JsonMap.from(e as Map))
                                        .toList();
                                CounterFeedback.itemAdded();
                                setLocal(() {
                                  for (final it in prevItems) {
                                    final exists = draftItems.any(
                                        (x) => x['itemId'] == it['itemId']);
                                    if (!exists) draftItems.add(it);
                                  }
                                });
                              },
                              icon: const Icon(Icons.replay_rounded,
                                  size: 15, color: kSkyDark),
                              label: Text(
                                'Quick-Fill (${lastPartyBill['billNo']})',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 11.5, color: kSkyDark),
                              ),
                            ),
                          ),
                        ],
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
                    if (showPicker) ...[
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
                          physics: const BouncingScrollPhysics(),
                          itemCount: matches.length,
                          itemBuilder: (_, i) {
                            final s = matches[i];
                            final lastR = rateForPartyItem(
                                effectiveWalkIn ? null : partyId, s);
                            final hist = effectiveWalkIn
                                ? const <JsonMap>[]
                                : d.rateHistoryForPartyItem(
                                    partyId ?? '', s['id'].toString());
                            return ListTile(
                              dense: true,
                              visualDensity: VisualDensity.compact,
                              title: Text('${s['name']}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis),
                              subtitle: Text(
                                  'Stk:${s['qty']} · ${fmtINR(lastR)}',
                                  style: const TextStyle(fontSize: 11)),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (!effectiveWalkIn)
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.history,
                                          size: 17, color: kSkyDark),
                                      onPressed: () => showGlassDialog(
                                        context: ctx,
                                        builder: (_) => AlertDialog(
                                          title: Text(
                                              'Rate History: ${s['name']}'),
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
                              onTap: () => addDraft(setLocal, s),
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
                                'Select a Stock item above or tap the "Manual" button.',
                                style: TextStyle(color: kInkMuted),
                                textAlign: TextAlign.center,
                              ),
                            )
                          : ListView.builder(
                              physics: const BouncingScrollPhysics(),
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
                                  key: ValueKey(
                                      'draft_${it['itemId']}_${partyId ?? 'walkin'}'),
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
                    GlassCard(
                      radius: 16,
                      padding: const EdgeInsets.all(10),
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
                              Text(
                                'Bill: ${fmtINR(billTotal)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              Text(
                                'Net Payable: ${fmtINR(netPayable)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: kSkyDark,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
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
                                          await _save(_withLog(
                                            d.copyWith(quotations: [
                                              quote,
                                              ...d.quotations
                                            ]),
                                            'Saved Draft for ${partyObj['name']}',
                                          ));
                                          CounterFeedback.billSaved();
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
                                                  ((it['qty'] as num?)
                                                          ?.toInt() ??
                                                      0) >
                                                  0)
                                              .toList();
                                          if (cleanItems.isEmpty) {
                                            CounterFeedback.warningMedium();
                                            ScaffoldMessenger.of(ctx)
                                                .showSnackBar(
                                              const SnackBar(
                                                  content: Text(
                                                      'Enter qty > 0 for at least one item.')),
                                            );
                                            return;
                                          }

                                          if (effectiveWalkIn) {
                                            final walkInName = pq.isNotEmpty
                                                ? pq
                                                : 'Cash Customer';
                                            CounterFeedback.warningMedium();
                                            final proceedWalkIn =
                                                await showGlassDialog<bool>(
                                              context: ctx,
                                              builder: (_) => AlertDialog(
                                                title: const Text(
                                                    'Party Not in List'),
                                                content: Text(
                                                  'This party ("$walkInName") is not in your saved party list. Do you want to create a bill under this name?',
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            ctx, false),
                                                    child: const Text('Cancel'),
                                                  ),
                                                  FilledButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            ctx, true),
                                                    child: const Text(
                                                        'Create Bill'),
                                                  ),
                                                ],
                                              ),
                                            );
                                            if (proceedWalkIn != true) return;
                                          }

                                          final zeroItems = cleanItems
                                              .where((it) =>
                                                  ((it['rate'] as num?)
                                                          ?.toDouble() ??
                                                      0) <=
                                                  0)
                                              .toList();
                                          if (zeroItems.isNotEmpty) {
                                            CounterFeedback.warningMedium();
                                            final proceed =
                                                await showGlassDialog<bool>(
                                              context: ctx,
                                              builder: (_) => AlertDialog(
                                                title: const Text(
                                                    '₹0 Rate Warning!'),
                                                content: Text(
                                                  '${zeroItems.length} item(s) have a ₹0 rate:\n${zeroItems.map((e) => e['name']).join(', ')}\n\nAre you sure you want to save?',
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            ctx, false),
                                                    child: const Text(
                                                        'Check Again'),
                                                  ),
                                                  FilledButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            ctx, true),
                                                    child: const Text(
                                                        'Save Anyway'),
                                                  ),
                                                ],
                                              ),
                                            );
                                            if (proceed != true) return;
                                          }

                                          final cleanSum = cleanItems
                                              .fold<double>(
                                                  0,
                                                  (s, e) =>
                                                      s +
                                                      ((e['amount'] as num?)
                                                              ?.toDouble() ??
                                                          0));
                                          final cleanBefore = (cleanSum -
                                                  discount +
                                                  transport)
                                              .clamp(0.0, double.infinity);
                                          final cleanTotal =
                                              cleanBefore.roundToDouble();
                                          final cleanRound =
                                              cleanTotal - cleanBefore;

                                          final finalPartyId = effectiveWalkIn
                                              ? 'walk_in'
                                              : (partyId ?? 'walk_in');
                                          final finalPartyName = effectiveWalkIn
                                              ? (pq.isNotEmpty
                                                  ? pq
                                                  : 'Cash Customer')
                                              : partyObj['name'].toString();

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
                                            'netPayable':
                                                cleanTotal + prevBalance,
                                          };

                                          final updatedStock =
                                              d.stock.map((s) {
                                            final sold = cleanItems.firstWhere(
                                              (e) =>
                                                  e['manual'] != true &&
                                                  e['itemId'] == s['id'],
                                              orElse: () => const {},
                                            );
                                            if (sold.isEmpty) return s;
                                            final cur =
                                                (s['qty'] as num?)?.toInt() ??
                                                    0;
                                            final used =
                                                (sold['qty'] as num?)
                                                        ?.toInt() ??
                                                    0;
                                            return {
                                              ...s,
                                              'qty':
                                                  (cur - used).clamp(0, 999999)
                                            };
                                          }).toList();

                                          final updatedRates =
                                              Map<String, JsonMap>.from(
                                                  d.partyLastRates);
                                          if (!effectiveWalkIn) {
                                            for (final it in cleanItems) {
                                              if (it['manual'] == true) {
                                                continue;
                                              }
                                              updatedRates[
                                                      '${partyId ?? ''}_${it['itemId']}'] =
                                                  {'rate': it['rate']};
                                            }
                                          }

                                          await _save(_withLog(
                                            d.copyWith(
                                              stock: updatedStock,
                                              invoices: [inv, ...d.invoices],
                                              partyLastRates: updatedRates,
                                              nextInvoiceSeq:
                                                  d.nextInvoiceSeq + 1,
                                            ),
                                            'Created $billNo for $finalPartyName (${fmtINR(cleanTotal)})',
                                          ));
                                          CounterFeedback.billSaved();
                                          if (context.mounted) {
                                            Navigator.pop(context);
                                            await showBillSavedPop(
                                                context, billNo);
                                            if (context.mounted) {
                                              await openInvoicePreviewDialog(
                                                  context, inv);
                                            }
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
    final overdueParties = d.parties
        .where((p) =>
            d.partyBalance(p['id'].toString()) > 0 &&
            d.overdueInvoices21Days().any((i) => i['partyId'] == p['id']))
        .toList();

    showGlassSheet(
      context: context,
      isScrollControlled: true,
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
                'Monthly ($mKey): ${monthBills.length} bills ($monthCancelled cancelled) | Net ${fmtINR(d.monthSales(mKey))}'),
            if (overdueParties.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text('21+ Days Overdue WhatsApp Ready:',
                  style: TextStyle(fontWeight: FontWeight.bold)),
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
                      final msg =
                          'Dear ${p['name']}, your pending balance at $kFirmName is ${fmtINR(bal)} (21-day terms). Contact: $kFirmPhones.';
                      openWhatsAppDirect(
                        context: context,
                        phoneRaw: p['phone']?.toString() ?? '',
                        message: msg,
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
  final VoidCallback onBackupNow;
  final Future<void> Function(JsonMap, String) onCancelInvoice;
  final Future<void> Function(JsonMap) onDeleteCancelled;
  final Future<void> Function(JsonMap) onEditInvoice;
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

  Widget _kpiCard(String title, double numericValue, String sub, Color accent,
      {VoidCallback? onTap}) {
    return Expanded(
      child: BouncyTap(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: GlassCard(
          radius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 12,
                      color: kInkMuted,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              SmoothInrText(
                value: numericValue,
                style: TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w800, color: accent),
              ),
              const SizedBox(height: 2),
              Text(sub, style: const TextStyle(fontSize: 11, color: kInkMuted)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool primary = false,
  }) {
    return BouncyTap(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        CounterFeedback.tapLight();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: primary
              ? const LinearGradient(colors: [Color(0xFF38BDF8), kSkyPrimary])
              : LinearGradient(colors: [
                  Colors.white.withOpacity(0.92),
                  kSkyLight.withOpacity(0.82),
                ]),
          border: Border.all(
            color: primary ? kSkyPrimary : Colors.white.withOpacity(0.95),
          ),
          boxShadow: [
            BoxShadow(
              color: (primary ? kSkyPrimary : kSkyDark).withOpacity(0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: primary ? Colors.white : kSkyDark),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: primary ? Colors.white : kInkDark,
              ),
            ),
          ],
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

    final visibleBills = filteredBills.take(40).toList();

    return ListView.builder(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      cacheExtent: 900,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 125),
      itemCount: visibleBills.isEmpty ? 2 : visibleBills.length + 1,
      itemBuilder: (context, idx) {
        if (idx == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (data.needsWeeklyBackup)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: BouncyTap(
                    onTap: widget.onBackupNow,
                    child: const GlassCard(
                      tintColor: Color(0xFFFFFBEB),
                      borderColor: Color(0xFFFDE68A),
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: Icon(Icons.backup_outlined,
                            color: Color(0xFFB45309)),
                        title: Text('Weekly JSON Backup Reminder',
                            style: TextStyle(
                                color: Color(0xFF92400E),
                                fontWeight: FontWeight.w700)),
                        subtitle: Text('Tap to save a safe copy of your data'),
                        trailing: Icon(Icons.download_rounded,
                            color: Color(0xFF92400E)),
                      ),
                    ),
                  ),
                ),
              if (overdue.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: BouncyTap(
                    onTap: () => widget.onGoTab(3),
                    child: GlassCard(
                      tintColor: const Color(0xFFFEF2F2),
                      borderColor: const Color(0xFFFECACA),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 2),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: const Icon(Icons.warning_amber_rounded,
                            color: Colors.red),
                        title: Text(
                            '${overdue.length} Bill(s) Overdue 21+ Days',
                            style: const TextStyle(
                                color: Color(0xFF991B1B),
                                fontWeight: FontWeight.w700)),
                        trailing: const Icon(Icons.arrow_forward_ios,
                            size: 14, color: Color(0xFF991B1B)),
                      ),
                    ),
                  ),
                ),
              Row(
                children: [
                  _kpiCard('Pending Receivable', totalPending, 'Tap to collect',
                      kSkyDark,
                      onTap: () => widget.onGoTab(3)),
                  const SizedBox(width: 8),
                  _kpiCard('Today Sales', todaySales,
                      '${todayBills.length} bill(s)', kSkyPrimary),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _kpiCard(
                      'Month Net ($mKey)',
                      salesDone,
                      'MoM ${diffPct >= 0 ? '+' : ''}${diffPct.toStringAsFixed(0)}%',
                      const Color(0xFF0F766E)),
                  const SizedBox(width: 8),
                  _kpiCard('Stock Value', stockValue, '$lowCount low stock',
                      lowCount > 0 ? const Color(0xFFB45309) : kInkDark,
                      onTap: () => widget.onGoTab(1)),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _quickChip(
                      icon: Icons.add_box_outlined,
                      label: 'New Bill',
                      primary: true,
                      onTap: widget.onOpenNewBill,
                    ),
                    const SizedBox(width: 8),
                    _quickChip(
                      icon: Icons.payments_outlined,
                      label: 'Collect',
                      onTap: () => widget.onGoTab(3),
                    ),
                    const SizedBox(width: 8),
                    _quickChip(
                      icon: Icons.inventory_2_outlined,
                      label: 'Low Stock ($lowCount)',
                      onTap: () => widget.onGoTab(1),
                    ),
                    const SizedBox(width: 8),
                    _quickChip(
                      icon: Icons.nights_stay_outlined,
                      label: 'Closing',
                      onTap: widget.onOpenClosing,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              GlassCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      dense: true,
                      title: const Text('Targets & MoM Analytics',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                          'Sales ${(salesTarget == 0 ? 0 : (salesDone / salesTarget * 100)).clamp(0, 999).toStringAsFixed(0)}% | Collected ${(colTarget == 0 ? 0 : (colDone / colTarget * 100)).clamp(0, 999).toStringAsFixed(0)}%'),
                      trailing: Icon(
                          _showAnalytics
                              ? Icons.expand_less
                              : Icons.expand_more,
                          color: kSkyDark),
                      onTap: () =>
                          setState(() => _showAnalytics = !_showAnalytics),
                    ),
                    AnimatedCrossFade(
                      duration: const Duration(milliseconds: 220),
                      crossFadeState: _showAnalytics
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      firstChild: const SizedBox.shrink(),
                      secondChild: Padding(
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

        if (visibleBills.isEmpty) {
          return const GlassEmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'No Invoices Found',
            subtitle: 'Tap "New Bill" below or adjust your search filter.',
          );
        }

        final inv = visibleBills[idx - 1];
        final cancelled = BusinessData.isCancelled(inv);
        final isEstimate = inv['docType'] == 'estimate';
        final isWalkIn = inv['partyId'] == 'walk_in';

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3.5),
          child: BouncyTap(
            borderRadius: BorderRadius.circular(18),
            onTap: () => openInvoicePreviewDialog(context, inv),
            onLongPress: cancelled
                ? () => widget.onDeleteCancelled(inv)
                : () async {
                    final reasonCtrl =
                        TextEditingController(text: 'Cancelled by user');
                    final ok = await showGlassDialog<bool>(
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
                      await widget.onCancelInvoice(inv, reasonCtrl.text.trim());
                    }
                  },
            child: GlassCard(
              radius: 18,
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              tintColor: cancelled ? const Color(0xFFFEF2F2) : null,
              borderColor: cancelled ? const Color(0xFFFECACA) : null,
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: cancelled
                          ? const Color(0xFFFEE2E2)
                          : (isEstimate ? const Color(0xFFFEF3C7) : kSkyTint),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      cancelled
                          ? Icons.block_rounded
                          : Icons.receipt_long_rounded,
                      size: 19,
                      color: cancelled
                          ? Colors.redAccent
                          : (isEstimate ? const Color(0xFFB45309) : kSkyDark),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${inv['billNo']} · ${inv['partyName']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: kInkDark,
                                  decoration: cancelled
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${inv['date']}',
                              style: const TextStyle(
                                  fontSize: 11.5, color: kInkMuted),
                            ),
                            if (cancelled) StatusBadge.cancelled(),
                            if (!cancelled && isEstimate)
                              StatusBadge.estimate(),
                            if (!cancelled && isWalkIn) StatusBadge.walkIn(),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        fmtINR((inv['grandTotal'] as num?) ?? 0),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: cancelled ? Colors.redAccent : kSkyDark,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (cancelled)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              tooltip: 'Permanently Delete Cancelled Bill',
                              icon: const Icon(Icons.delete_forever_rounded,
                                  size: 20, color: Colors.redAccent),
                              onPressed: () => widget.onDeleteCancelled(inv),
                            )
                          else
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              tooltip: 'Edit Bill',
                              icon: const Icon(Icons.edit_outlined,
                                  size: 18, color: kInkMuted),
                              onPressed: () => widget.onEditInvoice(inv),
                            ),
                          const SizedBox(width: 8),
                          const Icon(Icons.print_outlined,
                              color: kSkyDark, size: 18),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _editTargets(
      BuildContext context, String mKey, double sCur, double cCur) async {
    final sCtrl = TextEditingController(text: sCur.toInt().toString());
    final cCtrl = TextEditingController(text: cCur.toInt().toString());
    final ok = await showGlassDialog<bool>(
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
            const SizedBox(height: 8),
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
          children: [
            Text(label),
            Text(
              fmtINR(value),
              style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()]),
            ),
          ],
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
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              if (lowStockItems.isNotEmpty)
                ActionChip(
                  avatar: const Icon(Icons.playlist_add_check,
                      size: 18, color: kSkyDark),
                  label: Text('Reorder (${lowStockItems.length})'),
                  onPressed: () {
                    final text = lowStockItems.map((e) {
                      final cur = (e['qty'] as num?)?.toInt() ?? 0;
                      final suggest = math.max(5, 10 - cur);
                      return '${e['name']} (Qty: $cur -> Order ~$suggest)';
                    }).join('\n');
                    showGlassDialog(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Low-Stock Reorder List'),
                        content: SelectableText(text),
                        actions: [
                          TextButton(
                            onPressed: () {
                              openWhatsAppDirect(
                                context: context,
                                phoneRaw: '',
                                message: 'Reorder List ($kFirmName):\n$text',
                              );
                            },
                            child: const Text('Share WhatsApp'),
                          ),
                          TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('OK')),
                        ],
                      ),
                    );
                  },
                ),
              const SizedBox(width: 6),
              ActionChip(
                avatar: const Icon(Icons.hourglass_empty,
                    size: 18, color: kSkyDark),
                label: Text('Dead 60d (${deadStockItems.length})'),
                onPressed: () => showGlassDialog(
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
          child: filtered.isEmpty
              ? const GlassEmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'No Stock Items Found',
                  subtitle: 'Tap the "+" button above to add a new stock item.',
                )
              : ListView.builder(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  cacheExtent: 900,
                  padding: const EdgeInsets.fromLTRB(10, 2, 10, 125),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final s = filtered[i];
                    final qty = (s['qty'] as num?)?.toInt() ?? 0;
                    final isLow = qty <= kLowStockThreshold;
                    final sold = soldMap[s['id']?.toString() ?? ''] ?? 0;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3.5),
                      child: BouncyTap(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => _editStockDialog(context, s),
                        child: GlassCard(
                          radius: 18,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          tintColor: isLow ? const Color(0xFFFEF2F2) : null,
                          borderColor: isLow ? const Color(0xFFFECACA) : null,
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${s['name']}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            subtitle: Text(
                                '${s['category']} | Qty: $qty | 30d: $sold | HSN: ${s['hsn'] ?? '-'}'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  fmtINR((s['rate'] as num?) ?? 0),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: kSkyDark,
                                    fontFeatures: [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.tune, color: kSkyDark),
                                  onPressed: () =>
                                      _adjustStockDialog(context, s),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.redAccent),
                                  onPressed: () async {
                                    final ok = await showGlassDialog<bool>(
                                      context: context,
                                      builder: (_) => AlertDialog(
                                        title: Text('Delete ${s['name']}?'),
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
                                              child: const Text('Delete')),
                                        ],
                                      ),
                                    );
                                    if (ok != true) return;
                                    CounterFeedback.warningMedium();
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

  Future<void> _adjustStockDialog(BuildContext context, JsonMap item) async {
    final deltaCtrl = TextEditingController(text: '-1');
    final reasonCtrl = TextEditingController(text: 'Damage / Loss');
    final ok = await showGlassDialog<bool>(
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
            const SizedBox(height: 8),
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

    final ok = await showGlassDialog<bool>(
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
                const SizedBox(height: 6),
                TextField(
                    controller: hsnCtrl,
                    decoration:
                        const InputDecoration(labelText: 'HSN / Part Code')),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: cat,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: kFixedCategories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setLocal(() => cat = v ?? cat),
                ),
                const SizedBox(height: 6),
                TextField(
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Qty')),
                const SizedBox(height: 6),
                TextField(
                    controller: costCtrl,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Purchase Cost')),
                const SizedBox(height: 6),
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
  final Future<void> Function(JsonMap) onDeleteCancelled;
  final void Function(String, BusinessData) onUndo;
  const FoldersTab({
    super.key,
    required this.data,
    required this.onSave,
    required this.onCancelInvoice,
    required this.onDeleteCancelled,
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
          child: parties.isEmpty
              ? const GlassEmptyState(
                  icon: Icons.folder_open_rounded,
                  title: 'No Parties Found',
                  subtitle: 'Tap the person "+" icon above to add a party.',
                )
              : ListView.builder(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  cacheExtent: 900,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 125),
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
                    final promiseDate = p['promiseDate']?.toString() ?? '';

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4.5),
                      child: BouncyTap(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => _openPartyLedgerSheet(
                            context, p, bills, pays, returns, bal),
                        child: GlassCard(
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
                                    StatusBadge.settled(),
                                  ],
                                ],
                              ),
                              if (promiseDate.isNotEmpty && !settled)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    'Promise to Pay: $promiseDate',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFFB45309),
                                        fontWeight: FontWeight.w600),
                                  ),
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
                                        fontFeatures: [
                                          FontFeature.tabularFigures()
                                        ],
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
                                    onPressed: () =>
                                        _creditNoteDialog(context, p),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'Ledger PDF',
                                    icon: const Icon(Icons.picture_as_pdf,
                                        size: 20, color: kSkyPrimary),
                                    onPressed: () async {
                                      final bytes =
                                          await buildPartyLedgerPdfBytes(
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
                                      final ok = await showGlassDialog<bool>(
                                        context: context,
                                        builder: (_) => AlertDialog(
                                          title: Text('Remove ${p['name']}?'),
                                          content: const Text(
                                              'You can Undo right after.'),
                                          actions: [
                                            TextButton(
                                                onPressed: () => Navigator.pop(
                                                    context, false),
                                                child: const Text('Cancel')),
                                            FilledButton(
                                                onPressed: () => Navigator.pop(
                                                    context, true),
                                                child: const Text('Remove')),
                                          ],
                                        ),
                                      );
                                      if (ok != true) return;
                                      CounterFeedback.warningMedium();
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
    final ok = await showGlassDialog<bool>(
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
            const SizedBox(height: 8),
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
    final reminderText =
        'Dear ${party['name']}, your pending balance at $kFirmName is ${fmtINR(bal)} (21-day terms). Contact: $kFirmPhones.';

    showGlassSheet(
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
                  Expanded(
                    child: Text('${party['name']} Ledger',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Open in WhatsApp',
                        icon: const Icon(Icons.chat_rounded,
                            color: Color(0xFF059669)),
                        onPressed: () => openWhatsAppDirect(
                          context: context,
                          phoneRaw: party['phone']?.toString() ?? '',
                          message: reminderText,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Share Ledger PDF',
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
              Text('Balance: ${fmtINR(bal)} | Ph: ${party['phone'] ?? '-'}',
                  style: const TextStyle(
                      color: kSkyDark, fontWeight: FontWeight.w700)),
              const Divider(),
              Expanded(
                child: ListView(
                  controller: ctrl,
                  physics: const BouncingScrollPhysics(),
                  children: [
                    ...bills.map((inv) {
                      final cancelled = BusinessData.isCancelled(inv);
                      return ListTile(
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${inv['billNo']} (${inv['date']})',
                                style: TextStyle(
                                    decoration: cancelled
                                        ? TextDecoration.lineThrough
                                        : null),
                              ),
                            ),
                            if (cancelled) StatusBadge.cancelled(),
                          ],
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
                            if (cancelled)
                              IconButton(
                                tooltip: 'Permanently Delete',
                                icon: const Icon(Icons.delete_forever_rounded,
                                    color: Colors.redAccent),
                                onPressed: () async {
                                  await widget.onDeleteCancelled(inv);
                                  if (context.mounted) Navigator.pop(context);
                                },
                              )
                            else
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
    final limitCtrl = TextEditingController(
        text: (existing?['creditLimit'] ?? 0).toString());
    final promiseCtrl =
        TextEditingController(text: existing?['promiseDate']?.toString() ?? '');

    String cleanPhone(String raw) {
      var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.startsWith('91') && digits.length > 10) {
        digits = digits.substring(digits.length - 10);
      }
      return digits;
    }

    final ok = await showGlassDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? 'Add Party' : 'Edit Party'),
        content: SingleChildScrollView(
          child: Column(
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
                      final clip =
                          await Clipboard.getData(Clipboard.kTextPlain);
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
              const SizedBox(height: 8),
              TextField(
                  controller: limitCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Credit Limit (0 = No Limit)')),
              const SizedBox(height: 8),
              TextField(
                  controller: promiseCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Promise-to-Pay Date (Optional)')),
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
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;

    final nextParty = <String, dynamic>{
      'id': existing?['id'] ?? 'p_${DateTime.now().millisecondsSinceEpoch}',
      'name': nameCtrl.text.trim(),
      'phone': cleanPhone(phoneCtrl.text),
      'openingBalance': double.tryParse(openCtrl.text.trim()) ?? 0,
      'creditLimit': double.tryParse(limitCtrl.text.trim()) ?? 0,
      'promiseDate': promiseCtrl.text.trim(),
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
    final buckets = widget.data.agingBuckets();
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

    final totalPending =
        rows.fold<double>(0, (s, r) => s + (r.balance > 0 ? r.balance : 0));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Chip(
                  backgroundColor: kSkyTint,
                  label: Text('0-21d: ${fmtINR(buckets['0-21'] ?? 0)}',
                      style: const TextStyle(fontSize: 11)),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Chip(
                  backgroundColor: const Color(0xFFFFFBEB),
                  label: Text('22-45d: ${fmtINR(buckets['22-45'] ?? 0)}',
                      style: const TextStyle(fontSize: 11)),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Chip(
                  backgroundColor: const Color(0xFFFEF2F2),
                  label: Text('45+d: ${fmtINR(buckets['45+'] ?? 0)}',
                      style: const TextStyle(fontSize: 11)),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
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
              Text(
                'Pending: ${fmtINR(totalPending)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: kSkyDark,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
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
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 125),
            children: [
              if (rows.isEmpty)
                const GlassEmptyState(
                  icon: Icons.verified_rounded,
                  title: 'All Clear!',
                  subtitle: 'No pending party balances match your filter.',
                )
              else
                ...rows.map((r) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3.5),
                      child: GlassCard(
                        radius: 18,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(r.party['name'].toString(),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            'Pending Balance: ${fmtINR(r.balance)}',
                            style: const TextStyle(
                                fontFeatures: [FontFeature.tabularFigures()]),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'WhatsApp Reminder',
                                icon: const Icon(Icons.chat_rounded,
                                    color: Color(0xFF059669)),
                                onPressed: () {
                                  final msg =
                                      'Dear ${r.party['name']}, your pending balance at $kFirmName is ${fmtINR(r.balance)}. Contact: $kFirmPhones.';
                                  openWhatsAppDirect(
                                    context: context,
                                    phoneRaw:
                                        r.party['phone']?.toString() ?? '',
                                    message: msg,
                                  );
                                },
                              ),
                              FilledButton.tonal(
                                style: FilledButton.styleFrom(
                                  backgroundColor: kSkyTint,
                                  foregroundColor: kSkyDark,
                                ),
                                onPressed: () =>
                                    _collectDialog(context, r.party),
                                child: const Text('Collect'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )),
              if (widget.data.payments.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text('Payment History (Edit / Undo)',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 4),
                ...widget.data.payments.take(20).map((pay) {
                  final partyName = widget.data.parties
                      .firstWhere((e) => e['id'] == pay['partyId'],
                          orElse: () => const {'name': 'Party'})['name']
                      .toString();
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3.5),
                    child: GlassCard(
                      radius: 18,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '$partyName - ${fmtINR((pay['amount'] as num?) ?? 0)}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()]),
                        ),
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
                                CounterFeedback.warningMedium();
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
    final ok = await showGlassDialog<bool>(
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
            const SizedBox(height: 8),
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
    final ok = await showGlassDialog<bool>(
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
              const SizedBox(height: 8),
              TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'Mode / Note')),
              if (partyBills.isNotEmpty) ...[
                const SizedBox(height: 8),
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
    CounterFeedback.billSaved();
    await widget.onSave(widget.data.copyWith(payments: list));
  }
}
