import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/app_strings.dart';
import '../../core/string_x.dart';
import '../../repository/app_error.dart';
import '../../repository/product_repository.dart';
import 'guide.dart';

// ═══════════════════════════════════════════════════════════════════════════
// SERVICE — talks to the native floating bubble (Android only)
// ═══════════════════════════════════════════════════════════════════════════

class OverlayService {
  OverlayService._();
  static const _ch = MethodChannel('vidurai/overlay');
  static bool _busy = false;

  static final _captures = <Map<String, dynamic>>[];
  static const _max = 4;

  /// Call once at app start so captures work while the app is in the background.
  static void init() => _ch.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'onCapture':
        await _capture(
          (repo) => repo.extractImage(
            call.arguments as Uint8List,
            sourceLabel: 'Screen capture ${_captures.length + 1}',
            sourceType: 'listing',
          ),
        );
      case 'onPageText':
        await _capture(
          (repo) => repo.extractPageText(
            call.arguments as String,
            sourceLabel: 'Page read ${_captures.length + 1}',
            sourceType: 'listing',
          ),
          pageText: call.arguments as String,
        );
      case 'onReset':
        _captures.clear();
    }
  });

  /// 'started' | 'cancelled' | 'needs_overlay' (user must allow, then tap again).
  static Future<String> start() async =>
      (await _ch.invokeMethod<String>('start')) ?? 'cancelled';

  static Future<void> stop() => _ch.invokeMethod('stop');

  static Future<bool> isRunning() async =>
      (await _ch.invokeMethod<bool>('isRunning')) ?? false;

  /// Accessibility service can read pages (Blinkit/Instamart); needs the user to enable it in settings.
  static Future<bool> isReaderOn() async =>
      (await _ch.invokeMethod<bool>('isReaderOn')) ?? false;

  static Future<void> openReaderSettings() =>
      _ch.invokeMethod('openReaderSettings');

  /// App info page, where "Allow restricted settings" lives on Android 13+.
  static Future<void> openAppInfo() => _ch.invokeMethod('openAppInfo');

  /// One session capture (screenshot or page text) -> guide or verdict.
  static Future<void> _capture(
    Future<Map<String, dynamic>> Function(ProductRepository) extract, {
    String? pageText,
  }) async {
    if (_busy) return;
    _busy = true;
    try {
      final e = await extract(ProductRepository());
      if (_captures.isNotEmpty &&
          !sameProduct(
            _captures.first['name'] as String?,
            e['name'] as String?,
          )) {
        _captures.clear(); // different product: fresh session
      }
      _captures.add(e);
      debugPrint(
        'VidurAI fields: ${e['fields']}',
      ); // debug: what each capture extracted
      final missing = missingKeyFacts(_captures);
      // A page read lists everything Blinkit has: report once the details sheet is open.
      final open = pageText == null ? null : collapsedSection(pageText);
      final sheetDone =
          pageText != null && isDetailsSheet(pageText) && open == null;
      if (missing.isEmpty || _captures.length >= _max || sheetDone) {
        await _verdict();
      } else {
        final chars = e['_text_chars'] as int? ?? 0;
        final nulls = (e['fields'] as Map).values
            .where((v) => v == null)
            .length;
        final low = chars < 150 || nulls > (e['fields'] as Map).length * 0.8;
        await _ch.invokeMethod('showGuide', {
          'step': _captures.length,
          'readItems': readItems(_captures),
          'ask': pageText == null
              ? guideHint(missing, low)
              : open != null
              ? G.askOpen(open)
              : G.askSpecs,
          'missing': missing.take(3).toList(),
        });
      }
    } catch (e, st) {
      await _error(e, st); // session kept: the user can retry or check now
    } finally {
      _busy = false;
    }
  }

  static Future<void> _verdict() async {
    if (_captures.isEmpty) return;
    try {
      final r = await ProductRepository().evaluate(List.of(_captures));
      await _ch.invokeMethod('showResult', {
        'verdict': r.verdict,
        'score': r.score,
        'reasons': r.issues
            .map((i) => i.title)
            .where((t) => t.isUsable)
            .take(2)
            .toList(),
      });
    } catch (e, st) {
      await _error(e, st);
    }
  }

  static Future<void> _error(Object e, StackTrace st) {
    debugPrint('Overlay check failed: $e');
    return _ch.invokeMethod('showResult', {
      'verdict': 'error',
      'score': 0,
      'reasons': [friendlyError(e, st)],
    });
  }
}
