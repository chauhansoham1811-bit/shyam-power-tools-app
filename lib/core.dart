import 'dart:ui' show FontFeature, ImageFilter;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:url_launcher/url_launcher.dart';

typedef JsonMap = Map<String, dynamic>;

const String kFirmName = 'Shyam Power Tools';
const String kFirmAddress = 'Katargam, Surat - 395004';
const String kFirmPhones = '93289 40531 | 94262 32123';
const String kDocPath = 'businesses/shyam_power_tools';
const String kMetaDocPath = 'businesses/shyam_power_tools_meta';
const String kStockCol = 'stock_items';
const String kInvoicesCol = 'invoices';

const String kShopPartyId = 'own_shop';
const String kShopPartyName = 'Shyam Power Tools (Retail Shop)';
const String kDocTypeMarket = 'tax_free';
const String kDocTypeEstimate = 'estimate';
const String kDocTypeShopTransfer = 'shop_transfer';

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

final NumberFormat _inrIntFmt = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);

final NumberFormat _inrDecFmt = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);

final NumberFormat _pdfIntFmt = NumberFormat.currency(
  locale: 'en_IN',
  symbol: 'Rs. ',
  decimalDigits: 0,
);

final NumberFormat _pdfDecFmt = NumberFormat.currency(
  locale: 'en_IN',
  symbol: 'Rs. ',
  decimalDigits: 2,
);

String fmtINR(num value) {
  if (!value.isFinite) return '₹0';
  final v = double.parse(value.toStringAsFixed(2));
  if (v == 0) return _inrIntFmt.format(0);
  return v == v.truncateToDouble()
      ? _inrIntFmt.format(v)
      : _inrDecFmt.format(v);
}

String fmtPdfRs(num value) {
  if (!value.isFinite) return 'Rs. 0';
  final v = double.parse(value.toStringAsFixed(2));
  if (v == 0) return _pdfIntFmt.format(0);
  return v == v.truncateToDouble()
      ? _pdfIntFmt.format(v)
      : _pdfDecFmt.format(v);
}

DateTime todayDateOnly() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

DateTime? parseStrictIsoDate(String raw) {
  final trimmed = raw.trim();
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(trimmed);
  if (match == null) return null;
  final y = int.parse(match.group(1)!);
  final m = int.parse(match.group(2)!);
  final d = int.parse(match.group(3)!);
  final dt = DateTime(y, m, d);
  if (dt.year != y || dt.month != m || dt.day != d) return null;
  return dt;
}

bool isFutureDate(DateTime dateOnly) => dateOnly.isAfter(todayDateOnly());

String cleanPhoneDigits(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('91') && digits.length > 10) {
    digits = digits.substring(digits.length - 10);
  }
  return digits;
}

