import 'package:beak_core/beak_core.dart';
import 'package:test/test.dart';

void main() {
  group('BeakActiveContent.isActive', () {
    test('is true for every listed type', () {
      for (final String type in BeakActiveContent.types) {
        expect(BeakActiveContent.isActive(type), isTrue, reason: type);
      }
    });

    test('ignores case, blanks and parameters', () {
      expect(BeakActiveContent.isActive('Text/HTML'), isTrue);
      expect(
        BeakActiveContent.isActive(' image/svg+xml ; charset=utf-8'),
        isTrue,
      );
      expect(BeakActiveContent.isActive('application/javascript;x=1'), isTrue);
    });

    test('is false for passive types and the empty string', () {
      expect(BeakActiveContent.isActive('image/png'), isFalse);
      expect(BeakActiveContent.isActive('application/pdf'), isFalse);
      expect(BeakActiveContent.isActive(''), isFalse);
    });
  });
}
