import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';

/// One place to switch the model (CONTEXT 9: lite for building, 3.8-flash for the demo).
const geminiModel = 'gemini-3.5-flash-lite';

/// Model for URL reads (URL context tool). Same as above unless that model rejects the tool.
const urlModel = geminiModel;

const _timeout = Duration(seconds: 45);

// Shared by the photo prompt and the link prompt.
const _rules = '''
Rules:
- Copy ONLY what is visibly printed. Never guess, never infer, never use your own knowledge of the product.
- If a value is not visible, use null (or [] for lists). A missing value is better than a wrong one.
- Numbers must be JSON numbers (mrp in rupees, no symbols). net_qty_unit is one of: g, kg, ml, l, N (N = count of pieces).
- "claims" are marketing claims copied word for word (e.g. "No added sugar", "Dermatologist tested").
- "ingredients" are listed in the printed order. "allergens" only if printed. "warnings" only if printed.
- "category" is one of: food, cosmetic, electronics, household, healthcare.
- "name" is the product name as printed.
Reply with JSON only, exactly this shape:
{"name":null,"category":"food",
"fields":{"generic_name":null,"brand":null,"net_qty_value":null,"net_qty_unit":null,"mrp":null,"selling_price":null,"unit_sale_price":null,"mfg_date":null,"expiry_or_best_before":null,"manufacturer":null,"packer":null,"importer":null,"country_of_origin":null,"consumer_care":null,"batch_no":null,"fssai_licence":null,"bis_mark":null,"capacity_mah":null,"rated_energy_wh":null,"voltage_v":null},
"ingredients":[],
"nutrition_per_100":{"energy_kcal":null,"protein_g":null,"sugar_g":null,"added_sugar_g":null,"fibre_g":null,"fat_g":null,"sodium_mg":null},
"allergens":[],"claims":[],"warnings":[]}
''';

const _prompt =
    'You read ONE photo of a product (a pack photo or a shopping-app screenshot) and copy out what is printed on it.\n$_rules';

String _linkPrompt(String url) =>
    'Open this product page and copy out what the page itself says: $url\n'
    'If you cannot open it, or it is not a product page, reply with the JSON below with name null and every other value null or [].\n$_rules';

/// Thrown when a shared product link could not be read into real product data.
class LinkUnreadableException implements Exception {
  const LinkUnreadableException();
  @override
  String toString() => "Couldn't read this page.";
}

/// Photo -> Extraction map (shape in CONTEXT / rules engine). Throws a readable String-message Exception.
class GeminiService {
  const GeminiService();

  Future<Map<String, dynamic>> extract(
    Uint8List bytes, {
    required String sourceLabel,
    required String sourceType, // 'pack' | 'listing'
  }) async {
    try {
      // shortcut: no responseSchema, JSON mime type + shape in the prompt is enough; add a Schema if output drifts.
      final model = FirebaseAI.googleAI().generativeModel(
        model: geminiModel,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          temperature: 0,
        ),
      );
      final res = await model
          .generateContent([
            Content.multi([
              TextPart(_prompt),
              InlineDataPart(
                // Shared screenshots are often PNG; camera/gallery picks are JPEG.
                bytes.length > 1 && bytes[0] == 0x89
                    ? 'image/png'
                    : 'image/jpeg',
                bytes,
              ),
            ]),
          ])
          .timeout(_timeout);
      return _parse(res.text, sourceLabel, sourceType);
    } on FormatException catch (e) {
      throw Exception(
        "Couldn't read this photo (${e.message}). Try a clearer photo with the label in focus.",
      );
    } catch (e) {
      final m = e.toString();
      if (m.contains('TimeoutException')) {
        throw Exception(
          'This is taking too long. Check your internet and try again.',
        );
      }
      debugPrint('extract failed: $m');
      throw Exception("Couldn't check this photo. Please try again.");
    }
  }

  /// Product page URL -> Extraction map via the URL context tool.
  /// Throws [LinkUnreadableException] on any failure or if the page was not actually retrieved.
  Future<Map<String, dynamic>> extractFromUrl(
    String url, {
    required String sourceLabel,
  }) async {
    try {
      // shortcut: no responseMimeType (not allowed together with tools), JSON is asked for in the prompt.
      final model = FirebaseAI.googleAI().generativeModel(
        model: urlModel,
        generationConfig: GenerationConfig(temperature: 0),
        tools: [Tool.urlContext()],
      );
      final res = await model
          .generateContent([Content.text(_linkPrompt(url))])
          .timeout(_timeout);
      // Without a successful fetch the model could answer from the URL slug alone, so refuse that.
      final fetched =
          res.candidates.firstOrNull?.urlContextMetadata?.urlMetadata;
      debugPrint(
        'urlContext ($urlModel): ${fetched?.map((m) => '${m.retrievedUrl} ${m.urlRetrievalStatus}').toList()}',
      );
      if (fetched == null ||
          !fetched.any((m) => m.urlRetrievalStatus.name == 'success')) {
        throw const LinkUnreadableException();
      }
      debugPrint('urlContext reply: ${res.text}');
      return _parse(res.text, sourceLabel, 'listing');
    } catch (e) {
      debugPrint('extractFromUrl failed: $e');
      throw const LinkUnreadableException();
    }
  }

  /// Reply text -> Extraction map with labels and all keys the rules engine expects.
  Map<String, dynamic> _parse(String? text, String label, String type) {
    if (text == null || text.trim().isEmpty) {
      throw const FormatException('empty reply');
    }
    final decoded = jsonDecode(_stripFence(text));
    if (decoded is! Map) throw const FormatException('reply is not an object');
    final out = Map<String, dynamic>.from(decoded);
    out['source_label'] = label;
    out['source_type'] = type;
    // Gemini may drop empty keys; the rules engine expects all of them.
    out['fields'] = Map<String, dynamic>.from(out['fields'] as Map? ?? {});
    out['nutrition_per_100'] = Map<String, dynamic>.from(
      out['nutrition_per_100'] as Map? ?? {},
    );
    for (final k in ['ingredients', 'allergens', 'claims', 'warnings']) {
      out[k] = out[k] is List ? out[k] : <dynamic>[];
    }
    return out;
  }
}

String _stripFence(String s) {
  final t = s.trim();
  if (!t.startsWith('```')) return t;
  return t
      .replaceFirst(RegExp(r'^```[a-z]*\s*'), '')
      .replaceFirst(RegExp(r'```\s*$'), '');
}
