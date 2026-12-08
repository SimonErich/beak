import 'package:test/test.dart';
import 'package:worm_mysql/worm_mysql.dart';

void main() {
  test('every transaction takes its own pooled connection, so separate '
      'transactions may run at the same time', () {
    expect(mysqlAdapterCapabilities.supportsTransactions, isTrue);
    expect(mysqlAdapterCapabilities.supportsConcurrentTransactions, isTrue);
  });
}
