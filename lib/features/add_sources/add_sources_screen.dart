import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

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

class AddSourcesScreen extends StatefulWidget {
  const AddSourcesScreen({super.key});
  @override
  State<AddSourcesScreen> createState() => _AddSourcesScreenState();
}

class _AddSourcesScreenState extends State<AddSourcesScreen> {
  final _link = TextEditingController();

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _runLink(BuildContext context) async {
    final text = _link.text.trim();
    if (text.isEmpty) return;
    FocusScope.of(context).unfocus();
    final p = context.read<CheckProvider>();
    await p.runSharedLink(text);
    if (!context.mounted) return;
    if (p.state == CheckState.done) {
      Navigator.pushNamed(context, AppRoutes.report);
    } else if (p.state == CheckState.idle && p.error != null) {
      _snack(context, p.error!, AppColors.problem);
    }
  }

  void _snack(BuildContext context, String msg, Color color) {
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
                    TextField(
                      controller: _link,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.go,
                      onSubmitted: loading ? null : (_) => _runLink(context),
                      decoration: InputDecoration(
                        labelText: S.pasteLink,
                        hintText: S.pasteHint,
                        prefixIcon: const Icon(Icons.link),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    BigButton(
                      icon: Icons.travel_explore,
                      label: S.checkLink,
                      filled: false,
                      onPressed: loading ? null : () => _runLink(context),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      S.multiTip,
                      style: TextStyle(fontSize: 15, color: AppColors.muted),
                    ),
                    const SizedBox(height: 16),
                    if (p.images.isNotEmpty) ...[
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
                      SizedBox(
                        height: 72,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final (i, b) in p.images.indexed)
                              _Thumb(
                                bytes: b,
                                onRemove: () => p.removeImage(i),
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
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.add_photo_alternate_outlined),
                                      Text(
                                        S.addSide,
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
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
                      onPressed: p.images.isEmpty || loading
                          ? null
                          : () => _run(context),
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

class _Thumb extends StatelessWidget {
  const _Thumb({required this.bytes, required this.onRemove});
  final Uint8List bytes;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Container(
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
        Image.memory(bytes, fit: BoxFit.cover),
        Positioned(
          top: 0,
          right: 0,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              padding: const EdgeInsets.all(4),
              color: AppColors.ink.withValues(alpha: 0.6),
              child: const Icon(Icons.close, size: 16, color: Colors.white),
            ),
          ),
        ),
      ],
    ),
  );
}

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
                padding: const EdgeInsets.all(20),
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.image != null)
                      Container(
                        height: 110,
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 16),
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
                    for (final (i, t) in S.steps.indexed)
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 300),
                        opacity: i <= _step ? 1 : 0.35,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Container(
                                width: 22,
                                height: 22,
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
                                        size: 13,
                                        color: Colors.white,
                                      )
                                    : i == _step
                                    ? const SizedBox(
                                        width: 10,
                                        height: 10,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                t,
                                style: const TextStyle(
                                  fontSize: 15,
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
            ),
          ),
        ),
      ),
    );
  }
}
