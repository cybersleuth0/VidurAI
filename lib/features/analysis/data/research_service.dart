import 'dart:convert';
import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';

import 'gemini_service.dart';

const _timeout = Duration(seconds: 30);

String _prompt(String query) =>
    '''
Use Google Search to find this product on the web: $query
Find the product on the brand's site or major Indian shopping sites and copy out the facts those pages state.
Rules:
- Only facts you found on web pages. Never guess; use null (or [] for lists) when not found.
- Numbers must be JSON numbers (mrp in rupees, no symbols). net_qty_unit is one of: g, kg, ml, l, N.
- If you are not sure the pages are about this exact product, set name to null and every other value null or [].
- "category" is one of: food, cosmetic, electronics, household, healthcare.
$extractionShape
Add one more key to the JSON: "alerts": a list of {"title":"","detail":"","uri":""} for recalls, bans or safety alerts about THIS product that you found (uri = the page that says so). Use [] if none.
Reply with the JSON only, no other text.
''';

/// Gemini + Google Search grounding -> Extraction-shaped map (source_type 'web') plus
/// `sources` [{title, uri}], `searchQueries` and `alerts` [{title, detail, uri}].
/// Errors bubble up (Timeout, FormatException, firebase_ai) for friendlyError.
class ResearchService {
  const ResearchService();

  Future<Map<String, dynamic>> research({required String query}) async {
    // No responseMimeType: it is not allowed together with tools, so JSON is asked for in the prompt.
    final model = FirebaseAI.googleAI().generativeModel(
      model: geminiModel,
      generationConfig: GenerationConfig(temperature: 0),
      tools: [Tool.googleSearch()],
    );
    final res = await model
        .generateContent([Content.text(_prompt(query))])
        .timeout(_timeout);
    final meta = res.candidates.firstOrNull?.groundingMetadata;
    final sources = <Map<String, String>>[];
    for (final c in meta?.groundingChunks ?? const <GroundingChunk>[]) {
      final w = c.web;
      if (w?.uri == null) continue;
      sources.add({'title': w!.title ?? w.domain ?? w.uri!, 'uri': w.uri!});
    }
    final out = parseResearchReply(res.text, sources.firstOrNull?['title']);
    out['sources'] = sources;
    out['searchQueries'] = meta?.webSearchQueries ?? <String>[];
    debugPrint('research "$query": ${sources.length} sources');
    return out;
  }
}

/// Reply text (maybe fenced or with chatter around the JSON) -> Extraction map labelled 'Web: site'.
Map<String, dynamic> parseResearchReply(String? text, String? site) {
  final t = text ?? '';
  final a = t.indexOf('{'), b = t.lastIndexOf('}');
  if (a < 0 || b <= a) throw const FormatException('no JSON in reply');
  final out = parseExtraction(
    t.substring(a, b + 1),
    'Web: ${site ?? 'search'}',
    'web',
  );
  final alerts = jsonDecode(t.substring(a, b + 1))['alerts'];
  out['alerts'] = alerts is List
      ? alerts
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
      : <Map<String, dynamic>>[];
  return out;
}

/// True when the research found a product (some name or fact), i.e. worth cross-checking.
bool researchFoundProduct(Map<String, dynamic> r) {
  final f = r['fields'] as Map;
  return ((r['name'] as String?)?.trim().isNotEmpty ?? false) ||
      f.values.any((v) => v != null);
}

/// Search query for a label extraction: brand + name + net quantity.
String queryFromExtraction(Map<String, dynamic> e) {
  final f = e['fields'] as Map? ?? {};
  final parts = [
    f['brand'],
    e['name'],
    if (f['net_qty_value'] != null)
      '${f['net_qty_value']}${f['net_qty_unit'] ?? ''}',
  ].where((p) => p != null && p.toString().trim().isNotEmpty).join(' ');
  return parts;
}

// ── Share link -> search query ──────────────────────────────────────────────

/// Product search query from shared text/URL: title in the message, else URL slug, else null.
/// Short links return null here; [resolveShortLink] first, then call again with the final URL.
String? productQueryFromShare(String shared) {
  final url = RegExp(r'https?://[^\s]+').firstMatch(shared)?.group(0);
  final title = shared
      .replaceAll(RegExp(r'https?://[^\s]+'), ' ')
      .replaceAll(
        RegExp(
          r'check out|take a look at|this product|product|on amazon\.?in|on amazon|on flipkart|from amazon|from flipkart|[:\-–|]\s*$',
          caseSensitive: false,
        ),
        ' ',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (title.split(' ').length >= 2 && title.length >= 8) return title;
  if (url == null) return null;
  final segs = Uri.tryParse(url)?.pathSegments ?? const <String>[];
  for (final (i, s) in segs.indexed) {
    // flipkart.com/<slug>/p/itm..., amazon.in/<Slug>/dp/ASIN
    if (i > 0 && (s == 'p' || s == 'dp') && segs[i - 1].contains('-')) {
      return Uri.decodeComponent(segs[i - 1]).replaceAll('-', ' ').trim();
    }
  }
  return null;
}

const _shortHosts = [
  'amzn.in',
  'amzn.to',
  'fkrt.it',
  'dl.flipkart.com',
  'a.co',
];

bool isShortLink(String url) =>
    _shortHosts.contains(Uri.tryParse(url)?.host.toLowerCase());

/// Follows redirects of a short link (10 s) and returns the final URL; null on any failure.
Future<String?> resolveShortLink(String url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    var current = Uri.parse(url);
    // Manual hops so the final URL is known and a hop that errors still yields the last good one.
    for (var i = 0; i < 6; i++) {
      final req = await client.getUrl(current).timeout(_redirectTimeout);
      req.followRedirects = false;
      final res = await req.close().timeout(_redirectTimeout);
      await res.drain<void>();
      final next = res.headers.value('location');
      if (!res.isRedirect || next == null) return current.toString();
      current = current.resolve(next);
    }
    return current.toString();
  } catch (e) {
    debugPrint('resolveShortLink failed: $e');
    return null;
  } finally {
    client.close(force: true);
  }
}

const _redirectTimeout = Duration(seconds: 10);
