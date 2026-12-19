/// Deterministic label checker. The AI only reads the label; every judgement
/// (missing, conflict, inconsistent, claims, score, verdict) is made here.
class RulesEngine {
  RulesEngine(this.rules);
  final Map<String, dynamic> rules;

  static const _unitBase = {
    'g': 1.0,
    'kg': 1000.0,
    'ml': 1.0,
    'l': 1000.0,
    'N': 1.0,
  };

  Map<String, dynamic> evaluate(List<Map<String, dynamic>> extractions) {
    final category =
        extractions
                .map((e) => e['category'])
                .firstWhere((c) => c != null, orElse: () => 'household')
            as String;
    final name =
        extractions
                .map((e) => e['name'])
                .firstWhere((n) => n != null, orElse: () => 'This product')
            as String;
    final imported = extractions.any((e) {
      final c = _get(e, 'fields.country_of_origin');
      return (c != null && !c.toString().toLowerCase().contains('india')) ||
          _get(e, 'fields.importer') != null;
    });

    final facts = <Map<String, dynamic>>[];
    final conflicts = <Map<String, dynamic>>[];
    final inconsistent = <Map<String, dynamic>>[];
    final missing = <Map<String, dynamic>>[];
    final safety = <Map<String, dynamic>>[];
    final firstNorm = <String, double>{}; // used for price maths
    final safetyMissing =
        <Map<String, dynamic>>[]; // rule violations that are also safety risks

    final listingOnly =
        extractions.isNotEmpty &&
        extractions.every((e) => e['source_type'] == 'listing');

    for (final r in (rules['rules'] as List).cast<Map<String, dynamic>>()) {
      if (!(r['applies_to'] as List).contains(category)) continue;
      if (r['when'] == 'imported' && !imported) continue;
      final key = r['key'] as String;
      final label = r['label'] as String;

      // One entry per source that printed this fact.
      final found = <({String source, String display, Object? norm})>[];
      for (final e in extractions) {
        final v = _read(e, r);
        if (v != null)
          found.add((
            source: e['source_label'] as String,
            display: v.display,
            norm: v.norm,
          ));
      }

      String? status = 'ok';
      String? value = found.isEmpty ? null : found.first.display;

      if (found.isEmpty) {
        if (r['required'] == false) continue;
        if (r['pack_only'] == true && listingOnly) {
          value = 'Check on the pack'; // printed on the pack, not in listings
        } else {
          status = 'missing';
          final issue = _issue(
            'missing',
            r['severity'],
            r['title_missing'],
            r['detail_missing'],
            r['citation'],
          );
          missing.add(issue);
          if (r['safety'] == true) {
            safetyMissing.add(issue);
            safety.add({
              'title': r['title_missing'],
              'detail': r['detail_missing'],
            });
          }
        }
      } else {
        if (found.first.norm is double)
          firstNorm[key] = found.first.norm as double;
        // Conflict: sources disagree after normalising units.
        final groups =
            <({Object? norm, String display, List<String> labels})>[];
        if (r['compare'] != null) {
          for (final f in found) {
            final i = groups.indexWhere((g) => _same(g.norm, f.norm));
            if (i >= 0) {
              groups[i].labels.add(f.source);
            } else {
              groups.add((
                norm: f.norm,
                display: f.display,
                labels: [f.source],
              ));
            }
          }
        }
        if (groups.length > 1) {
          status = 'conflict';
          value = groups.map((g) => g.display).join(' / ');
          final says = groups
              .map((g) => '${g.labels.join(' and ')} says ${g.display}')
              .join(', ');
          final hint = r['conflict_hint'] == null
              ? ''
              : ' ${r['conflict_hint']}';
          conflicts.add(
            _issue(
              'conflict',
              r['conflict_severity'] ?? 'medium',
              "$label doesn't match",
              '$says.$hint',
              r['citation'] ?? rules['misleading_citation'],
            ),
          );
        }
        // Format check (e.g. 14-digit FSSAI number, BIS R-number).
        if (r['format'] != null &&
            !RegExp(
              r['format'],
            ).hasMatch(found.first.display.replaceAll(RegExp(r'\s'), ''))) {
          status = 'inconsistent';
          inconsistent.add(
            _issue(
              'inconsistent',
              'medium',
              r['title_bad'],
              r['detail_bad'],
              r['citation'],
            ),
          );
          if (r['safety'] == true)
            safety.add({'title': r['title_bad'], 'detail': r['detail_bad']});
        }
      }

      facts.add({
        'key': key,
        'label': label,
        'value': value,
        'sources': found.map((f) => f.source).toList(),
        'status': status,
      });
    }

    void mark(String key, String status) {
      for (final f in facts) {
        if (f['key'] == key && f['status'] == 'ok') f['status'] = status;
      }
    }

    // Maths checks that need only one source.
    for (final e in extractions) {
      final mah = _num(_get(e, 'fields.capacity_mah'));
      final wh = _num(_get(e, 'fields.rated_energy_wh'));
      if (mah == null || wh == null || mah == 0) continue;
      final volts =
          _num(_get(e, 'fields.voltage_v')) ?? 3.7; // typical Li-ion cell
      final implied = wh * 1000 / volts;
      if ((implied - mah).abs() / mah > 0.10) {
        inconsistent.add(
          _issue(
            'inconsistent',
            'high',
            "Battery numbers don't add up",
            'Says ${_commas(mah)} mAh but its energy rating fits about ${_commas((implied / 100).round() * 100)} mAh.',
            rules['misleading_citation'],
          ),
        );
        mark('capacity_mah', 'inconsistent');
        mark('rated_energy_wh', 'inconsistent');
      }
    }
    final mrp = firstNorm['mrp'], sp = firstNorm['selling_price'];
    if (mrp != null && sp != null && sp > mrp) {
      inconsistent.add(
        _issue(
          'inconsistent',
          'high',
          'Selling price is above MRP',
          'Selling price ₹${_n(sp)} is higher than the printed MRP ₹${_n(mrp)}.',
          'Legal Metrology (Packaged Commodities) Rules 2011, Rule 6(1)(e)',
        ),
      );
      mark('mrp', 'inconsistent');
      mark('selling_price', 'inconsistent');
    }

    // Price per standard unit, so products compare fairly.
    final price = sp ?? mrp;
    final qty = _firstQty(extractions);
    final mahTotal = firstNorm['capacity_mah'];
    if (price != null) {
      String? l;
      double? v;
      if (category == 'electronics' && mahTotal != null) {
        l = 'Price per 1000 mAh';
        v = price / mahTotal * 1000;
      } else if (qty != null) {
        final per100 = qty.unit != 'N';
        l = per100 ? 'Price per 100 ${qty.unit}' : 'Price per item';
        v = price / qty.amount * (per100 ? 100 : 1);
      }
      if (l != null) {
        facts.add({
          'key': 'unit_price',
          'label': l,
          'value': '₹${v!.toStringAsFixed(2)}',
          'sources': ['calculated'],
          'status': 'ok',
        });
      }
    }

    // Claims.
    final nutr = <String, double>{};
    for (final e in extractions) {
      ((e['nutrition_per_100'] ?? {}) as Map).forEach((k, v) {
        if (v is num) nutr.putIfAbsent(k as String, () => v.toDouble());
      });
    }
    final ingredients = [
      for (final e in extractions)
        for (final i in (e['ingredients'] ?? []) as List)
          i.toString().toLowerCase(),
    ];
    final seen = <String>{};
    final claims = <Map<String, dynamic>>[
      for (final e in extractions)
        for (final c in (e['claims'] ?? []) as List)
          if (seen.add(c.toString().toLowerCase()))
            _claim(c.toString(), nutr, ingredients),
    ];

    // Allergens are safety notes but never force the verdict on their own.
    final allergens = {
      for (final e in extractions)
        for (final a in (e['allergens'] ?? []) as List) a.toString(),
    };
    if (allergens.isNotEmpty) {
      safety.insert(0, {
        'title': 'Contains ${allergens.join(', ')}',
        'detail': 'Allergens listed on the pack.',
      });
    }

    final contradicted = claims
        .where((c) => c['tag'] == 'contradicted')
        .toList();
    final unproven = claims.where((c) => c['tag'] == 'unproven').toList();
    final raw =
        100 -
        10 * missing.length -
        15 * conflicts.length -
        10 * inconsistent.length -
        15 * contradicted.length -
        5 * unproven.length;
    final score = raw.clamp(0, 100);
    final verdict = safetyMissing.isNotEmpty || score < 50
        ? 'problem'
        : (score < 75 ? 'careful' : 'ok');

    // Most severe first: conflicts, maths, safety rules, bad claims, missing items.
    final summary = <String>[
      ...conflicts.map((i) => i['detail'] as String),
      ...inconsistent.map((i) => i['detail'] as String),
      ...safetyMissing.map((i) => i['detail'] as String),
      ...contradicted.map((c) {
        final r = c['reason'] as String;
        return "Says '${c['text']}' but ${r[0].toLowerCase()}${r.substring(1)}";
      }),
      ...missing
          .where((i) => !safetyMissing.contains(i))
          .map((i) => i['title'] as String),
    ].take(3).toList();

    return {
      'id': name
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_|_$'), ''),
      'name': name,
      'category': category,
      'sources': [
        for (final e in extractions)
          {'type': e['source_type'], 'label': e['source_label']},
      ],
      'verdict': verdict,
      'score': score,
      'summary': summary.isEmpty
          ? ['No problems found in the details we could read.']
          : summary,
      'facts': facts,
      'issues': [...conflicts, ...inconsistent, ...missing],
      'claims': claims,
      'safety': safety,
      'jargon': [],
    };
  }

