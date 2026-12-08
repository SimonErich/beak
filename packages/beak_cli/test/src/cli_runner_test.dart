import 'dart:io';

import 'package:test/test.dart';

import '../support/beak_cli_internals.dart';
import 'serverpod/serverpod_fixture.dart';

/// The runner's contract: output on `out`, failures on `err` with one
/// prefix, and no command ending in a stack trace.
void main() {
  late Directory root;
  late StringBuffer out;
  late StringBuffer err;
  late List<List<String>> spawned;

  BeakCliEnvironment environment() => BeakCliEnvironment(
    out: out,
    err: err,
    rootDirectory: root,
    now: () => DateTime.utc(2026, 7, 3, 12),
    probe: (host, port) async => false,
    runProcess: (executable, arguments, {workingDirectory}) async {
      spawned.add([executable, ...arguments]);
      return 0;
    },
  );

  void write(String path, String contents) => File('${root.path}/$path')
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(contents);

  setUp(() {
    final Directory created = Directory.systemTemp.createTempSync(
      'beak_runner_',
    );
    addTearDown(() => created.deleteSync(recursive: true));
    root = created;
    out = StringBuffer();
    err = StringBuffer();
    spawned = [];
  });

  group('failures', () {
    test('go to err with the error prefix, and out stays clean', () async {
      final int? code = await createBeakRunner(
        environment(),
      ).run(['make:resource', 'Product']);

      expect(code, 1);
      expect('$err', startsWith('error: no pubspec.yaml here'));
      expect('$out', isEmpty);
    });

    test('fail writes the message and the indented hint, and returns 1', () {
      final int code = environment().fail('it broke', hint: 'fix it');

      expect(code, 1);
      expect('$err', 'error: it broke\n  fix it\n');
    });

    test('a beak.yaml the runner cannot read is one line on err', () async {
      write('pubspec.yaml', 'name: shop\ndependencies:\n  beak: any\n');
      write('beak.yaml', 'nmae: Shop\n');

      final int? code = await createBeakRunner(environment()).run(['prepare']);

      expect(code, 1);
      expect('$err', contains('error: beak.yaml: unknown key "nmae"'));
    });
  });

  group('a Serverpod project', () {
    late ServerpodFixture fixture;

    setUp(() {
      fixture = ServerpodFixture();
      addTearDown(fixture.delete);
      root = fixture.root;
      fixture.project();
      fixture.write(
        'pubspec.yaml',
        'name: shop_admin\ndependencies:\n  beak: any\n',
      );
    });

    test('a definition beak generate refuses ends prepare with its issues, '
        'not a stack trace', () async {
      File('${fixture.root.path}/definitions/pubspec.yaml').deleteSync();

      final int? code = await createBeakRunner(environment()).run(['prepare']);

      expect(code, 1);
      expect('$err', contains('error: beak generate cannot use'));
      expect('$err', contains('generate.definitions names'));
    });

    test('migrate regenerates the Serverpod schema too, through prepare, and '
        'stops before worm when it cannot', () async {
      File('${fixture.root.path}/definitions/pubspec.yaml').deleteSync();

      final int? code = await createBeakRunner(environment()).run(['migrate']);

      expect(code, 1);
      expect('$err', contains('generate.definitions names'));
      expect(spawned, isEmpty);
    });
  });

  test('make:resource names its arguments in its usage line', () {
    final command = createBeakRunner(environment()).commands['make:resource'];

    expect(
      command?.invocation,
      'beak make:resource <Name> [--fields name:kind,...]',
    );
  });

  group('the command list', () {
    // The runner is the one list of commands; every place that names them
    // all is checked against it, so a new command cannot be left out.
    final List<String> commands = [
      for (final String name in createBeakRunner(
        BeakCliEnvironment(
          out: StringBuffer(),
          rootDirectory: Directory.systemTemp,
          now: DateTime.now,
          probe: (host, port) async => false,
        ),
      ).commands.keys)
        if (name != 'help') name,
    ];

    bool names(String text, String command) =>
        RegExp('`(beak )?${RegExp.escape(command)}[` ]').hasMatch(text);

    test('has every command the runner registers', () {
      expect(commands, hasLength(15));
    });

    for (final (label, path) in const [
      ('the README table', 'README.md'),
      ('the CHANGELOG', 'CHANGELOG.md'),
      ('the library doc', 'lib/beak_cli.dart'),
      ('the createBeakRunner doc', 'lib/src/cli_runner.dart'),
    ]) {
      test('$label names every command', () {
        final String text = File(path).readAsStringSync();
        expect([
          for (final command in commands)
            if (!names(text, command)) command,
        ], isEmpty);
      });
    }
  });
}
