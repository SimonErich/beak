import 'package:test/test.dart';
import 'package:worm_postgres/worm_postgres.dart';

void main() {
  test('every transaction takes its own pooled connection, so separate '
      'transactions may run at the same time', () {
    expect(postgresAdapterCapabilities.supportsTransactions, isTrue);
    expect(postgresAdapterCapabilities.supportsConcurrentTransactions, isTrue);
  });
}
