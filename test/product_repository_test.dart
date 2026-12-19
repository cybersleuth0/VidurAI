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

class _GeminiMustNotRun implements GeminiService {
  @override
  dynamic noSuchMethod(Invocation i) => fail('Gemini was called');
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
