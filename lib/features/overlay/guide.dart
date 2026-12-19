import '../../core/app_strings.dart';

bool _has(Map e, String k) {
  final v = (e['fields'] as Map?)?[k];
  return v != null && v.toString().trim().isNotEmpty;
}

/// Same product despite small title differences; a missing name never differs.
bool sameProduct(String? a, String? b) {
  String n(String? s) =>
      (s ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  final x = n(a), y = n(b);
  return x.isEmpty || y.isEmpty || x.contains(y) || y.contains(x);
}

/// Short labels of key facts no capture has shown yet, in priority order.
List<String> missingKeyFacts(List<Map> extractions) {
  bool any(List<String> keys) =>
      extractions.any((e) => keys.any((k) => _has(e, k)));
  final ingredients = extractions.any(
    (e) => (e['ingredients'] as List?)?.isNotEmpty ?? false,
  );
  final category = extractions
      .map((e) => e['category'])
      .firstWhere((c) => c != null, orElse: () => null);
  final maker = any(['manufacturer', 'packer', 'importer']);
  final qty = any(['net_qty_value']);
  final mrp = any(['mrp']);
  final origin = any(['country_of_origin']);
  final named = extractions.any(
    (e) => (e['name'] as String?)?.trim().isNotEmpty ?? false,
  );
  return [
    if (!named) G.mName,
    if (category == 'food') ...[
      if (!maker) G.mAddress,
      if (!ingredients) G.mIngredients,
      if (!any(['fssai_licence'])) G.mFssai,
      if (!any(['expiry_or_best_before'])) G.mDate,
      if (!qty) G.mQty,
      if (!mrp) G.mMrp,
    ] else if (category == 'electronics') ...[
      if (!maker) G.mMaker,
      if (!any(['bis_mark'])) G.mBis,
      if (!any(['capacity_mah', 'rated_energy_wh', 'voltage_v'])) G.mSpecs,
      if (!mrp) G.mMrp,
      if (!origin) G.mOrigin,
    ] else ...[
      if (!maker) G.mMaker,
      if (!origin) G.mOrigin,
      if (!qty) G.mQty,
      if (!mrp) G.mMrp,
    ],
  ];
}

/// Name of a collapsed "View details" section whose rows are missing from the page text, else null.
// shortcut: only Blinkit's "Info" accordion is known, add other headers when seen
String? collapsedSection(String pageText) {
  final t = pageText.toLowerCase();
  final hasHeader = t.split('\n').any((l) => l.trim() == 'info');
  final open =
      t.contains('country of origin') ||
      t.contains(
        'name and address',
      ); // not 'manufacturer': Highlights has "See all from the manufacturer"
  return hasHeader && !open ? 'Info' : null;
}

/// True for Blinkit's View details sheet (its "All details" / "Highlights" headers).
bool isDetailsSheet(String pageText) => pageText.split('\n').any((l) {
  final t = l.trim().toLowerCase();
  // sheet is lazy: top headers vanish once the user scrolls it, so accept any section header
  return const {
    'all details',
    'highlights',
    'key information',
    'nutritional information',
    'info',
    'key features',
  }.contains(t);
});

/// What the bubble asks the user to show next.
String guideHint(List<String> missing, bool lowText) {
  final need = missing.isEmpty
      ? ''
      : '${G.need}${missing.take(3).join(', ')}.\n';
  return need + _ask(missing, lowText);
}

String _ask(List<String> missing, bool lowText) {
  if (lowText) return G.askZoom;
  if (missing.first == G.mName) return G.askName;
  if (missing.contains(G.mAddress) ||
      missing.contains(G.mFssai) ||
      missing.contains(G.mIngredients)) {
    return G.askBack;
  }
  return G.askSpecs;
}

/// Short "Name ✓ MRP ✓" line of what the captures have shown.
String readItems(List<Map> extractions) {
  bool any(String k) => extractions.any((e) => _has(e, k));
  return [
    if (extractions.any((e) => e['name'] != null)) 'Name ✓',
    if (any('mrp')) 'MRP ✓',
    if (any('net_qty_value'))
      () {
        final e = extractions.firstWhere((e) => _has(e, 'net_qty_value'));
        final f = e['fields'] as Map;
        return '${f['net_qty_value']} ${f['net_qty_unit'] == 'N' ? 'pc' : f['net_qty_unit'] ?? ''} ✓'
            .replaceAll('  ', ' ');
      }(),
    if (extractions.any(
      (e) => (e['ingredients'] as List?)?.isNotEmpty ?? false,
    ))
      'Ingredients ✓',
    if (any('manufacturer') || any('packer')) 'Maker ✓',
  ].join('  ');
}
