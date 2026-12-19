import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';

/// One place to switch the model (CONTEXT 9: lite for building, 3.8-flash for the demo).
const geminiModel = 'gemini-3.5-flash-lite';

const _timeout = Duration(seconds: 45);

/// JSON shape of one Extraction; shared with the research prompt.
const extractionShape = '''
Reply with JSON only, exactly this shape:
{"name":null,"category":"food",
"fields":{"generic_name":null,"brand":null,"net_qty_value":null,"net_qty_unit":null,"mrp":null,"selling_price":null,"unit_sale_price":null,"mfg_date":null,"expiry_or_best_before":null,"manufacturer":null,"packer":null,"importer":null,"country_of_origin":null,"consumer_care":null,"batch_no":null,"fssai_licence":null,"bis_mark":null,"capacity_mah":null,"rated_energy_wh":null,"voltage_v":null},
"ingredients":[],
"nutrition_per_100":{"energy_kcal":null,"protein_g":null,"sugar_g":null,"added_sugar_g":null,"fibre_g":null,"fat_g":null,"sodium_mg":null},
"allergens":[],"claims":[],"warnings":[]}
''';

// Used by the photo prompt.
const _rules = '''
Rules:
- Copy ONLY what is visibly printed. Never guess, never infer, never use your own knowledge of the product.
- If a value is not visible, use null (or [] for lists). A missing value is better than a wrong one.
- Numbers must be JSON numbers (mrp in rupees, no symbols). net_qty_unit is one of: g, kg, ml, l, N (N = count of pieces).
- "claims" are marketing claims copied word for word (e.g. "No added sugar", "Dermatologist tested").
- "ingredients" are listed in the printed order. "allergens" only if printed. "warnings" only if printed.
- "category" is one of: food, cosmetic, electronics, household, healthcare.
- "name" is the product name as printed.
$extractionShape''';

const _prompt =
    'You read ONE photo of a product (a pack photo or a shopping-app screenshot) and copy out what is printed on it.\n$_rules';

const _textPrompt =
    'You read the text dump of ONE e-commerce product page (Blinkit / Instamart), collected from the screen. The MAIN product is the first one; ignore other products, ads and recommendations. Copy out what the text says about the main product. If no best-before/expiry date is shown but a shelf life is (e.g. "Shelf Life 7 months"), put it in fields.expiry_or_best_before as text like "Shelf life 7 months". If no separate MRP is shown, the ₹ price next to "Inclusive of all taxes" is the MRP (put it in fields.mrp).\n$_rules';

/// Thrown when a shared product link could not be read into real product data.
class LinkUnreadableException implements Exception {
  const LinkUnreadableException();
  @override
  String toString() => "Couldn't read this page.";
}

/// Photo -> Extraction map (shape in CONTEXT / rules engine). Errors bubble up typed (Timeout, FormatException, firebase_ai) for friendlyError.
class GeminiService {
  const GeminiService();

  Future<Map<String, dynamic>> extract(
    Uint8List bytes, {
    required String sourceLabel,
    required String sourceType, // 'pack' | 'listing'
  }) async {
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
              bytes.length > 1 && bytes[0] == 0x89 ? 'image/png' : 'image/jpeg',
              bytes,
            ),
          ]),
        ])
        .timeout(_timeout);
    return parseExtraction(res.text, sourceLabel, sourceType);
  }

  /// Page text dump (accessibility read) -> same Extraction shape as [extract].
  Future<Map<String, dynamic>> extractText(
    String text, {
    required String sourceLabel,
    required String sourceType,
  }) async {
    final model = FirebaseAI.googleAI().generativeModel(
      model: geminiModel,
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
        temperature: 0,
      ),
    );
    final res = await model
        .generateContent([Content.text('$_textPrompt\n\nPAGE TEXT:\n$text')])
        .timeout(_timeout);
    return parseExtraction(res.text, sourceLabel, sourceType);
  }
}

/// Reply text -> Extraction map with labels and all keys the rules engine expects.
Map<String, dynamic> parseExtraction(String? text, String label, String type) {
  if (text == null || text.trim().isEmpty) {
    throw const FormatException('empty reply');
  }
  final decoded = jsonDecode(stripFence(text));
  if (decoded is! Map) throw const FormatException('reply is not an object');
  final out = Map<String, dynamic>.from(decoded);
  out['source_label'] = label;
  out['source_type'] = type;
  // Gemini may drop empty keys; the rules engine expects all of them.
  out['fields'] = Map<String, dynamic>.from(out['fields'] as Map? ?? {});
  // A plain product name ("Red Raw Peanut") already states what it is.
  final f = out['fields'] as Map<String, dynamic>;
  if (f['generic_name'] == null &&
      (out['name'] as String?)?.trim().isNotEmpty == true) {
    f['generic_name'] = out['name'];
  }
  out['nutrition_per_100'] = Map<String, dynamic>.from(
    out['nutrition_per_100'] as Map? ?? {},
  );
  for (final k in ['ingredients', 'allergens', 'claims', 'warnings']) {
    out[k] = out[k] is List ? out[k] : <dynamic>[];
  }
  return out;
}

String stripFence(String s) {
  final t = s.trim();
  if (!t.startsWith('```')) return t;
  return t
      .replaceFirst(RegExp(r'^```[a-z]*\s*'), '')
      .replaceFirst(RegExp(r'```\s*$'), '');
}
