import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/product_report.dart';
import 'gemini_service.dart';
import 'rules_engine.dart';
import 'text_check_service.dart';

export 'text_check_service.dart' show NoLabelTextException;

/// First http(s) URL in shared text (Amazon: "name + amzn.in/..", Flipkart: "dl.flipkart.com/.."), or null.
String? firstUrl(String text) =>
    RegExp(r'https?://[^\s]+').firstMatch(text)?.group(0);

/// Single entry point for data: Gemini extraction, rules.json, bundled samples.
class ProductRepository {
  ProductRepository({
    GeminiService? gemini,
    AssetBundle? bundle,
    TextCheckService? textCheck,
  }) : _gemini = gemini ?? const GeminiService(),
       _textCheck = textCheck ?? const TextCheckService(),
       _bundle = bundle ?? rootBundle;

  final GeminiService _gemini;
  final TextCheckService _textCheck;
  final AssetBundle _bundle;
  RulesEngine? _engine;

  Future<RulesEngine> _rulesEngine() async => _engine ??= RulesEngine(
    jsonDecode(await _bundle.loadString('assets/rules.json'))
        as Map<String, dynamic>,
  );

  /// Throws [NoLabelTextException] when the image has (almost) no text. A plugin failure is
  /// logged and skipped so the pre-check never blocks the demo.
  Future<void> _requireText(Uint8List bytes) async {
    if (!await _hasText(bytes)) throw const NoLabelTextException();
  }

  Future<bool> _hasText(Uint8List bytes) async {
    try {
      // shortcut: 15-char threshold tuned by eye, tune on real demo photos
      return await _textCheck.countTextChars(bytes) >= 15;
    } catch (e) {
      debugPrint('text pre-check failed, continuing: $e');
      return true;
    }
  }

  /// Photo -> Gemini -> rules engine -> report.
  Future<ProductReport> checkImage(
    Uint8List bytes, {
    required String sourceLabel,
    required String sourceType,
  }) async {
    await _requireText(bytes);
    final extraction = await _gemini.extract(
      bytes,
      sourceLabel: sourceLabel,
      sourceType: sourceType,
    );
    final engine = await _rulesEngine();
    return ProductReport.fromJson(engine.evaluate([extraction]));
  }

  /// Several images (screenshots by default, or pack photos) -> one extraction each -> ONE merged report.
  Future<ProductReport> checkImages(
    List<Uint8List> images, {
    String labelPrefix = 'Screenshot',
    String sourceType = 'listing',
  }) async {
    // Logo-only front photos still go to Gemini (it reads the brand); block only if no photo has text.
    var anyText = false;
    for (final bytes in images) {
      if (anyText = await _hasText(bytes)) break;
    }
    if (!anyText) throw const NoLabelTextException();
    final extractions = await Future.wait([
      for (final (i, bytes) in images.indexed)
        _gemini.extract(
          bytes,
          sourceLabel: '$labelPrefix ${i + 1}',
          sourceType: sourceType,
        ),
    ]);
    final engine = await _rulesEngine();
    return ProductReport.fromJson(engine.evaluate(extractions));
  }

  /// Shared product link -> Gemini URL context -> report.
  /// Throws [LinkUnreadableException] when the page could not be read into real data.
  Future<ProductReport> checkLink(String url) async {
    final host = Uri.tryParse(url)?.host ?? '';
    final label = host.contains('amazon') || host.contains('amzn')
        ? 'Amazon link'
        : host.contains('flipkart') || host.contains('fkrt')
        ? 'Flipkart link'
        : 'Shared link';
    final e = await _gemini.extractFromUrl(url, sourceLabel: label);
    final f = e['fields'] as Map;
    final hasName = (e['name'] as String?)?.trim().isNotEmpty ?? false;
    final hasFact =
        f['mrp'] != null ||
        f['net_qty_value'] != null ||
        f['manufacturer'] != null;
    if (!hasName && !hasFact) throw const LinkUnreadableException();
    final engine = await _rulesEngine();
    return ProductReport.fromJson(engine.evaluate([e]));
  }

  /// Bundled demo sample (no AI): asset array -> rules engine -> report.
  Future<ProductReport> loadSample(String name) async {
    final list =
        jsonDecode(await _bundle.loadString('assets/samples/$name.json'))
            as List;
    final engine = await _rulesEngine();
    return ProductReport.fromJson(
      engine.evaluate(
        list.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      ),
    );
  }
}
