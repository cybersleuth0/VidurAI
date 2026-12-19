import 'package:flutter_test/flutter_test.dart';
import 'package:vidurai/features/analysis/data/research_service.dart';

void main() {
  group('productQueryFromShare', () {
    test('title in share message', () {
      expect(
        productQueryFromShare(
          'Check out Whole Farm Grocery Rolled Oats 1kg on Flipkart https://dl.flipkart.com/s/abc',
        ),
        'Whole Farm Grocery Rolled Oats 1kg',
      );
    });
    test('Flipkart URL slug', () {
      expect(
        productQueryFromShare(
          'https://www.flipkart.com/boat-rockerz-450-bluetooth-headset/p/itm123?pid=X',
        ),
        'boat rockerz 450 bluetooth headset',
      );
    });
    test('Amazon /dp/ slug', () {
      expect(
        productQueryFromShare(
          'https://www.amazon.in/Mi-Power-Bank-20000mAh/dp/B08ABC1234/ref=sr_1_1',
        ),
        'Mi Power Bank 20000mAh',
      );
    });
    test('garbage -> null', () {
      expect(productQueryFromShare('hello'), isNull);
      expect(productQueryFromShare('https://amzn.in/d/abc123'), isNull);
      expect(productQueryFromShare(''), isNull);
    });
  });

  test('parseResearchReply tolerates fences and chatter', () {
    final r = parseResearchReply(
      'Here you go:\n```json\n{"name":"X","fields":{"mrp":10},"alerts":[{"title":"t"}]}\n```',
      'a.com',
    );
    expect(r['source_type'], 'web');
    expect(r['source_label'], 'Web: a.com');
    expect((r['alerts'] as List).length, 1);
    expect(researchFoundProduct(r), isTrue);
    expect(() => parseResearchReply('nothing', null), throwsFormatException);
  });
}
