import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../features/analysis/models/product_report.dart';
import 'gemini_service.dart';
import 'research_service.dart';
import '../features/analysis/data/rules_engine.dart';
import '../features/analysis/data/text_check_service.dart';

export '../features/analysis/data/text_check_service.dart' show NoLabelTextException;

/// First http(s) URL in shared text (Amazon: "name + amzn.in/..", Flipkart: "dl.flipkart.com/.."), or null.
String? firstUrl(String text) =>
    RegExp(r'https?://[^\s]+').firstMatch(text)?.group(0);

// shortcut: Google Search grounding needs paid tier; flip to true after Blaze billing.
const webResearchEnabled = false;

/// Single entry point for data: Gemini extraction, rules.json, bundled samples.
class ProductRepository {
  ProductRepository({
    GeminiService? gemini,
    AssetBundle? bundle,
    TextCheckService? textCheck,
    ResearchService? research,
    bool? webResearch,
  }) : _webResearch = webResearch ?? webResearchEnabled,
       _research = research ?? const ResearchService(),
       _gemini = gemini ?? const GeminiService(),
       _textCheck = textCheck ?? const TextCheckService(),
       _bundle = bundle ?? rootBundle;

  final GeminiService _gemini;
  final TextCheckService _textCheck;
  final ResearchService _research;
  final bool _webResearch;
  final AssetBundle _bundle;
  RulesEngine? _engine;

  Future<RulesEngine> _rulesEngine() async => _engine ??= RulesEngine(
    jsonDecode(await _bundle.loadString('assets/rules.json'))
        as Map<String, dynamic>,
  );

  /// ML Kit char count; a plugin failure counts as plenty so it never blocks.
  Future<int> _chars(Uint8List bytes) async {
    try {
      return await _textCheck.countTextChars(bytes);
    } catch (e) {
      debugPrint('text pre-check failed, continuing: $e');
      return 1 << 20;
    }
  }

  // shortcut: 15-char threshold tuned by eye, tune on real demo photos
  Future<bool> _hasText(Uint8List bytes) async => await _chars(bytes) >= 15;

  /// ML Kit text gate + Gemini extraction (no rules). Adds `_text_chars` (ML Kit count) for the bubble guide.
  Future<Map<String, dynamic>> extractImage(
    Uint8List bytes, {
    required String sourceLabel,
    required String sourceType,
  }) async {
    final chars = await _chars(bytes);
    if (chars < 15) throw const NoLabelTextException();
    final e = await _gemini.extract(
      bytes,
      sourceLabel: sourceLabel,
      sourceType: sourceType,
    );
    return {...e, '_text_chars': chars};
  }

  /// Page text (accessibility read) -> Gemini extraction. `_text_chars` = text length, for the bubble guide.
  Future<Map<String, dynamic>> extractPageText(
    String text, {
    required String sourceLabel,
    required String sourceType,
  }) async {
    final e = await _gemini.extractText(
      text,
      sourceLabel: sourceLabel,
      sourceType: sourceType,
    );
    final fields = Map<String, dynamic>.from((e['fields'] as Map?) ?? {});
    bool blank(Object? v) =>
        v == null ||
        '$v'.trim().isEmpty ||
        '$v' == 'null'; // Gemini sometimes sends "" or "null"
    if (blank(fields['mrp'])) {
      // shortcut: Blinkit price bar shows MRP when no discount; a discounted bar may differ, revisit if MRP rows appear
      final m = RegExp(
        r'₹\s?([\d,]+(?:\.\d+)?)\s*\n\s*Inclusive of all taxes',
        caseSensitive: false,
      ).firstMatch(text);
      if (m != null) fields['mrp'] = num.parse(m[1]!.replaceAll(',', ''));
    }
    // Blinkit prints unit price as "₹67.5/100 g"; the lite model often skips it
    if (blank(fields['unit_sale_price'])) {
      fields['unit_sale_price'] = RegExp(
        r'₹\s?[\d.,]+\s?\/\s?\d*\s?(?:g|kg|ml|l|pc|piece)\b',
        caseSensitive: false,
      ).firstMatch(text)?[0];
    }
    return {...e, 'fields': fields, '_text_chars': text.length};
  }

  /// Rules (+ web research when enabled) over extractions -> report.
  Future<ProductReport> evaluate(List<Map<String, dynamic>> extractions) =>
      _evaluateWithWeb(extractions);

  /// Photo -> Gemini -> rules engine -> report.
  Future<ProductReport> checkImage(
    Uint8List bytes, {
    required String sourceLabel,
    required String sourceType,
  }) async => evaluate([
    await extractImage(bytes, sourceLabel: sourceLabel, sourceType: sourceType),
  ]);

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
    return _evaluateWithWeb(extractions);
  }

  /// Label extractions + web research on the same product -> ONE report. Research failure never breaks the label report.
  Future<ProductReport> _evaluateWithWeb(
    List<Map<String, dynamic>> labels,
  ) async {
    final engine = await _rulesEngine();
    Map<String, dynamic>? web;
    try {
      // shortcut: query comes from the first extraction that has a name; multi-product mixes are not handled.
      final query = labels
          .map(queryFromExtraction)
          .firstWhere((q) => q.isNotEmpty, orElse: () => '');
      if (_webResearch && query.isNotEmpty) {
        final r = await _research.research(query: query);
        if (researchFoundProduct(r)) web = r;
      }
    } catch (e) {
      debugPrint('research failed, label-only report: $e');
    }
    return _report(engine, labels, web);
  }

  /// Rules engine over label sources (+ web as one extra source); web alerts and sources ride along on the report.
  ProductReport _report(
    RulesEngine engine,
    List<Map<String, dynamic>> labels,
    Map<String, dynamic>? web,
  ) {
    final json = engine.evaluate([...labels, ?web]);
    if (web != null) {
      final site = web['source_label'] as String;
      json['issues'] = [
        for (final a in (web['alerts'] as List).cast<Map>())
          {
            'type': 'recall',
            'severity': 'high',
            'title': a['title'],
            'detail': a['detail'],
            'citation': a['uri'],
            'sources': [site],
          },
        ...json['issues'] as List,
      ];
      json['web_sources'] = web['sources'];
      json['search_queries'] = web['searchQueries'];
    }
    return ProductReport.fromJson(json);
  }

  /// Shared product text/link -> web research (Google Search grounding) -> report from the web source only.
  /// Throws [LinkUnreadableException] when no product query can be made or nothing is found.
  Future<ProductReport> checkLink(String shared) async {
    if (!_webResearch) throw const LinkUnreadableException();
    var query = productQueryFromShare(shared);
    final url = firstUrl(shared);
    if (query == null && url != null && isShortLink(url)) {
      final full = await resolveShortLink(url);
      if (full != null) query = productQueryFromShare(full);
    }
    if (query == null) throw const LinkUnreadableException();
    final web = await _research.research(query: query);
    if (!researchFoundProduct(web)) throw const LinkUnreadableException();
    return _report(await _rulesEngine(), [], web);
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