  Map<String, dynamic> _issue(
    String type,
    Object? severity,
    Object? title,
    Object? detail,
    Object? citation,
  ) => {
    'type': type,
    'severity': severity,
    'title': title,
    'detail': detail,
    'citation': citation,
  };

  Map<String, dynamic> _claim(
    String text,
    Map<String, double> nutr,
    List<String> ing,
  ) {
    final lower = text.toLowerCase();
    final rule = (rules['claims'] as List)
        .cast<Map<String, dynamic>>()
        .where((c) => (c['match'] as List).any((m) => lower.contains(m)))
        .firstOrNull;
    if (rule == null)
      return _tag(text, 'unproven', 'No proof on the pack.', null);

    final sugars = (rules['sugar_words'] as List)
        .where((w) => ing.any((i) => i.contains(w)))
        .toList();
    String tag, reason;
    switch (rule['check']) {
      case 'no_added_sugar':
        final added = nutr['added_sugar_g'];
        if (sugars.isNotEmpty) {
          (tag, reason) = (
            'contradicted',
            "Ingredients list '${sugars.first}'.",
          );
        } else if (added != null && added > 0) {
          (tag, reason) = (
            'contradicted',
            'Pack shows ${_n(added)} g added sugar per 100 g.',
          );
        } else if (ing.isEmpty && added == null) {
          (tag, reason) = ('unproven', 'Ingredients not given.');
        } else {
          (tag, reason) = ('proven', 'No sugar in the ingredients.');
        }
      case 'sugar_free':
        final s = nutr['sugar_g'];
        if (sugars.isNotEmpty) {
          (tag, reason) = (
            'contradicted',
            "Ingredients list '${sugars.first}'.",
          );
        } else if (s != null && s > 0.5) {
          (tag, reason) = (
            'contradicted',
            'Pack shows ${_n(s)} g sugar per 100 g.',
          );
        } else if (s != null) {
          (tag, reason) = ('proven', 'Sugar is 0.5 g or less per 100 g.');
        } else {
          (tag, reason) = ('unproven', 'Sugar amount not given.');
        }
      case 'min':
        final v = nutr[rule['nutrient']];
        final n = rule['name'];
        if (v == null) {
          (tag, reason) = (
            'unproven',
            '${n[0].toUpperCase()}${n.substring(1)} amount not given.',
          );
        } else if (v >= rule['min']) {
          (tag, reason) = ('proven', 'Pack shows ${_n(v)} g $n per 100 g.');
        } else {
          (tag, reason) = (
            'contradicted',
            'Only ${_n(v)} g $n per 100 g; needs at least ${rule['min']} g.',
          );
        }
      case 'in_ingredients':
        if (ing.isEmpty) {
          (tag, reason) = ('unproven', 'Ingredients not given.');
        } else if (ing.any((i) => i.contains(rule['term']))) {
          (tag, reason) = (
            'proven',
            '${rule['term'][0].toUpperCase()}${rule['term'].substring(1)} are in the ingredients.',
          );
        } else {
          (tag, reason) = (
            'contradicted',
            "'${rule['term']}' is not in the ingredients.",
          );
        }
      default:
        (tag, reason) = ('unproven', 'No proof on the pack.');
    }
    return _tag(text, tag, reason, rule['citation']);
  }

