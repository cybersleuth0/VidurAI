import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/app_routes.dart';
import '../../core/app_strings.dart';
import '../../core/app_theme.dart';
import '../../core/widgets.dart';
import 'check_provider.dart';

// ═══════════════════════════════════════════════════════════════════════════
// SCREEN
// ═══════════════════════════════════════════════════════════════════════════

class AddSourcesScreen extends StatelessWidget {
  const AddSourcesScreen({super.key});

  Future<void> _pick(BuildContext context, ImageSource src) async {
    final p = context.read<CheckProvider>();
    try {
      final f = await ImagePicker().pickImage(
        source: src,
        maxWidth: 1024,
        imageQuality: 85,
      );
      if (f != null) p.setImage(await f.readAsBytes());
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
    return PopScope(
      canPop: !loading,
      child: Scaffold(
        body: Stack(
          children: [
            GlowBackground(
              child: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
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
                      onPressed: () => _pick(context, ImageSource.gallery),
                    ),
                    const SizedBox(height: 16),
                    if (p.image != null)
                      Container(
                        height: 220,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.memory(p.image!, fit: BoxFit.contain),
                      ),
                    const SizedBox(height: 16),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        minimumSize: const Size(0, 52),
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      segments: const [
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.inventory_2_outlined),
                          label: Text(S.packPhoto),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.phone_android),
                          label: Text(S.screenshot),
                        ),
                      ],
                      selected: {p.isListing},
                      onSelectionChanged: (s) => p.setListing(s.first),
                    ),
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
                      onPressed: p.image == null || loading
                          ? null
                          : () => _run(context),
                    ),
                  ],
                ),
              ),
            ),
            if (loading) const _PipelineOverlay(),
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
  const _PipelineOverlay();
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
    return Positioned.fill(
      child: Container(
        color: AppColors.bg.withValues(alpha: 0.96),
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              margin: const EdgeInsets.only(bottom: 20),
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
            ),
            for (final (i, t) in S.steps.indexed)
              AnimatedOpacity(
                duration: const Duration(milliseconds: 300),
                opacity: i <= _step ? 1 : 0.35,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < _step ? AppColors.ok : null,
                          border: Border.all(
                            color: i < _step
                                ? AppColors.ok
                                : (i == _step
                                      ? AppColors.accent
                                      : AppColors.border),
                            width: 2,
                          ),
                        ),
                        child: i < _step
                            ? const Icon(
                                Icons.check,
                                size: 18,
                                color: Colors.white,
                              )
                            : i == _step
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 14),
                      Text(
                        t,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
