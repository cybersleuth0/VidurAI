import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import '../../core/app_preview.dart';
import '../../core/app_routes.dart';
import '../../core/string_x.dart';
import '../../core/app_strings.dart';
import '../../core/app_theme.dart';
import '../../core/widgets.dart';
import '../add_sources/check_provider.dart';
import '../../repository/app_error.dart';
import '../../repository/product_repository.dart' show firstUrl;
import '../overlay/overlay_service.dart';

// ═══════════════════════════════════════════════════════════════════════════
// SCREEN
// ═══════════════════════════════════════════════════════════════════════════

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  StreamSubscription<List<SharedMediaFile>>? _shareSub;

  @override
  void initState() {
    super.initState();
    context.read<CheckProvider>().preloadSamples();
    // Cold start: Home only exists once the splash finished Firebase init, so the check is safe to run.
    ReceiveSharingIntent.instance.getInitialMedia().then(_onShare);
    // Warm start: app already open.
    _shareSub = ReceiveSharingIntent.instance.getMediaStream().listen(_onShare);
  }

  @override
  void dispose() {
    _shareSub?.cancel();
    super.dispose();
  }

  void _snack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
        margin: const EdgeInsets.all(20),
      ),
    );
  }

  Future<void> _startBubble() async {
    try {
      if (!await OverlayService.isReaderOn() && mounted) {
        final choice = await showDialog<String>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text(S.readerTitle),
            content: const Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(S.readerBody),
                SizedBox(height: 12),
                Text(S.readerSteps),
                SizedBox(height: 12),
                Text(S.readerGrey),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, 'skip'),
                child: const Text(S.readerSkip),
              ),
              TextButton(
                onPressed: () => Navigator.pop(c, 'appinfo'),
                child: const Text(S.readerAppInfo),
              ),
              TextButton(
                onPressed: () => Navigator.pop(c, 'settings'),
                child: const Text(S.readerOpen),
              ),
            ],
          ),
        );
        // Settings screens open; the user taps the bubble button again after enabling.
        if (choice == 'settings') {
          await OverlayService.openReaderSettings();
          return;
        }
        if (choice == 'appinfo') {
          await OverlayService.openAppInfo();
          return;
        }
      }
      final r = await OverlayService.start();
      if (!mounted) return;
      if (r == 'needs_overlay') _snack(S.bubbleAllow, AppColors.ink);
      if (r == 'started') _snack(S.bubbleOn, AppColors.ok);
    } catch (e, st) {
      if (mounted) _snack(friendlyError(e, st), AppColors.problem);
    }
  }

  /// "Share to VidurAI": screenshots -> merged report, or a product link -> report.
  Future<void> _onShare(List<SharedMediaFile> media) async {
    if (media.isEmpty || !mounted) return;
    ReceiveSharingIntent.instance.reset(); // consume so it never re-triggers
    final p = context.read<CheckProvider>();
    // shortcut: a share that arrives while a check is running is dropped.
    if (p.state == CheckState.loading) return;
    final images = [
      for (final m in media)
        if (m.type == SharedMediaType.image) m.path,
    ];
    final url = firstUrl(
      [
        for (final m in media)
          if (m.type == SharedMediaType.text || m.type == SharedMediaType.url)
            m.path,
      ].join(' '),
    );
    if (images.isEmpty && url == null) return;
    // shortcut: full-size screenshots are sent as-is (no resize); downscale if requests get slow.
    final bytes = [
      for (final path in images.take(3)) await File(path).readAsBytes(),
    ];
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.addSources,
      (r) => r.settings.name == AppRoutes.home,
    );
    if (images.length > 3) _snack(S.maxShared, AppColors.careful);
    await (images.isNotEmpty
        ? p.runSharedImages(bytes)
        : p.runSharedLink(url!));
    if (!mounted) return;
    if (p.state == CheckState.done) {
      Navigator.pushNamed(context, AppRoutes.report);
    } else if (p.state == CheckState.idle && p.error != null) {
      _snack(
        p.error!,
        AppColors.problem,
      ); // unreadable link: Add sources + snackbar
    }
  }

  Future<void> _openSample(String name) async {
    final p = context.read<CheckProvider>();
    await p.loadSample(name);
    if (!mounted) return;
    if (p.state == CheckState.done) {
      Navigator.pushNamed(context, AppRoutes.report);
    } else {
      _snack(p.error ?? 'Something went wrong', AppColors.problem);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final samples = context.watch<CheckProvider>().samples;
    final pad = pagePadding(context, top: 16, bottom: 32);
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(
            // Horizontal lists reach the screen edges; everything else carries the side margin.
            padding: pad.copyWith(left: 0, right: 0),
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: pad.left),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const AppLogo(size: 40),
                        const SizedBox(width: 10),
                        Text(
                          AppStrings.appName,
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 22,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _RotatingHeadline(
                      // Inter extrabold, tight tracking: matches the reference hero.
                      style: GoogleFonts.inter(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                        letterSpacing: -0.85,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      S.sub,
                      style: text.bodyLarge?.copyWith(
                        fontSize: 18,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    BigButton(
                      icon: Icons.search,
                      altIcon: Icons.auto_awesome,
                      label: S.checkOne,
                      onPressed: () {
                        context.read<CheckProvider>().reset();
                        Navigator.pushNamed(context, AppRoutes.addSources);
                      },
                    ),
                    const SizedBox(height: 10),
                    BigButton(
                      icon: Icons.bubble_chart,
                      label: S.bubble,
                      filled: false,
                      onPressed: _startBubble,
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
              const _ChipTicker(),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: pad.left),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 6),
                    SectionTitle(S.how),
                    const _HowTimeline(),
                    SectionTitle(S.trySample),
                  ],
                ),
              ),
              SizedBox(
                height: 190,
                // Fade the end edge so users can tell the row scrolls.
                child: ShaderMask(
                  shaderCallback: (bounds) => const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.white,
                      Colors.white,
                      Colors.white,
                      Colors.transparent,
                    ],
                    stops: [0.0, 0.0, 0.88, 1.0],
                  ).createShader(bounds),
                  blendMode: BlendMode.dstIn,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: pad.left),
                    children: [
                      ...CheckProvider.sampleNames.map((n) {
                        const emoji = {
                          'oats': '🥣',
                          'powerbank': '🔋',
                          'sunscreen': '🧴',
                        };
                        final r = samples[n];
                        final v = r == null ? null : VerdictStyle.of(r.verdict);
                        return Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: Material(
                            color: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: const BorderSide(color: AppColors.border),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () => _openSample(n),
                              child: SizedBox(
                                width: 200,
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (r != null)
                                        ScoreRing(
                                          score: r.score,
                                          color: v!.color,
                                          size: 64,
                                          fontSize: 20,
                                        )
                                      else
                                        Text(
                                          emoji[n] ?? '📦',
                                          style: const TextStyle(fontSize: 40),
                                        ),
                                      const SizedBox(height: 8),
                                      Text(
                                        (r?.name).orPlaceholder(n),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700,
                                          height: 1.2,
                                        ),
                                      ),
                                      const Spacer(),
                                      if (v != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: v.bg,
                                            borderRadius: BorderRadius.circular(
                                              99,
                                            ),
                                          ),
                                          child: Text(
                                            '${v.icon} ${v.label}',
                                            style: TextStyle(
                                              color: v.color,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// WIDGETS
// ═══════════════════════════════════════════════════════════════════════════

class _RotatingHeadline extends StatefulWidget {
  const _RotatingHeadline({required this.style});
  final TextStyle style;
  @override
  State<_RotatingHeadline> createState() => _RotatingHeadlineState();
}

class _RotatingHeadlineState extends State<_RotatingHeadline> {
  int _i = 0;
  late final Timer _timer = Timer.periodic(
    const Duration(milliseconds: 2800),
    (_) => setState(() => _i = (_i + 1) % S.heroPhrases.length),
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
  Widget build(BuildContext context) {
    final phrase = S.heroPhrases[_i];
    // Scale both lines together so the static line always fits on one row.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(S.h1, maxLines: 1, style: widget.style),
          SizedBox(
            height: widget.style.fontSize! * widget.style.height!,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 450),
              reverseDuration: const Duration(milliseconds: 150),
              switchInCurve: const Cubic(0.22, 1, 0.36, 1),
              layoutBuilder: (cur, prev) =>
                  Stack(alignment: Alignment.center, children: [...prev, ?cur]),
              transitionBuilder: (child, a) => AnimatedBuilder(
                animation: a,
                builder: (_, c) {
                  final t = 1 - a.value;
                  return Opacity(
                    opacity: a.value.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(0, 12 * t),
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(
                          sigmaX: 4 * t,
                          sigmaY: 4 * t,
                        ),
                        child: c,
                      ),
                    ),
                  );
                },
                child: child,
              ),
              child: Align(
                key: ValueKey(phrase),
                alignment: Alignment.center,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    phrase,
                    maxLines: 1,
                    style: widget.style.copyWith(color: AppColors.accent),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HowTimeline extends StatefulWidget {
  const _HowTimeline();
  @override
  State<_HowTimeline> createState() => _HowTimelineState();
}

class _HowTimelineState extends State<_HowTimeline> {
  static const _steps = [S.how1, S.how2, S.how3];
  Timer? _timer;
  int _tick = 0; // 0,1,2,3 then 3 held for 2 ticks (1800ms), then wraps

  int get _lit => _tick % 6 > 3 ? 3 : _tick % 6;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    _timer = null;
    if (!MediaQuery.disableAnimationsOf(context)) {
      _timer = Timer.periodic(const Duration(milliseconds: 900), (_) {
        if (mounted) setState(() => _tick++);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lit = MediaQuery.disableAnimationsOf(context) ? 3 : _lit;
    return Semantics(
      label: [for (final (i, t) in _steps.indexed) '${i + 1}. $t'].join(', '),
      child: ExcludeSemantics(
        child: Column(
          children: [
            for (final (i, t) in _steps.indexed)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 44,
                      child: Column(
                        children: [
                          _stepCircle(i, i < lit),
                          if (i < _steps.length - 1)
                            Expanded(child: _connector(i < lit)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        // top 9 centres line 1 on the 44px circle; bottom 24 leaves room for the connector.
                        padding: EdgeInsets.only(
                          top: 9,
                          bottom: i < _steps.length - 1 ? 24 : 0,
                        ),
                        child: Text(t, style: const TextStyle(fontSize: 18)),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _stepCircle(int i, bool done) => AnimatedContainer(
    duration: const Duration(milliseconds: 300),
    width: 44,
    height: 44,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: done ? AppColors.okBg : AppColors.surface,
      shape: BoxShape.circle,
      border: Border.all(
        color: done ? AppColors.ok.withValues(alpha: 0.4) : AppColors.border,
      ),
    ),
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (c, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: a, child: c),
      ),
      child: done
          ? const Icon(
              Icons.check,
              key: ValueKey('c'),
              size: 22,
              color: AppColors.ok,
            )
          : Text(
              '${i + 1}',
              key: const ValueKey('n'),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.accent,
                fontSize: 18,
              ),
            ),
    ),
  );

  Widget _connector(bool done) => Center(
    child: SizedBox(
      width: 3,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: AppColors.border)),
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: done ? 1 : 0),
              // snap back to grey on reset
              duration: Duration(milliseconds: done ? 600 : 0),
              builder: (_, v, _) => Align(
                alignment: Alignment.topCenter,
                child: FractionallySizedBox(
                  heightFactor: v,
                  widthFactor: 1,
                  child: ColoredBox(
                    color: AppColors.ok.withValues(alpha: 0.45),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ChipTicker extends StatefulWidget {
  const _ChipTicker();
  @override
  State<_ChipTicker> createState() => _ChipTickerState();
}

class _ChipTickerState extends State<_ChipTicker>
    with SingleTickerProviderStateMixin {
  static const _texts = [
    '📜 Legal Metrology Rules 2011',
    '🍽️ FSSAI Labelling 2020',
    '🔬 ${S.trust}',
  ];
  static const _speed = 30.0; // logical px per second
  final _scroll = ScrollController();
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((now) {
      final dt = (now - _last).inMicroseconds / 1e6;
      _last = now;
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.offset + dt * _speed);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _ticker.isActive) _ticker.stop();
    if (!still && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: _texts.join(', '),
    child: ExcludeSemantics(
      // Soft edges so chips glide in and out instead of popping at the border.
      child: ShaderMask(
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.transparent,
            Colors.white,
            Colors.white,
            Colors.transparent,
          ],
          stops: [0.0, 0.12, 0.88, 1.0],
        ).createShader(bounds),
        blendMode: BlendMode.dstIn,
        child: SizedBox(
          height: 44,
          child: ListView.builder(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.okBg,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: AppColors.ok.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    _texts[i % _texts.length],
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// ═══════════════════════════════════════════════════════════════════════════
// PREVIEWS (flutter widget-preview start)
// ═══════════════════════════════════════════════════════════════════════════

@AppPreview(name: 'Trust chips ticker', size: Size(380, 60))
Widget chipTickerPreview() => const ColoredBox(
  color: AppColors.bg,
  child: Center(child: _ChipTicker()),
);

@AppPreview(name: 'How it works timeline', size: Size(380, 300))
Widget howTimelinePreview() => const ColoredBox(
  color: AppColors.bg,
  child: Padding(padding: EdgeInsets.all(18), child: _HowTimeline()),
);
