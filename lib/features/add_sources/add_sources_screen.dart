import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/app_preview.dart';
import '../../core/app_routes.dart';
import '../../core/app_strings.dart';
import '../../core/app_theme.dart';
import '../../core/widgets.dart';
import 'check_provider.dart';

// ═══════════════════════════════════════════════════════════════════════════
// SCREEN
// ═══════════════════════════════════════════════════════════════════════════

class AddSourcesScreen extends StatefulWidget {
  const AddSourcesScreen({super.key});
  @override
  State<AddSourcesScreen> createState() => _AddSourcesScreenState();
}

class _AddSourcesScreenState extends State<AddSourcesScreen> {
  Future<void> _pick(BuildContext context, ImageSource src) async {
    final p = context.read<CheckProvider>();
    try {
      final left = CheckProvider.maxImages - p.images.length;
      if (left <= 0) return;
      final files = src == ImageSource.camera
          ? [
              ?await ImagePicker().pickImage(
                source: src,
                maxWidth: 1024,
                imageQuality: 85,
              ),
            ]
          : await ImagePicker().pickMultiImage(
              limit: left < 2 ? null : left, // plugin requires limit >= 2
              maxWidth: 1024,
              imageQuality: 85,
            );
      for (final f in files.take(left)) {
        p.addImage(await f.readAsBytes());
      }
    } catch (e) {
      debugPrint('pick failed: $e');
    }
  }

