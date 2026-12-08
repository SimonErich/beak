import 'package:beak_cli/src/cli_runner.dart';
import 'package:test/test.dart';

import 'serverpod_fixture.dart';

void main() {
  late ServerpodFixture fixture;
  late StringBuffer err;

  setUp(() {
    fixture = ServerpodFixture();
    err = StringBuffer();
  });
  tearDown(() => fixture.delete());

  void product() {
    fixture
      ..project()
      ..model('product', '''
class: Product
table: product
fields:
  id: UuidValue
  name: String
''')
      ..database([
        ServerpodFixture.table('product', ['id', 'name']),
      ])
      ..define('catalog/product', '''
@Resource()
@ServerpodAdminModel(area: 'catalog', reason: 'Closed.')
final class Product extends BeakSchema {
  @Display()
  late final String name;
}''');
  }

  test('reports what it wrote on out and an up-to-date --check', () async {
    product();
    final env = fixture.env(err: err);

    expect(await createBeakRunner(env).run(['generate']), 0);
    expect(await createBeakRunner(env).run(['generate', '--check']), 0);

    expect(env.out.toString(), contains('beak generate: '));
    expect(
      env.out.toString(),
      contains('beak generate: generated files are up to date.'),
    );
    expect(err.toString(), isEmpty);
  });

  test('a stale --check fails on err, naming every problem', () async {
    product();
    final env = fixture.env(err: err);
    expect(await createBeakRunner(env).run(['generate']), 0);
    fixture.write(
      'definitions/lib/src/generated/models/catalog/product.beak.dart',
      '// changed by hand\n',
    );

    final code = await createBeakRunner(env).run(['generate', '--check']);

    expect(code, 1);
    expect(
      err.toString(),
      allOf(
        startsWith('error: the generated files are out of date\n'),
        contains('  stale: '),
        contains('product.beak.dart'),
        contains('  run `beak generate` to bring them up to date'),
      ),
    );
    expect(env.out.toString(), isNot(contains('error')));
  });

  test('a file it did not write in a generated folder fails on err', () async {
    product();
    final env = fixture.env(err: err);
    fixture.write('definitions/lib/src/generated/authored.dart', '// mine\n');

    final code = await createBeakRunner(env).run(['generate']);

    expect(code, 1);
    expect(
      err.toString(),
      allOf(
        startsWith(
          'error: a generated folder holds files beak generate did not '
          'write\n',
        ),
        contains('authored.dart is not generated'),
      ),
    );
    expect(env.out.toString(), contains('beak generate: '));
  });

  test('an input it cannot use is reported on err by the runner', () async {
    product();
    final env = fixture.env(err: err);
    fixture.write(
      'definitions/lib/src/catalog/product.dart',
      fixture
          .read('definitions/lib/src/catalog/product.dart')
          .replaceFirst(RegExp('part .*;'), ''),
    );

    final code = await createBeakRunner(env).run(['generate']);

    expect(code, 1);
    expect(err.toString(), startsWith('error: '));
    expect(err.toString(), contains('add `part '));
    expect(env.out.toString(), isEmpty);
  });

  test('a generated folder that cannot be written is an I/O error', () async {
    product();
    final env = fixture.env(err: err);
    // A file where the generated folder goes: nothing can be written in it.
    fixture.write('definitions/lib/src/generated', 'not a folder\n');

    final code = await createBeakRunner(env).run(['generate']);

    expect(code, 74);
    expect(err.toString(), startsWith('error: '));
    expect(env.out.toString(), isEmpty);
  });
}
