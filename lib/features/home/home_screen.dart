import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import '../../core/app_routes.dart';
import '../../core/app_strings.dart';
import '../../core/app_theme.dart';
import '../../core/widgets.dart';
import '../add_sources/check_provider.dart';
import '../analysis/data/product_repository.dart' show firstUrl;
import '../analysis/models/product_report.dart';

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
              const _Pill(S.demo),
              Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: '${S.h1a}\n'),
                    TextSpan(
                      text: S.h1b,
                      style: TextStyle(
                        foreground: Paint()
                          ..shader = const LinearGradient(
                            colors: [AppColors.accent, AppColors.cta],
                          ).createShader(const Rect.fromLTWH(0, 0, 260, 40)),
                      ),
                    ),
                  ],
                ),
                style: text.headlineLarge?.copyWith(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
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
                label: S.checkOne,
                onPressed: () {
                  context.read<CheckProvider>().reset();
                  Navigator.pushNamed(context, AppRoutes.addSources);
                },
              ),
              const SizedBox(height: 10),
              BigButton(
                icon: Icons.balance,
                label: S.compare,
                filled: false,
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.compare),
              ),
              const SizedBox(height: 20),
              const _LiveScan(),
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

class _Pill extends StatelessWidget {
  const _Pill(this.t);
  final String t;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        t,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.accent,
        ),
      ),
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

/// Auto-cycling "live scan" demo card (decorative).
class _LiveScan extends StatefulWidget {
  const _LiveScan();
  @override
  State<_LiveScan> createState() => _LiveScanState();
}

class _LiveScanState extends State<_LiveScan>
    with SingleTickerProviderStateMixin {
  static const _data = [
    (
      '🔋',
      'VoltMax 20000mAh',
      '20000mAh Fast Charging Power Bank',
      [
        'Listing: 20000 mAh · Pack: ≈13000 mAh',
        'Amazon · Pack photo · Spec sheet',
        'No BIS R-number found',
      ],
    ),
    (
      '🥣',
      'NutriCrunch Choco Oats',
      'High protein · No added sugar',
      [
        'Protein per 100 g: not given',
        'Amazon · Flipkart',
        'Contains milk and nuts',
      ],
    ),
    (
      '🧴',
      'SunSafe SPF 50',
      'SPF 50 PA+++ Dermatologist tested',
      ['SPF 50 PA+++ on pack', 'Nykaa · Pack photo', 'No safety issue found'],
    ),
  ];
  static const _tabs = [S.tSpecs, S.tSources, S.tSafety];
  static const _icons = ['📐', '🔗', '🛡️'];

  late final AnimationController _scan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);
  Timer? _timer;
  int _item = 0, _chars = 0, _tab = 0, _hold = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 60), (_) {
      final d = _data[_item];
      setState(() {
        if (_chars < d.$3.length) {
          _chars++;
          _tab = _chars > d.$3.length ~/ 2
              ? (_chars >= d.$3.length ? 2 : 1)
              : 0;
        } else if (++_hold > 40) {
          _hold = 0;
          _chars = 0;
          _tab = 0;
          _item = (_item + 1) % _data.length;
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = _data[_item];
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '● ${S.live}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 70,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: const LinearGradient(
                          colors: [AppColors.aiStart, AppColors.aiEnd],
                        ),
                      ),
                      child: Text(d.$1, style: const TextStyle(fontSize: 28)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.$2,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                          SizedBox(
                            height: 54,
                            child: Text(
                              '${d.$3.substring(0, _chars)}|',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final (i, t) in _tabs.indexed)
                      Expanded(
                        child: Container(
                          margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _tab == i
                                ? AppColors.accent
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            t,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                              color: _tab == i ? Colors.white : AppColors.ink,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 56,
                  child: Text(
                    '${_icons[_tab]} ${d.$4[_tab]}',
                    style: const TextStyle(
                      fontSize: 16,
                      color: Color(0xFF3A4266),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _scan,
                builder: (_, _) => Align(
                  alignment: Alignment(0, -1 + 2 * _scan.value),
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
      ),
    );
  }
}