  Future<void> _run(BuildContext context) async {
    final p = context.read<CheckProvider>();
    await p.runCheck();
    if (context.mounted && p.state == CheckState.done) {
      Navigator.pushNamed(context, AppRoutes.report);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<CheckProvider>();
    final loading = p.state == CheckState.loading;
    final text = Theme.of(context).textTheme;
    final pad = pagePadding(context, top: 12, bottom: 32);
    return PopScope(
      canPop: !loading,
      child: Scaffold(
        body: Stack(
          children: [
            GlowBackground(
              child: SafeArea(
                bottom: false,
                child: ListView(
                  // Thumbnail strip reaches the screen edges; everything else carries the side margin.
                  padding: pad.copyWith(left: 0, right: 0),
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: pad.left),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: IconButton.filledTonal(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.arrow_back, size: 26),
                              style: IconButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                backgroundColor: Colors.white,
                                side: const BorderSide(color: AppColors.border),
                              ),
                              tooltip: 'Back',
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            S.addTitle,
                            style: text.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 28,
                            ),
                          ),
                          const SizedBox(height: 16),
                          BigButton(
                            icon: Icons.photo_camera,
                            label: S.takePhoto,
                            onPressed: () => _pick(context, ImageSource.camera),
                          ),
                          const SizedBox(height: 10),
                          BigButton(
                            icon: Icons.photo_library,
                            label: S.gallery,
                            filled: false,
                            onPressed: () =>
                                _pick(context, ImageSource.gallery),
                          ),
                          const SizedBox(height: 16),
                          const SizedBox(height: 8),
                          const Text(
                            S.multiTip,
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                    if (p.images.isNotEmpty) ...[
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: pad.left),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              height: 220,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: AppColors.border),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: ScanLine(
                                child: SizedBox.expand(
                                  child: Image.memory(
                                    p.images.first,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 72,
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
                              for (final (i, b) in p.images.indexed)
                                Container(
                                  width: 72,
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Image.memory(b, fit: BoxFit.cover),
                                      Positioned(
                                        top: 0,
                                        right: 0,
                                        child: GestureDetector(
                                          onTap: () => p.removeImage(i),
                                          child: Container(
                                            padding: const EdgeInsets.all(4),
                                            color: AppColors.ink.withValues(
                                              alpha: 0.6,
                                            ),
                                            child: const Icon(
                                              Icons.close,
                                              size: 16,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (p.images.length < CheckProvider.maxImages)
                                InkWell(
                                  onTap: () =>
                                      _pick(context, ImageSource.gallery),
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    width: 72,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    // Shrinks instead of overflowing the fixed 72px tile at large font scales.
                                    child: const FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.add_photo_alternate_outlined,
                                          ),
                                          Text(
                                            S.addSide,
                                            style: TextStyle(fontSize: 12),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: pad.left),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 16),
                          AppCard(
                            color: AppColors.surface,
                            child: const Text(
                              '💡 ${S.tip}',
                              style: TextStyle(fontSize: 17),
                            ),
                          ),
                          if (p.state == CheckState.error) ...[
                            AppCard(
                              color: AppColors.problemBg,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '❗ ${S.errorTitle}',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.problem,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    p.error ?? '',
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          BigButton(
                            icon: p.state == CheckState.error
                                ? Icons.refresh
                                : Icons.auto_awesome,
                            label: p.state == CheckState.error
                                ? AppStrings.retry
                                : S.run,
                            onPressed: p.images.isEmpty || loading
                                ? null
                                : () => _run(context),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (loading)
              _PipelineOverlay(image: p.images.isEmpty ? null : p.images.first),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// WIDGETS
// ═══════════════════════════════════════════════════════════════════════════

/// Purely visual 5-step progress while Gemini + rules run.
class _PipelineOverlay extends StatefulWidget {
  const _PipelineOverlay({this.image});
  final Uint8List? image;
  @override
  State<_PipelineOverlay> createState() => _PipelineOverlayState();
}

class _PipelineOverlayState extends State<_PipelineOverlay> {
  int _step = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Real work is one Gemini call (~3-10 s); steps just advance on a timer and stall on the last.
    _timer = Timer.periodic(const Duration(milliseconds: 1400), (_) {
      if (_step < S.steps.length - 1) setState(() => _step++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = (MediaQuery.sizeOf(context).width - 48).clamp(0.0, 320.0);
    final allDone = _step >= S.steps.length;
    return Positioned.fill(
      child: PopScope(
        canPop: false,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
          // Opaque to hits so nothing behind is tappable while loading.
          child: ColoredBox(
            color: AppColors.ink.withValues(alpha: 0.45),
            child: Center(
              child: Container(
                width: w,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.ink.withValues(alpha: 0.18),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  clipBehavior:
                      Clip.none, // let the active tile's 5px pulse glow show
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.image != null)
                        Container(
                          height: 96,
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: AppColors.bg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ScanLine(
                            child: SizedBox.expand(
                              child: Image.memory(
                                widget.image!,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),
                      Row(
                        children: [
                          const Icon(
                            Icons.memory,
                            color: AppColors.accent,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              S.pipelineTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: allDone
                                  ? const Color(0xFFECFDF5)
                                  : const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: allDone
                                    ? const Color(0xFFA7F3D0)
                                    : const Color(0xFFBFDBFE),
                              ),
                            ),
                            child: Text(
                              S.pipelineCount(_step, S.steps.length),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: allDone
                                    ? const Color(0xFF047857)
                                    : const Color(0xFF1D4ED8),
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        label: allDone
                            ? S.pipelineCount(_step, S.steps.length)
                            : '${S.steps[_step].$1}, step ${_step + 1} of ${S.steps.length}',
                        child: ExcludeSemantics(
                          child: Column(
                            children: [
                              for (final (i, t) in S.steps.indexed)
                                Padding(
                                  padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                                  child: _StepTile(
                                    title: t.$1,
                                    sub: t.$2,
                                    style: _stepStyles[i],
                                    state: i < _step
                                        ? _StepState.done
                                        : i == _step
                                        ? _StepState.current
                                        : _StepState.pending,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _StepState { done, current, pending }

const _stepStyles = <(IconData, List<Color>)>[
  (Icons.document_scanner, [Color(0xFF2563EB), Color(0xFF60A5FA)]),
  (Icons.auto_awesome, [Color(0xFF6366F1), AppColors.accent]),
  (Icons.gavel, [AppColors.cta, Color(0xFFF97316)]),
  (Icons.compare_arrows, [Color(0xFFF97316), Color(0xFFEF4444)]),
  (Icons.verified, [Color(0xFF34D399), AppColors.ok]),
];

class _StepTile extends StatefulWidget {
  const _StepTile({
    required this.title,
    required this.sub,
    required this.style,
    required this.state,
  });
  final String title, sub;
  final (IconData, List<Color>) style;
  final _StepState state;

  @override
  State<_StepTile> createState() => _StepTileState();
}

class _StepTileState extends State<_StepTile>
    with SingleTickerProviderStateMixin {
  // 1.6s loop 0 -> 1 -> 0 == the reference's 0%/50%/100% agentPulse keyframes.
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  late final _curve = CurvedAnimation(parent: _pulse, curve: Curves.easeInOut);

  bool get _active => widget.state == _StepState.current;

  @override
  void didUpdateWidget(_StepTile old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    final run = _active && !MediaQuery.disableAnimationsOf(context);
    if (run && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!run && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final done = widget.state == _StepState.done;
    final cur = _active;
    final style = widget.style;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: widget.state == _StepState.pending ? 0.75 : 1,
      child: AnimatedBuilder(
        animation: _curve,
        // Plain Container: an AnimatedContainer here re-tweens every pulse frame and leaves stale tints when the step moves on.
        builder: (context, child) => Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: cur
                ? null
                : done
                ? const Color(0xFFECFDF5).withValues(alpha: 0.6)
                : const Color(0xFFF8FAFC).withValues(alpha: 0.5),
            gradient: cur
                ? LinearGradient(
                    colors: [
                      // Opaque (90% tint pre-blended on white): Flutter paints BoxShadow under the box, so see-through bg turns the pulse dark.
                      const Color(0xFFF1F7FF),
                      const Color(0xFFFFF8EF),
                    ],
                  )
                : null,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: cur
                  ? const Color(0xFF3B82F6)
                  : done
                  ? const Color(0xFFA7F3D0)
                  : const Color(0xFFF1F5F9),
            ),
            boxShadow: cur
                ? [
                    BoxShadow(
                      color: Color.lerp(
                        const Color(0xFF2563EB).withValues(alpha: 0.22),
                        const Color(0xFFF97316).withValues(alpha: 0.14),
                        _curve.value,
                      )!,
                      spreadRadius: 5 * _curve.value,
                    ),
                  ]
                : null,
          ),
          child: child,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: style.$2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Icon(style.$1, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  Text(
                    widget.sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (done)
              const DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF10B981),
                ),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: Icon(Icons.check, size: 12, color: Colors.white),
                ),
              )
            else if (cur)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  child: Text(
                    S.running,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              )
            else
              const SizedBox(
                width: 20,
                height: 20,
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFFCBD5E1),
                    ),
                    child: SizedBox(width: 8, height: 8),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// PREVIEWS (flutter widget-preview start)
// ═══════════════════════════════════════════════════════════════════════════

/// Live overlay: steps advance on the real 1.4 s timer and stall on step 5.
@AppPreview(name: 'Pipeline overlay (live)', size: Size(400, 720))
Widget pipelineOverlayPreview() => const Stack(children: [_PipelineOverlay()]);

/// Static: one tile per state, to check colours and the active pulse.
@AppPreview(name: 'Step tile states', size: Size(360, 260))
Widget stepTilesPreview() => Padding(
  padding: const EdgeInsets.all(16),
  child: Column(
    spacing: 8,
    children: [
      for (final (i, st) in _StepState.values.indexed)
        _StepTile(
          title: S.steps[i].$1,
          sub: S.steps[i].$2,
          style: _stepStyles[i],
          state: st,
        ),
    ],
  ),
);
