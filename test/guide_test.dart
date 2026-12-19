import 'package:flutter_test/flutter_test.dart';
import 'package:vidurai/core/app_strings.dart';
import 'package:vidurai/features/overlay/guide.dart';

void main() {
  final listing = {
    'name': 'Oats',
    'category': 'food',
    'fields': {'mrp': 299, 'net_qty_value': 500, 'net_qty_unit': 'g'},
    'ingredients': [],
  };
  final back = {
    'category': 'food',
    'fields': {
      'manufacturer': 'X Pvt Ltd',
      'fssai_licence': '123',
      'expiry_or_best_before': '6 months',
    },
    'ingredients': ['oats'],
  };

  test(
    'food listing misses back-of-pack facts; union of captures fills them',
    () {
      expect(missingKeyFacts([listing]), [
        G.mAddress,
        G.mIngredients,
        G.mFssai,
        G.mDate,
      ]);
      expect(missingKeyFacts([listing, back]), isEmpty);
    },
  );

  test('electronics and other categories', () {
    expect(
      missingKeyFacts([
        {
          'category': 'electronics',
          'fields': {'mrp': 1},
        },
      ]),
      [G.mName, G.mMaker, G.mBis, G.mSpecs, G.mOrigin],
    );
    expect(
      missingKeyFacts([
        {'category': 'cosmetic', 'fields': {}},
      ]),
      [G.mName, G.mMaker, G.mOrigin, G.mQty, G.mMrp],
    );
  });

  test('guideHint', () {
    expect(guideHint([G.mFssai], false), endsWith(G.askBack));
    expect(guideHint([G.mFssai], false), startsWith('${G.need}${G.mFssai}'));
    expect(guideHint([G.mBis], false), endsWith(G.askSpecs));
    expect(guideHint([G.mFssai], true), endsWith(G.askZoom));
    expect(guideHint([G.mName, G.mFssai], false), endsWith(G.askName));
  });

  test('collapsedSection', () {
    expect(collapsedSection('Maggi\nInfo\n95 g'), 'Info');
    expect(collapsedSection('See all from the manufacturer\nInfo'), 'Info');
    expect(collapsedSection('Info\nCountry of Origin India'), isNull);
    expect(collapsedSection('Maggi\n95 g'), isNull);
  });

  test('isDetailsSheet', () {
    expect(isDetailsSheet('Maggi\nHighlights\nBrand'), isTrue);
    expect(isDetailsSheet('How to Use\nInfo\nKey Features'), isTrue);
    expect(isDetailsSheet('Maggi\n₹20'), isFalse);
  });

  test('sameProduct', () {
    const n = 'Nissin Geki Spicy Veg Korean Ramen Noodles';
    expect(sameProduct(n, n), isTrue);
    expect(sameProduct(n, '$n 80 g'), isTrue);
    expect(sameProduct(n, 'Maggi Masala Noodles'), isFalse);
    expect(sameProduct(null, n), isTrue);
    expect(sameProduct('', n), isTrue);
  });
}
