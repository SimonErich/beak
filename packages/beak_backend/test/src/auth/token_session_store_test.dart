import 'package:beak_backend/beak_backend.dart';
import 'package:test/test.dart';

void main() {
  test('creating a session sweeps sessions that expired unseen', () async {
    var now = DateTime.utc(2026, 12, 5, 9);
    var minted = 0;
    final store = InMemoryTokenSessionStore(
      sessionTtl: const Duration(hours: 1),
      now: () => now,
      generateToken: () => 'token-${minted++}',
    );
    for (var i = 0; i < 3; i += 1) {
      await store.createSession(BeakPrincipal(id: 'user-$i'));
    }
    expect(store.sessionCount, 3);

    now = now.add(const Duration(hours: 2));
    final String fresh = await store.createSession(
      const BeakPrincipal(id: 'late'),
    );

    expect(store.sessionCount, 1);
    expect((await store.sessionFor(fresh))?.id, 'late');
    expect(await store.sessionFor('token-0'), isNull);
  });

  test('a live session survives the sweep', () async {
    var now = DateTime.utc(2026, 12, 5, 9);
    final store = InMemoryTokenSessionStore(
      sessionTtl: const Duration(hours: 1),
      now: () => now,
    );
    final String first = await store.createSession(
      const BeakPrincipal(id: 'a'),
    );
    now = now.add(const Duration(minutes: 30));
    await store.createSession(const BeakPrincipal(id: 'b'));

    expect(store.sessionCount, 2);
    expect((await store.sessionFor(first))?.id, 'a');
  });
}
