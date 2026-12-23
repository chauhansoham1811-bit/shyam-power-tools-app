import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class MotionBlurController {
  static ui.FragmentProgram? _program;
  static bool _attempted = false;

  static Future<ui.FragmentProgram?> load() async {
    if (_attempted) return _program;
    _attempted = true;
    try {
      _program =
          await ui.FragmentProgram.fromAsset('assets/shaders/motion_blur.frag');
    } catch (_) {
      _program = null;
    }
    return _program;
  }
}

class MotionBlurTransition extends StatelessWidget {
  final Widget child;
  final Animation<double> animation;

  const MotionBlurTransition({
    super.key,
    required this.child,
    required this.animation,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value;
        final blurAmount = (1.0 - (t - 0.5).abs() * 2.0).clamp(0.0, 1.0);
        final program = MotionBlurController._program;

        final slide = SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.08, 0.0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
          child: FadeTransition(opacity: animation, child: child),
        );

        if (program == null || blurAmount <= 0.01) {
          return slide;
        }

        try {
          final shader = program.fragmentShader();
          final filter = ui.ImageFilter.shader(shader);
          return ImageFiltered(
            imageFilter: filter,
            child: slide,
          );
        } catch (_) {
          return slide;
        }
      },
    );
  }
}
