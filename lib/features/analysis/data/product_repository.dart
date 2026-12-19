import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/product_report.dart';
import 'gemini_service.dart';
import 'rules_engine.dart';

/// First http(s) URL in shared text (Amazon: "name + amzn.in/..", Flipkart: "dl.flipkart.com/.."), or null.
String? firstUrl(String text) =>
    RegExp(r'https?://[^\s]+').firstMatch(text)?.group(0);

/// Single entry point for data: Gemini extraction, rules.json, bundled samples.
class ProductRepository {
  ProductRepository({GeminiService? gemini, AssetBundle? bundle})
    : _gemini = gemini ?? const GeminiService(),
      _bundle = bundle ?? rootBundle;

  final GeminiService _gemini;
  final AssetBundle _bundle;
  RulesEngine? _engine;

  Future<RulesEngine> _rulesEngine() async => _engine ??= RulesEngine(
    jsonDecode(await _bundle.loadString('assets/rules.json'))
        as Map<String, dynamic>,
  );

  /// Photo -> Gemini -> rules engine -> report.
  Future<ProductReport> checkImage(
    Uint8List bytes, {
    required String sourceLabel,
    required String sourceType,
  }) async {
    final extraction = await _gemini.extract(
      bytes,
      sourceLabel: sourceLabel,
      sourceType: sourceType,
    );
    final engine = await _rulesEngine();
    return ProductReport.fromJson(engine.evaluate([extraction]));
  }

  /// Shared screenshots (1-3) -> one extraction each -> ONE merged multi-source report.
  Future<ProductReport> checkImages(List<Uint8List> images) async {
    final extractions = await Future.wait([
      for (final (i, bytes) in images.indexed)
        _gemini.extract(
          bytes,
          sourceLabel: 'Screenshot ${i + 1}',
          sourceType: 'listing',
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
