import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/src/common/beak_link_opener.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an opened link is a success', () async {
    final launched = <Uri>[];
    final result = await openBeakLink(
      'mailto:orders@example.com',
      launcher: (uri) async {
        launched.add(uri);
        return true;
      },
    );
    expect(result, isA<BeakOk<void>>());
    expect(launched, [Uri.parse('mailto:orders@example.com')]);
  });

  test('a refused link is a typed failure, not a throw', () async {
    final result = await openBeakLink(
      'tel:+43123456',
      launcher: (_) async => false,
    );
    expect(
      result,
      isA<BeakErr<void>>().having(
        (failure) => failure.error,
        'error',
        isA<BeakValidationException>(),
      ),
    );
  });

  test('an address that does not parse never reaches the platform', () async {
    var calls = 0;
    final result = await openBeakLink(
      'http://[broken',
      launcher: (_) async {
        calls++;
        return true;
      },
    );
    expect(result, isA<BeakErr<void>>());
    expect(calls, 0);
  });
}
