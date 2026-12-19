import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../analysis/data/app_error.dart';
import '../analysis/data/product_repository.dart';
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
        await _onCapture(call.arguments as Uint8List);
      case 'onCheckNow':
        await _verdict();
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

  static Future<void> _onCapture(Uint8List bytes) async {
    if (_busy) return;
    _busy = true;
    try {
      final e = await ProductRepository().extractImage(
        bytes,
        sourceLabel: 'Screen capture ${_captures.length + 1}',
        sourceType: 'listing',
      );
      _captures.add(e);
      final missing = missingKeyFacts(_captures);
      if (missing.isEmpty || _captures.length >= _max) {
        await _verdict();
      } else {
        final chars = e['_text_chars'] as int? ?? 0;
        final nulls = (e['fields'] as Map).values.where((v) => v == null).length;
        final low = chars < 150 || nulls > (e['fields'] as Map).length * 0.8;
        await _ch.invokeMethod('showGuide', {
          'step': _captures.length,
          'readItems': readItems(_captures),
          'ask': guideHint(missing, low),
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
        'reasons': r.issues.map((i) => i.title).take(2).toList(),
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
