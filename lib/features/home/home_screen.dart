import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import '../../core/app_routes.dart';
import '../../core/app_strings.dart';
import '../../core/app_theme.dart';
import '../../core/widgets.dart';
import '../add_sources/check_provider.dart';
import '../analysis/data/app_error.dart';
import '../analysis/data/product_repository.dart' show firstUrl;
import '../analysis/models/product_report.dart';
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
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
            children: [
              Row(
                children: [
                  const _Logo(),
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
              const SizedBox(height: 20),
              _H2(S.how),
              for (final (i, t) in [S.how1, S.how2, S.how3].indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.accent,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(t, style: const TextStyle(fontSize: 18)),
                      ),
                    ],
                  ),
                ),
              _H2(S.trySample),
              SizedBox(
                height: 190,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final n in CheckProvider.sampleNames)
                      _SampleCard(
                        name: n,
                        report: samples[n],
                        onTap: () => _openSample(n),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Chip('📜 Legal Metrology Rules 2011'),
                  _Chip('🍽️ FSSAI Labelling 2020'),
                  _Chip('🔬 ${S.trust}'),
                ],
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

class _Logo extends StatelessWidget {
  const _Logo();
  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      gradient: const LinearGradient(
        colors: [AppColors.aiStart, AppColors.aiEnd],
      ),
    ),
    child: const Text(
      'V',
      style: TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w800,
        fontSize: 22,
      ),
    ),
  );
}

class _H2 extends StatelessWidget {
  const _H2(this.t);
  final String t;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 26, 0, 12),
    child: Text(
      t,
      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip(this.t);
  final String t;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: AppColors.border),
    ),
    child: Text(
      t,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ),
  );
}

class _SampleCard extends StatelessWidget {
  const _SampleCard({
    required this.name,
    required this.report,
    required this.onTap,
  });
  final String name;
  final ProductReport? report;
  final VoidCallback onTap;

  static const _emoji = {'oats': '🥣', 'powerbank': '🔋', 'sunscreen': '🧴'};

  @override
  Widget build(BuildContext context) {
    final r = report;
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
          onTap: onTap,
          child: SizedBox(
            width: 200,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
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
                      _emoji[name] ?? '📦',
                      style: const TextStyle(fontSize: 40),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    r?.name ?? name,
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
                        borderRadius: BorderRadius.circular(99),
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
  }
}
