import 'package:beak_backend/src/common/path_segment.dart';
import 'package:test/test.dart';

void main() {
  test('decodes a percent-encoded segment', () {
    expect(decodePathSegment('a%20b%2Fc'), 'a b/c');
  });

  test('a truncated escape names nothing', () {
    expect(decodePathSegment('100%2'), isNull);
    expect(decodePathSegment('%zz'), isNull);
  });

  test('escapes whose bytes are not UTF-8 name nothing', () {
    expect(decodePathSegment('%FF'), isNull);
  });
}
