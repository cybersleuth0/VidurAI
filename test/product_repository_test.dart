import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vidurai/features/analysis/data/gemini_service.dart';
import 'package:vidurai/features/analysis/data/product_repository.dart';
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

  @override
  dynamic noSuchMethod(Invocation i) => fail('unexpected call');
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
}