String buildStylishWhatsAppReminder({
  required String partyName,
  required double balance,
  String? extraNote,
}) {
  final formattedBal = fmtINR(balance.abs());
  final todayDisp = DateFormat('dd MMM yyyy').format(DateTime.now());
  final statusLine = balance >= 0
      ? 'Outstanding Balance: *$formattedBal*'
      : 'Advance / Credit Balance: *$formattedBal*';
  final noteBlock = (extraNote != null && extraNote.trim().isNotEmpty)
      ? '\n• Reference: ${extraNote.trim()}'
      : '';
  return '''*$kFirmName*
_Account Statement Reminder · ${todayDisp}_

Dear *$partyName*,

Greetings from *$kFirmName* ($kFirmAddress).
This is a courteous reminder regarding your account balance under our standard *21-day payment terms*.

• $statusLine$noteBlock

Kindly arrange to clear the pending dues at your earliest convenience and share the payment confirmation or UTR receipt here for immediate ledger update.

For any billing assistance, please contact:
$kFirmPhones

Thank you for your valued business.''';
}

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
                    const Color(0xFF38BDF8).withOpacity(0.24),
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
                    const Color(0xFF7DD3FC).withOpacity(0.20),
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
    this.blur = 0,
    this.padding = const EdgeInsets.all(14),
    this.tintColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final c1 = (tintColor ?? Colors.white).withOpacity(0.95);
    final c2 = (tintColor ?? kSkyLight).withOpacity(0.90);
    final c3 = (tintColor ?? kSkyTint).withOpacity(0.82);

    final container = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c1, c2, c3],
        ),
        border: Border.all(
          color: borderColor ?? Colors.white.withOpacity(0.96),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: kSkyDark.withOpacity(0.07),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );

    if (blur <= 0) {
      return RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: container,
        ),
      );
    }

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: container,
        ),
      ),
    );
  }
}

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
        ? [base.withOpacity(0.94), base.withOpacity(0.88)]
        : [
            Colors.white.withOpacity(0.95),
            kSkyLight.withOpacity(0.88),
            kSkyTint.withOpacity(0.62),
          ];
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        border: Border.all(
          color: borderColor ?? Colors.white.withOpacity(0.96),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: kSkyDark.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}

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
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          borderRadius: widget.borderRadius,
          child: InkWell(
            borderRadius: widget.borderRadius,
            splashColor: kSkyPrimary.withOpacity(0.10),
            highlightColor: kSkyTint.withOpacity(0.14),
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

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

  factory StatusBadge.shopTransfer() => const StatusBadge(
        label: 'SHOP TRANSFER',
        bgColor: Color(0xFFECFDF5),
        borderColor: Color(0xFFA7F3D0),
        textColor: Color(0xFF047857),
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
              final alpha = 0.55 + (_ctrl.value * 0.35);
              Widget bar(double h) => Container(
                    height: h,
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

class SmoothInrText extends StatelessWidget {
  final double value;
  final TextStyle? style;
  const SmoothInrText({super.key, required this.value, this.style});

  @override
  Widget build(BuildContext context) {
    final mergedStyle = (style ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final safeVal = value.isFinite ? value : 0.0;
    final target = double.parse(safeVal.toStringAsFixed(2));
    final isWhole = target == target.truncateToDouble();
    return Text(
      isWhole ? _inrIntFmt.format(target.round()) : _inrDecFmt.format(target),
      style: mergedStyle,
    );
  }
}

Future<void> showBillSavedPop(BuildContext context, String label) async {
  if (!context.mounted) return;
  showGeneralDialog(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0x300369A1),
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (ctx, _, __) {
      Future.delayed(const Duration(milliseconds: 520), () {
        if (ctx.mounted && Navigator.of(ctx).canPop()) {
          Navigator.of(ctx).pop();
        }
      });
      return Center(
        child: Material(
          color: Colors.transparent,
          child: GlassSurface(
            radius: 28,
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
                  'Saved!',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: kInkDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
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
        scale: Tween<double>(begin: 0.90, end: 1.0).animate(
          CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
        ),
        child: child,
      ),
    ),
  );
  await Future.delayed(const Duration(milliseconds: 560));
}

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
    (icon: Icons.track_changes_rounded, label: 'Targets'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: GlassSurface(
          radius: 28,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: List.generate(_items.length, (i) {
              final item = _items[i];
              final selected = i == currentIndex;
              return Expanded(
                child: BouncyTap(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => onTap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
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
                                color: kSkyPrimary.withOpacity(0.24),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.icon,
                          size: 20,
                          color: selected ? Colors.white : kInkMuted,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9.8,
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

Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: const Color(0x4D0F172A),
    builder: (ctx) => builder(ctx),
  );
}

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
    barrierColor: const Color(0x4D0F172A),
    builder: (ctx) => ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withOpacity(0.98),
              kSkyLight.withOpacity(0.97),
              kSkyTint.withOpacity(0.94),
            ],
          ),
          border: Border(
            top: BorderSide(color: Colors.white.withOpacity(0.98), width: 1.4),
          ),
        ),
        child: builder(ctx),
      ),
    ),
  );
}

Future<bool> openWhatsAppDirect({
  required BuildContext context,
  required String phoneRaw,
  required String message,
}) async {
  final digits = cleanPhoneDigits(phoneRaw);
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
