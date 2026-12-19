import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vidurai/features/analysis/data/gemini_service.dart';
import 'package:vidurai/features/analysis/data/product_repository.dart';
import 'package:vidurai/features/analysis/data/research_service.dart';
import 'package:vidurai/features/analysis/data/text_check_service.dart';

class _NoText implements TextCheckService {
  @override
  Future<int> countTextChars(Uint8List bytes) async => 0;
}

class _Text implements TextCheckService {
  @override
  Future<int> countTextChars(Uint8List bytes) async => 100;
}

class _GeminiMustNotRun implements GeminiService {
  @override
  dynamic noSuchMethod(Invocation i) => fail('Gemini was called');
}

class _LabelGemini implements GeminiService {
  final labels = <String>[];
  @override
  Future<Map<String, dynamic>> extract(
    Uint8List bytes, {
    required String sourceLabel,
    required String sourceType,
  }) async {
    labels.add(sourceLabel);
    final list =
        jsonDecode(File('assets/samples/oats.json').readAsStringSync()) as List;
    return {
      ...Map<String, dynamic>.from(list.first as Map),
      'source_label': sourceLabel,
    };
  }

  String? pageText;
  bool nullMrp = false;
  @override
  Future<Map<String, dynamic>> extractText(
    String text, {
    required String sourceLabel,
    required String sourceType,
  }) async {
    pageText = text;
    final e = await extract(
      Uint8List(0),
      sourceLabel: sourceLabel,
      sourceType: sourceType,
    );
    if (nullMrp) (e['fields'] as Map)['mrp'] = null;
    return e;
  }

  @override
  dynamic noSuchMethod(Invocation i) => fail('unexpected call');
}

/// Research that finds nothing (label-only report).
class _NoResearch implements ResearchService {
  @override
  Future<Map<String, dynamic>> research({required String query}) async =>
      throw Exception('offline');
}

/// Web says a different MRP and reports a recall.
class _WebResearch implements ResearchService {
  String? query;
  @override
  Future<Map<String, dynamic>> research({required String query}) async {
    this.query = query;
    return {
      'name': 'Oats',
      'source_label': 'Web: example.com',
      'source_type': 'web',
      'fields': {'mrp': 999},
      'nutrition_per_100': {},
      'ingredients': [],
      'allergens': [],
      'claims': [],
      'warnings': [],
      'alerts': [
        {
          'title': 'Recalled',
          'detail': 'Batch recalled',
          'uri': 'https://x.in',
        },
      ],
      'sources': [
        {'title': 'example.com', 'uri': 'https://example.com/p'},
      ],
      'searchQueries': ['oats'],
    };
  }
}

class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final b = File(key).readAsBytesSync();
    return ByteData.sublistView(b);
  }
}

void main() {
  test('loadSample(oats) -> careful, 55', () async {
    final r = await ProductRepository(bundle: _FileBundle()).loadSample('oats');
    expect(r.verdict, 'careful');
    expect(r.score, 55);
  });

  test('checkImages with pack labels names sources Pack photo N', () async {
    final g = _LabelGemini();
    await ProductRepository(
      gemini: g,
      bundle: _FileBundle(),
      textCheck: _Text(),
      research: _NoResearch(),
      webResearch: true,
    ).checkImages(
      [Uint8List(4), Uint8List(4)],
      labelPrefix: 'Pack photo',
      sourceType: 'pack',
    );
    expect(g.labels, ['Pack photo 1', 'Pack photo 2']);
  });

  test('no label text -> NoLabelTextException, Gemini never called', () async {
    final repo = ProductRepository(
      gemini: _GeminiMustNotRun(),
      textCheck: _NoText(),
    );
    final bytes = Uint8List(4);
    expect(
      repo.checkImage(bytes, sourceLabel: 'x', sourceType: 'pack'),
      throwsA(isA<NoLabelTextException>()),
    );
    expect(repo.checkImages([bytes]), throwsA(isA<NoLabelTextException>()));
  });

  test(
    'web research adds a source, a recall issue and flags an MRP conflict',
    () async {
      final w = _WebResearch();
      final r = await ProductRepository(
        gemini: _LabelGemini(),
        bundle: _FileBundle(),
        textCheck: _Text(),
        research: w,
        webResearch: true,
      ).checkImage(Uint8List(4), sourceLabel: 'Pack photo', sourceType: 'pack');
      expect(w.query, isNotEmpty);
      expect(r.sourceLabels, contains('Web: example.com'));
      expect(r.issues.first.type, 'recall');
      expect(r.issues.any((i) => i.type == 'conflict'), isTrue);
      expect(r.webSources.single['uri'], 'https://example.com/p');
      expect(r.searchQueries, ['oats']);
    },
  );

  test('failed research still returns the label-only report', () async {
    final r = await ProductRepository(
      gemini: _LabelGemini(),
      bundle: _FileBundle(),
      textCheck: _Text(),
      research: _NoResearch(),
      webResearch: true,
    ).checkImage(Uint8List(4), sourceLabel: 'Pack photo', sourceType: 'pack');
    expect(r.webSources, isEmpty);
  });

  test('research disabled -> checkLink LinkUnreadableException', () {
    expect(
      ProductRepository(research: _WebResearch()).checkLink('https://x.in/p'),
      throwsA(isA<LinkUnreadableException>()),
    );
  });

  test('link with no usable query -> LinkUnreadableException', () {
    expect(
      ProductRepository(
        research: _NoResearch(),
        webResearch: true,
      ).checkLink('hello'),
      throwsA(isA<LinkUnreadableException>()),
    );
  });

  test('page text -> extraction with _text_chars, no ML Kit gate', () async {
    final g = _LabelGemini();
    final repo = ProductRepository(gemini: g, textCheck: _NoText());
    final e = await repo.extractPageText(
      'Oats 1 kg ₹180',
      sourceLabel: 'Page read 1',
      sourceType: 'listing',
    );
    expect(g.pageText, 'Oats 1 kg ₹180');
    expect(e['_text_chars'], 14);
    expect(e['source_label'], 'Page read 1');
  });

  test(
    'page text: null mrp filled from price bar; existing mrp kept',
    () async {
      const t = 'Noodles\n₹67.5/100 g\n₹1,150.50\nInclusive of all taxes';
      final g = _LabelGemini()..nullMrp = true;
      final repo = ProductRepository(gemini: g, textCheck: _NoText());
      final e = await repo.extractPageText(
        t,
        sourceLabel: 'x',
        sourceType: 'l',
      );
      expect((e['fields'] as Map)['mrp'], 1150.5);
      expect((e['fields'] as Map)['unit_sale_price'], '₹67.5/100 g');
      g.nullMrp = false;
      final k = await repo.extractPageText(
        t,
        sourceLabel: 'x',
        sourceType: 'l',
      );
      expect((k['fields'] as Map)['mrp'], isNot(1150.5));
      expect((k['fields'] as Map)['mrp'], isNotNull);
    },
  );
}
