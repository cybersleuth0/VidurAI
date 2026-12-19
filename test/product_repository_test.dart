import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vidurai/features/analysis/data/product_repository.dart';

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
}
