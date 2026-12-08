import 'package:postgres/postgres.dart';
import 'package:test/test.dart';
import 'package:worm/worm.dart';
import 'package:worm_postgres/worm_postgres.dart';

void main() {
  test('no TLS without useSsl, whatever verifyCertificate says', () {
    expect(sslModeOf(const ConnectionConfig()), SslMode.disable);
    expect(
      sslModeOf(const ConnectionConfig(verifyCertificate: true)),
      SslMode.disable,
    );
  });

  test('useSsl alone encrypts without checking the certificate', () {
    expect(sslModeOf(const ConnectionConfig(useSsl: true)), SslMode.require);
  });

  test('verifyCertificate checks the chain and the host name', () {
    expect(
      sslModeOf(const ConnectionConfig(useSsl: true, verifyCertificate: true)),
      SslMode.verifyFull,
    );
  });
}
