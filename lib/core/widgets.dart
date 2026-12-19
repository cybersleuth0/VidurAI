import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_strings.dart';
import 'app_theme.dart';

/// Verdict -> colours/icon/label (never colour alone: icon + word too).
class VerdictStyle {
  const VerdictStyle(this.color, this.bg, this.icon, this.label);
  final Color color;
  final Color bg;
  final String icon;
  final String label;

  static VerdictStyle of(String v) => switch (v) {
    'ok' => const VerdictStyle(AppColors.ok, AppColors.okBg, '🟢', S.ok),
    'problem' => const VerdictStyle(
      AppColors.problem,
      AppColors.problemBg,
      '🔴',
      S.problem,
    ),
    _ => const VerdictStyle(
      AppColors.careful,
      AppColors.carefulBg,
      '🟡',
      S.careful,
    ),
  };
}

/// Soft top glow shared by Home / Add / Report.
class GlowBackground extends StatelessWidget {
  const GlowBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: -80,
          left: -40,
          right: -40,
          height: 340,
          child: Opacity(
            opacity: 0.6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.4, -0.4),
                  radius: 0.6,
                  colors: [
                    AppColors.glowStart,
                    AppColors.glowEnd,
                    AppColors.bg.withValues(alpha: 0),
                  ],
                  stops: const [0, 0.45, 1],
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.margin,
  });
  final Widget child;
  final Color color;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: margin ?? const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

/// Circular score ring with the number in the middle.
class ScoreRing extends StatelessWidget {
  const ScoreRing({
    super.key,
    required this.score,
    required this.color,
    this.size = 110,
    this.fontSize = 34,
    this.track = Colors.white,
  });
  final int score;
  final Color color;
  final double size;
  final double fontSize;
  final Color track;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(score, color, track),
        child: Center(
          child: Text(
            '$score',
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.score, this.color, this.track);
  final int score;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const w = 9.0;
    final rect = Offset.zero & size;
    final r = rect.deflate(w / 2);
    canvas.drawArc(
      r,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..color = Colors.white,
    );
    canvas.drawArc(
      r,
      -math.pi / 2,
      math.pi * 2 * score / 100,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter o) =>
      o.score != score || o.color != color || o.track != track;
}

/// Big pill button, 60 high. [filled] = marigold CTA, else outlined.
class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.filled = true,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 24),
        const SizedBox(width: 10),
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    );
    const size = Size.fromHeight(60);
    return filled
        ? FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              minimumSize: size,
              textStyle: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: child,
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: size,
              foregroundColor: AppColors.ink,
              backgroundColor: Colors.white,
              side: const BorderSide(color: AppColors.ink, width: 2),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: child,
          );
  }
}

/// Gradient line that sweeps top↔bottom over [child] while [active] (Home live-scan + Add overlay).
class ScanLine extends StatefulWidget {
  const ScanLine({super.key, required this.child, this.active = true});
  final Widget child;
  final bool active;

  @override
  State<ScanLine> createState() => _ScanLineState();
}

class _ScanLineState extends State<ScanLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(ScanLine old) {
    super.didUpdateWidget(old);
    if (widget.active && !_c.isAnimating) _c.repeat(reverse: true);
    if (!widget.active) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (widget.active)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, _) => Align(
                  alignment: Alignment(0, -1 + 2 * _c.value),
                  child: Container(
                    height: 3,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.aiStart, AppColors.aiEnd],
                      ),
                      boxShadow: [
                        BoxShadow(color: AppColors.aiStart, blurRadius: 14),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
