import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vidurai/features/analysis/data/rules_engine.dart';

List<Map<String, dynamic>> _sample(String f) =>
    (jsonDecode(File('assets/samples/$f.json').readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();

void main() {
  final engine = RulesEngine(
    jsonDecode(File('assets/rules.json').readAsStringSync()),
  );
  bool has(Map r, String list, bool Function(Map) t) =>
      (r[list] as List).any((x) => t(x as Map));

  test('oats: careful, net quantity conflict, no-added-sugar contradicted', () {
    final r = engine.evaluate(_sample('oats'));
    expect(r['verdict'], 'careful');
    expect(
      has(
        r,
        'issues',
        (i) => i['type'] == 'conflict' && i['title'].contains('Net quantity'),
      ),
      isTrue,
    );
    expect(
      has(
        r,
        'claims',
        (c) => c['text'] == 'No added sugar' && c['tag'] == 'contradicted',
      ),
      isTrue,
    );
    expect(
      has(
        r,
        'facts',
        (f) => f['key'] == 'unit_price' && f['value'] == '₹53.80',
      ),
      isTrue,
    );
  });

  test('power bank: problem, BIS safety issue, battery maths flagged', () {
    final r = engine.evaluate(_sample('powerbank'));
    expect(r['verdict'], 'problem');
    expect(has(r, 'safety', (s) => s['title'].contains('BIS')), isTrue);
    expect(
      has(
        r,
        'issues',
        (i) => i['type'] == 'inconsistent' && i['detail'].contains('13,000'),
      ),
      isTrue,
    );
  });

  test('sunscreen: ok', () {
    final r = engine.evaluate(_sample('sunscreen'));
    expect(r['verdict'], 'ok');
    expect(r['score'], greaterThanOrEqualTo(75));
  });

  test('missing net quantity cites Rule 6', () {
    final e = _sample('sunscreen').first;
    (e['fields'] as Map)['net_qty_value'] = null;
    final r = engine.evaluate([e]);
    expect(
      has(
        r,
        'issues',
        (i) => i['type'] == 'missing' && i['citation'].contains('Rule 6'),
      ),
      isTrue,
    );
  });
}
