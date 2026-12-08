import 'package:beak_backend/src/common/beak_canonical_json.dart';
import 'package:test/test.dart';

void main() {
  test('one value encodes the same whatever order its keys were added in', () {
    expect(
      beakCanonicalJson({
        'b': 1,
        'a': {'d': true, 'c': null},
      }),
      beakCanonicalJson({
        'a': {'c': null, 'd': true},
        'b': 1,
      }),
    );
  });

  test('keys are sorted at every depth, lists keep their order', () {
    expect(
      beakCanonicalJson({
        'z': [
          {'y': 2, 'x': 1},
          3,
        ],
        'a': 'text',
      }),
      '{"a":"text","z":[{"x":1,"y":2},3]}',
    );
  });

  test('a scalar encodes as itself', () {
    expect(beakCanonicalJson(42), '42');
    expect(beakCanonicalJson(null), 'null');
  });
}
