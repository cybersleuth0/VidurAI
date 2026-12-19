import 'dart:async';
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

/// Max content width so pages don't stretch on tablets / landscape.
const maxContentWidth = 600.0;

/// Space for the end of a scrollable: the system nav bar height, or [minimum] if the bar is smaller/absent.
double bottomPadding(BuildContext context, {double minimum = 16}) {
  final viewPadding = MediaQuery.viewPaddingOf(context).bottom;
  return viewPadding > minimum ? viewPadding : minimum;
}

/// List padding that keeps content <= [maxContentWidth] and centred; the scroll area stays full width.
EdgeInsets pagePadding(
  BuildContext context, {
  required double top,
  required double bottom,
}) {
  final side = math.max(
    18.0,
    (MediaQuery.sizeOf(context).width - maxContentWidth) / 2,
  );
  return EdgeInsets.fromLTRB(
    side,
    top,
    side,
    bottomPadding(context, minimum: bottom),
  );
}

/// Bold 24px section heading used on Home and Report.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.top = 26});
  final String text;
  final double top;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(0, top, 0, 12),
    child: Text(
      text,
      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
    ),
  );
}

/// App logo; decorative, the "VidurAI" title beside it carries the meaning.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, required this.size});
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
      child: Image.asset(
        'assets/icon/icon.png',
        width: size,
        height: size,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
      ),
    ),
  );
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
    this.altIcon,
  });
  final IconData icon;

  /// When set, the icon morphs icon <-> altIcon every 2 s.
  final IconData? altIcon;
  final String label;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        altIcon == null ? Icon(icon, size: 24) : _MorphIcon(icon, altIcon!),
        const SizedBox(width: 10),
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    );
    const size = Size.fromHeight(60);
    return filled
        // Blue → indigo → orange AI gradient, from the reference design.
        ? Opacity(
            opacity: onPressed == null ? 0.5 : 1,
            child: DecoratedBox(
              decoration: const ShapeDecoration(
                shape: StadiumBorder(),
                gradient: LinearGradient(
                  colors: [
                    Color(0xFF2563EB),
                    Color(0xFF6366F1),
                    Color(0xFFF97316),
                  ],
                  stops: [0, 0.42, 1],
                ),
                shadows: [
                  BoxShadow(
                    color: Color(0x662563EB),
                    offset: Offset(0, 10),
                    blurRadius: 24,
                    spreadRadius: -8,
                  ),
                  BoxShadow(
                    color: Color(0x59F97316),
                    offset: Offset(0, 6),
                    blurRadius: 18,
                    spreadRadius: -8,
                  ),
                ],
              ),
              child: FilledButton(
                onPressed: onPressed,
                style: FilledButton.styleFrom(
                  minimumSize: size,
                  shape: const StadiumBorder(),
                  backgroundColor: Colors.transparent,
                  disabledBackgroundColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  disabledForegroundColor: Colors.white,
                  shadowColor: Colors.transparent,
                  textStyle: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: child,
              ),
            ),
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

/// Cycles two icons with a spin + scale swap (e.g. search -> AI sparkle).
class _MorphIcon extends StatefulWidget {
  const _MorphIcon(this.a, this.b);
  final IconData a, b;
  @override
  State<_MorphIcon> createState() => _MorphIconState();
}

class _MorphIconState extends State<_MorphIcon> {
  bool _alt = false;
  late final Timer _timer = Timer.periodic(
    const Duration(seconds: 2),
    (_) => setState(() => _alt = !_alt),
  );

  @override
  void initState() {
    super.initState();
    _timer; // start the lazy timer
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 450),
    switchInCurve: Curves.easeOutBack,
    transitionBuilder: (child, a) => RotationTransition(
      turns: Tween(begin: -0.25, end: 0.0).animate(a),
      child: ScaleTransition(scale: a, child: child),
    ),
    child: Icon(_alt ? widget.b : widget.a, key: ValueKey(_alt), size: 24),
  );
}