  Map<String, dynamic> _tag(
    String text,
    String tag,
    String reason,
    Object? citation,
  ) => {'text': text, 'tag': tag, 'reason': reason, 'citation': citation};

  /// Value of a rule in one extraction, as display text plus a comparable form.
  ({String display, Object? norm})? _read(
    Map<String, dynamic> e,
    Map<String, dynamic> r,
  ) {
    if (r['key'] == 'net_qty') {
      final q = _qty(e);
      return q == null
          ? null
          : (
              display: '${_n(q.shown)} ${q.unit == 'N' ? 'items' : q.unit}',
              norm: q.amount,
            );
    }
    final parts = [
      for (final p in [r['field'], ...(r['also'] ?? [])]) _get(e, p),
    ].where((v) => v != null).toList();
    if (parts.isEmpty) return null;
    final v = parts.first;
    final String shown;
    if (parts.length > 1) {
      shown = parts.join('; ');
    } else if (v is num) {
      shown = _n(v);
    } else if (v is List) {
      shown = v.take(3).join(', ') + (v.length > 3 ? ', …' : '');
    } else if (v is Map) {
      shown = 'Given';
    } else {
      shown = v.toString();
    }
    final display = ((r['fmt'] ?? '{}') as String).replaceFirst('{}', shown);
    return (
      display: display,
      norm: r['compare'] == 'text' ? shown.toLowerCase().trim() : _num(v),
    );
  }

