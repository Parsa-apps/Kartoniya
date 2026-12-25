import 'package:flutter_test/flutter_test.dart';
import 'package:kartoniya/core/utils/text_normalizer.dart';

void main() {
  group('normalizeForSearch', () {
    test('یکسان‌سازی حروف عربی و فارسی', () {
      expect(normalizeForSearch('  كارتونِ  يِاس  '), 'کارتون یاس');
    });

    test('نیم‌فاصله و فاصله در جست‌وجو همسان هستند', () {
      expect(
          normalizeForSearch('قصه‌های شب'), normalizeForSearch('قصه های شب'));
    });

    test('فاصله‌های تکراری را حذف می‌کند', () {
      expect(normalizeForSearch('دنیای   ریاضی\nجادویی'), 'دنیای ریاضی جادویی');
    });
  });
}
