import 'package:beak_serverpod_flutter/beak_serverpod_flutter.dart';
import 'package:beak_serverpod_flutter/src/run_serverpod_beak_admin.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:serverpod_auth_core_flutter/serverpod_auth_core_flutter.dart';

class _Client extends Mock implements ServerpodClientShared {}

class _Session extends Mock implements FlutterAuthSessionManager {}

final _id = UuidValue.fromString('00000000-0000-0000-0000-000000000001');

void main() {
  late _Client client;
  late _Session session;
  late int roleCalls;

  setUp(() {
    client = _Client();
    session = _Session();
    roleCalls = 0;
  });

  ServerpodIdentityResolver identity({String? panelRole}) =>
      serverpodAdminIdentity<_Client>(
        client: client,
        session: session,
        roles: (_) async {
          roleCalls++;
          return {'editor'};
        },
        account: (_) async => (displayName: 'Ada', email: 'ada@example.com'),
        panelRole: panelRole,
      );

  test('no signed-in account is a guest, never an empty identity', () async {
    when(() => session.authInfo).thenReturn(null);

    expect(await identity()(true), isNull);
    expect(await identity()(false), isNull);
    expect(roleCalls, 0, reason: 'nothing is asked for a guest');
  });

  test('a signed-in account is named by its auth user id', () async {
    when(() => session.authInfo).thenReturn(
      AuthSuccess(
        authStrategy: 'email',
        token: 'token',
        authUserId: _id,
        scopeNames: {},
      ),
    );

    final allowed = await identity(panelRole: 'editor')(true);
    final denied = await identity(panelRole: 'admin')(true);

    expect(allowed?.id, _id);
    expect(allowed?.roles, {'editor'});
    expect(allowed?.canAccessPanel, isTrue);
    expect(allowed?.displayName, 'Ada');
    expect(denied?.canAccessPanel, isFalse);
    expect(denied?.displayName, isNull, reason: 'only a panel user is named');
  });
}