  ({double shown, String unit, double amount})? _qty(Map<String, dynamic> e) {
    final v = _num(_get(e, 'fields.net_qty_value'));
    final u = _get(e, 'fields.net_qty_unit')?.toString();
    final base = _unitBase[u];
    if (v == null || base == null) return null;
    return (shown: v, unit: u!, amount: v * base);
  }

  ({String unit, double amount})? _firstQty(List<Map<String, dynamic>> es) {
    for (final e in es) {
      final q = _qty(e);
      if (q != null && q.amount > 0)
        return (
          unit: q.unit == 'kg' ? 'g' : (q.unit == 'l' ? 'ml' : q.unit),
          amount: q.amount,
        );
    }
    return null;
  }

  // 1% tolerance so 0.5 kg and 500 g agree.
  bool _same(Object? a, Object? b) => a is double && b is double
      ? (a - b).abs() <= 0.01 * (a.abs() > b.abs() ? a.abs() : b.abs())
      : a == b;

  /// Reads a dotted path; empty strings, lists and all-null maps count as not given.
  dynamic _get(Map e, String path) {
    dynamic v = e;
    for (final k in path.split('.')) {
      v = v is Map ? v[k] : null;
    }
    if (v is String && v.trim().isEmpty) return null;
    if (v is List && v.isEmpty) return null;
    if (v is Map && v.values.every((x) => x == null)) return null;
    return v;
  }

  double? _num(dynamic v) => v is num ? v.toDouble() : null;

  String _n(num v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  String _commas(num v) => v.round().toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );
}
