import 'package:flutter_test/flutter_test.dart';
import 'package:vidurai/core/string_x.dart';

void main() {
  test('isUsable / orPlaceholder cover null, "null" and empty', () {
    const String? none = null;
    expect(none.isUsable, isFalse);
    expect('null'.isUsable, isFalse);
    expect(''.isUsable, isFalse);
    expect('₹54'.isUsable, isTrue);
    expect(none.orPlaceholder(), '-');
    expect('null'.orPlaceholder('N/A'), 'N/A');
    expect(''.orPlaceholder(), '-');
    expect('₹54'.orPlaceholder(), '₹54');
  });
}
