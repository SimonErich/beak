import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../../support/beak_cli_internals.dart';
import 'package:test/test.dart';

const String _flutterPubspec = '''
name: my_app
description: An existing Flutter app.
publish_to: none
version: 1.0.0+1

environment:
  sdk: ^3.11.0

dependencies:
  # The framework.
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8

dev_dependencies:
  flutter_test:
    sdk: flutter
''';

const String _appMain = '''
import 'package:flutter/widgets.dart';

void main() => runApp(const SizedBox());
''';

void main() {
  late Directory root;
  late StringBuffer out;
  late StringBuffer err;
  late List<List<String>> spawned;
  late int refreshed;

  /// Writes [contents] to [path] under the test project.
  void write(String path, String contents) {
    final file = File('${root.path}/$path');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(contents);
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('beak_init_');
    addTearDown(() => root.deleteSync(recursive: true));
    out = StringBuffer();
    err = StringBuffer();
    spawned = [];
    refreshed = 0;
    write('pubspec.yaml', _flutterPubspec);
    write('lib/main.dart', _appMain);
  });

  BeakCliEnvironment environment({int pubExit = 0}) => BeakCliEnvironment(
    out: out,
    err: err,
    rootDirectory: root,
    now: () => DateTime.utc(2026, 9, 28, 10, 15),
    probe: (host, port) async => false,
    runProcess: (executable, arguments, {workingDirectory}) async {
      spawned.add([executable, ...arguments]);
      return pubExit;
    },
  );

  Future<int> init(List<String> args, {int pubExit = 0}) async {
    final runner = createBeakRunner(environment(pubExit: pubExit));
    return await runner.run(['init', ...args]) ?? 0;
  }

  /// An `init` whose agent-files seam counts its calls.
  Future<int> initCounting(List<String> args) async {
    final runner = CommandRunner<int>('beak', 'test')
      ..addCommand(
        InitCommand(
          environment(),
          refreshAgentFiles: (environment) async => refreshed++,
        ),
      );
    return await runner.run(['init', ...args]) ?? 0;
  }

  bool exists(String path) => File('${root.path}/$path').existsSync();

  String read(String path) => File('${root.path}/$path').readAsStringSync();

  /// Every file under the project, by relative path.
  Map<String, String> snapshot() => {
    for (final file in root.listSync(recursive: true).whereType<File>())
      file.path.substring(root.path.length + 1): file.readAsStringSync(),
  };

  YamlMap pubspec() => loadYaml(read('pubspec.yaml')) as YamlMap;

  group('the dependency', () {
    test('is beak from git, pinned to the release of this CLI', () async {
      expect(await init(['--no-pub']), 0);

      final beak = (pubspec()['dependencies'] as YamlMap)['beak'] as YamlMap;
      final git = beak['git'] as YamlMap;
      expect(git['url'], 'https://github.com/SimonErich/beak.git');
      expect(git['ref'], 'v$beakCliVersion');
      expect(git['path'], 'packages/beak');
    });

    test('--beak-ref names another ref', () async {
      await init(['--no-pub', '--beak-ref', 'main']);

      final beak = (pubspec()['dependencies'] as YamlMap)['beak'] as YamlMap;
      expect((beak['git'] as YamlMap)['ref'], 'main');
    });

    /// A directory shaped like a Beak checkout: `packages/beak` inside it.
    Directory checkout() {
      final Directory dir = Directory.systemTemp.createTempSync('beak_repo_');
      addTearDown(() => dir.deleteSync(recursive: true));
      Directory('${dir.path}/packages/beak').createSync(recursive: true);
      return dir;
    }

    test('--beak-path depends on a local checkout instead', () async {
      final Directory beak = checkout();

      await init(['--no-pub', '--beak-path', beak.path]);

      final dependency =
          (pubspec()['dependencies'] as YamlMap)['beak'] as YamlMap;
      expect(dependency['path'], '${beak.path}/packages/beak');
      expect(dependency.containsKey('git'), isFalse);
    });

    test('--beak-path is normalised and made absolute, as beak create '
        'does', () async {
      final Directory beak = checkout();
      final String unnormalised =
          '${root.path}/../${p.basename(root.path)}/'
          '${p.relative(beak.path, from: root.path)}';

      await init(['--no-pub', '--beak-path', unnormalised]);

      final dependency =
          (pubspec()['dependencies'] as YamlMap)['beak'] as YamlMap;
      expect(dependency['path'], '${beak.path}/packages/beak');
    });

    test('--beak-path that is no checkout is refused before anything is '
        'written', () async {
      final Directory beak = checkout();
      final before = snapshot();

      // The mistake the flag invites: naming the package, not the repo.
      await expectLater(
        init(['--beak-path', '${beak.path}/packages/beak']),
        throwsA(
          isA<UsageException>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('${beak.path}/packages/beak/packages/beak'),
              contains('repo root'),
              isNot(contains('\n')),
            ),
          ),
        ),
      );

      expect(snapshot(), before);
      expect(spawned, isEmpty);
    });

    test('a ref and a path together are a usage error', () {
      expect(
        init(['--beak-ref', 'main', '--beak-path', '../beak']),
        throwsA(isA<UsageException>()),
      );
    });

    test('is the entry beak create writes, quoted alike', () async {
      // `: ` and ` #` make the path something other than a plain scalar.
      final Directory beak = Directory(
        '${root.path}/../${p.basename(root.path)}'
        '_my beak: #1',
      );
      Directory('${beak.path}/packages/beak').createSync(recursive: true);
      addTearDown(() => beak.deleteSync(recursive: true));
      final String checkoutRoot = p.normalize(beak.absolute.path);

      await init(['--no-pub', '--beak-path', beak.path]);

      final String created = CreateCommand.scaffoldFiles(
        'my_app',
        dependency: BeakPathDependency(checkoutRoot),
      ).firstWhere((file) => file.path.endsWith('pubspec.yaml')).contents;
      final String entry = RegExp(
        r'  beak:\n(    .*\n)+',
      ).firstMatch(created)![0]!;
      expect(read('pubspec.yaml'), contains(entry));
      final dependency =
          (pubspec()['dependencies'] as YamlMap)['beak'] as YamlMap;
      expect(dependency['path'], '$checkoutRoot/packages/beak');
    });

    test('is added without disturbing the rest of the pubspec', () async {
      await init(['--no-pub']);

      final String source = read('pubspec.yaml');
      expect(source, contains('# The framework.'));
      expect(source, contains('cupertino_icons: ^1.0.8'));
      expect(source, contains('description: An existing Flutter app.'));
      expect(source, contains('flutter_test:'));
      // The addition is the only difference.
      expect(
        source.replaceFirst(RegExp(r'  beak:\n(    .*\n)+'), ''),
        _flutterPubspec,
      );
    });
  });

  group('beak.yaml', () {
    test(
      'is written with the name, the api origin and the entrypoint',
      () async {
        await init(['--no-pub']);

        final BeakProjectConfig config = BeakProjectConfig.parse(
          read('beak.yaml'),
          packageName: 'my_app',
        );
        expect(config.name, 'My App');
        expect(config.api.baseUrl, 'http://localhost:8080');
        expect(config.panel.entrypoint, 'lib/admin_main.dart');
      },
    );

    test('explains itself in comments', () async {
      await init(['--no-pub']);

      expect(read('beak.yaml'), contains('# '));
    });

    test(
      'gains a panel key when it has none, and keeps its comments',
      () async {
        write('beak.yaml', '''
# Mine.
name: Acme Admin

api:
  # Where the API lives.
  baseUrl: https://api.example.com

resources:
  notes:
    icon: fileText
''');

        await init(['--no-pub']);

        final String source = read('beak.yaml');
        expect(source, contains('# Mine.'));
        expect(source, contains('# Where the API lives.'));
        expect(source, contains('baseUrl: https://api.example.com'));
        final BeakProjectConfig config = BeakProjectConfig.parse(
          source,
          packageName: 'my_app',
        );
        expect(config.panel.entrypoint, 'lib/admin_main.dart');
        expect(config.resources['notes']?.icon, 'fileText');
      },
    );

    test('quotes an entrypoint YAML would read differently', () async {
      await init(['--no-pub', '--entrypoint', 'lib/admin: panel.dart']);

      expect(
        BeakProjectConfig.parse(
          read('beak.yaml'),
          packageName: 'my_app',
        ).panel.entrypoint,
        'lib/admin: panel.dart',
      );
    });

    test('a file with only comments gains the key too', () async {
      write('beak.yaml', '# Every key is optional.\n');

      await init(['--no-pub']);

      expect(read('beak.yaml'), startsWith('# Every key is optional.\n'));
      expect(
        BeakProjectConfig.parse(
          read('beak.yaml'),
          packageName: 'my_app',
        ).panel.entrypoint,
        'lib/admin_main.dart',
      );
    });

    test('keeps an entrypoint it already names', () async {
      write('beak.yaml', 'panel:\n  entrypoint: lib/back_office.dart\n');

      await init(['--no-pub']);

      expect(read('beak.yaml'), 'panel:\n  entrypoint: lib/back_office.dart\n');
      expect(exists('lib/back_office.dart'), isTrue);
      expect(exists('lib/admin_main.dart'), isFalse);
    });

    test('a broken file is reported by name, and nothing is written', () async {
      write('beak.yaml', 'colour: blue\n');
      final before = snapshot();

      expect(await init(['--no-pub']), 1);

      expect(err.toString(), startsWith('error: beak.yaml'));
      expect(err.toString(), contains('colour'));
      expect(snapshot(), before);
    });
  });

  group('the entrypoint', () {
    test('is lib/admin_main.dart while the app owns lib/main.dart', () async {
      await init(['--no-pub']);

      expect(exists('lib/admin_main.dart'), isTrue);
      expect(read('lib/main.dart'), _appMain);
      expect(
        BeakProjectConfig.parse(
          read('beak.yaml'),
          packageName: 'my_app',
        ).panel.entrypoint,
        'lib/admin_main.dart',
      );
    });

    test('is authored: no generated header, BeakPanel and runApp', () async {
      await init(['--no-pub']);

      final String source = read('lib/admin_main.dart');
      expect(source, isNot(contains('GENERATED')));
      expect(source, contains("import 'package:beak/panel.dart';"));
      expect(source, contains('runApp'));
      expect(source, contains('BeakPanel('));
      expect(source, contains('resources:'));
      expect(source, contains("title: 'My App'"));
      expect(BeakEmitters.format(source), source);
    });

    test('is lib/main.dart when the app has none', () async {
      File('${root.path}/lib/main.dart').deleteSync();

      await init(['--no-pub']);

      expect(read('lib/main.dart'), contains('BeakPanel('));
      expect(
        BeakProjectConfig.parse(
          read('beak.yaml'),
          packageName: 'my_app',
        ).panel.entrypoint,
        'lib/main.dart',
      );
    });

    test(
      'is lib/main.dart when Beak wrote it, replacing the generated one',
      () async {
        write('lib/main.dart', '${BeakEmitters.header}void main() {}\n');

        await init(['--no-pub']);

        expect(read('lib/main.dart'), contains('BeakPanel('));
        expect(read('lib/main.dart'), isNot(contains('GENERATED')));
      },
    );

    test('--entrypoint chooses the file', () async {
      await init(['--no-pub', '--entrypoint', 'lib/back_office.dart']);

      expect(exists('lib/back_office.dart'), isTrue);
      expect(exists('lib/admin_main.dart'), isFalse);
      expect(read('beak.yaml'), contains('entrypoint: lib/back_office.dart'));
    });

    for (final bad in const [
      'main.dart',
      'lib/admin/main.dart',
      'lib/admin_main',
      '/lib/admin_main.dart',
      '../lib/admin_main.dart',
      'test/admin_main.dart',
    ]) {
      test('--entrypoint $bad is a usage error', () {
        expect(
          init(['--no-pub', '--entrypoint', bad]),
          throwsA(
            isA<UsageException>().having(
              (e) => e.message,
              'message',
              contains('lib/'),
            ),
          ),
        );
        expect(exists('beak.yaml'), isFalse);
      });
    }

    test('one beak.yaml names outside lib/ is a warning on stderr', () async {
      write('beak.yaml', 'panel:\n  entrypoint: lib/admin/main.dart\n');

      expect(await init(['--no-pub']), 0);

      expect(
        err.toString(),
        'warning: lib/admin/main.dart does not exist and is not directly '
        'under lib/, so `beak init` cannot write it; create it yourself\n',
      );
      expect(out.toString(), isNot(contains('lib/admin/main.dart')));
      expect(exists('lib/admin/main.dart'), isFalse);
    });

    test('one the app already wrote is left as it is', () async {
      write('lib/admin_main.dart', '// mine\n');

      expect(await init(['--no-pub']), 0);

      expect(read('lib/admin_main.dart'), '// mine\n');
      expect(out.toString(), contains('lib/admin_main.dart already exists'));
    });

    test('--entrypoint may not contradict beak.yaml', () async {
      write('beak.yaml', 'panel:\n  entrypoint: lib/back_office.dart\n');
      final before = snapshot();

      expect(await init(['--no-pub', '--entrypoint', 'lib/other.dart']), 1);

      expect(
        err.toString(),
        'error: beak.yaml already sets panel.entrypoint to '
        'lib/back_office.dart\n'
        '  change it there rather than passing --entrypoint lib/other.dart\n',
      );
      expect(snapshot(), before);
    });

    test('--entrypoint may repeat what beak.yaml says', () async {
      write('beak.yaml', 'panel:\n  entrypoint: lib/back_office.dart\n');

      expect(
        await init(['--no-pub', '--entrypoint', 'lib/back_office.dart']),
        0,
      );
    });
  });

  group('--example', () {
    test('writes a first schema class and its resource', () async {
      await init(['--no-pub', '--example']);

      final String schema = read('lib/resources/notes/models/note.dart');
      expect(schema, contains('final class Note extends BeakSchema'));
      expect(schema, contains("part 'note.beak.dart';"));
      final String resource = read('lib/resources/notes/note_resource.dart');
      expect(resource, contains('final class NoteResource extends'));
      expect(resource, contains("import 'models/note.dart';"));
    });

    test('lists the resource in the entrypoint', () async {
      await init(['--no-pub', '--example']);

      final String source = read('lib/admin_main.dart');
      expect(source, contains("import 'resources/notes/note_resource.dart';"));
      expect(source, contains('NoteResource()'));
    });

    test('writes the same Note schema and resource as beak create', () async {
      await init(['--no-pub', '--example']);

      final Map<String, String> created = {
        for (final file in CreateCommand.scaffoldFiles(
          'my_app',
          authored: true,
        ))
          file.path.substring('my_app/'.length): file.contents,
      };
      for (final path in const [
        'lib/resources/notes/models/note.dart',
        'lib/resources/notes/note_resource.dart',
      ]) {
        expect(read(path), created[path], reason: path);
      }
    });

    test('is not written without the flag', () async {
      await init(['--no-pub']);

      expect(exists('lib/resources'), isFalse);
    });

    test('--no-example is accepted, and is the default', () async {
      expect(await init(['--no-pub', '--no-example']), 0);

      expect(exists('lib/resources'), isFalse);
      expect(read('lib/admin_main.dart'), isNot(contains('NoteResource')));
    });

    test('the help says it is off here and on in beak create', () {
      final String help = InitCommand(environment()).argParser.usage;

      expect(help, contains('--[no-]example'));
      expect(help, contains('Off by default here, on in `beak create`.'));
    });

    test('never overwrites a file the app already has', () async {
      write('lib/resources/notes/models/note.dart', '// mine\n');

      await init(['--no-pub', '--example']);

      expect(read('lib/resources/notes/models/note.dart'), '// mine\n');
      expect(exists('lib/resources/notes/note_resource.dart'), isTrue);
    });

    test('prepares into a project the panel can boot', () async {
      expect(await init(['--example']), 0);

      expect(exists('lib/beak/registry.g.dart'), isTrue);
      expect(read('lib/beak/registry.g.dart'), contains('NoteModel()'));
      expect(exists('lib/resources/notes/models/note.beak.dart'), isTrue);
      expect(exists('lib/migrations/create_notes_table.dart'), isTrue);
      // The app's own main is not overwritten by generation.
      expect(read('lib/main.dart'), _appMain);
    });
  });

  group('.gitignore', () {
    test('is created with a block for what Beak generates', () async {
      await init(['--no-pub']);

      final String source = read('.gitignore');
      expect(source, contains('# BEGIN beak'));
      expect(source, contains('# END beak'));
      for (final entry in const [
        '/bin/serve.dart',
        '/bin/migrate.dart',
        '/*.db',
        '/*.db-journal',
        '/*.db-wal',
        '/*.db-shm',
        '/storage/',
        '.env',
      ]) {
        expect(source.split('\n'), contains(entry));
      }
      // The entrypoint is the app's own, so it stays tracked.
      expect(source, isNot(contains('/lib/main.dart')));
      expect(source, isNot(contains('beak eject main')));
      expect(
        source.indexOf('# BEGIN beak'),
        lessThan(source.indexOf('/bin/serve.dart')),
      );
      expect(
        source.indexOf('/storage/'),
        lessThan(source.indexOf('# END beak')),
      );
    });

    test('is appended to, keeping what the app already ignores', () async {
      write('.gitignore', '.dart_tool/\nbuild/');

      await init(['--no-pub']);

      final String source = read('.gitignore');
      expect(source, startsWith('.dart_tool/\nbuild/\n'));
      expect(source, contains('# BEGIN beak'));
    });

    test('gets its block once, however often init runs', () async {
      await init(['--no-pub']);
      await init(['--no-pub']);

      expect('# BEGIN beak'.allMatches(read('.gitignore')), hasLength(1));
      expect('# END beak'.allMatches(read('.gitignore')), hasLength(1));
    });

    test('a block the user edited is left alone', () async {
      write('.gitignore', '# BEGIN beak\n/bin/serve.dart\n# END beak\n');

      await init(['--no-pub']);

      expect(read('.gitignore'), '# BEGIN beak\n/bin/serve.dart\n# END beak\n');
    });
  });

  group('afterwards', () {
    test('resolves packages, then prepares', () async {
      expect(await init([]), 0);

      expect(spawned, [
        ['flutter', 'pub', 'get'],
      ]);
      expect(exists('lib/beak/registry.g.dart'), isTrue);
      expect(exists('bin/serve.dart'), isTrue);
      expect(exists('bin/migrate.dart'), isTrue);
    });

    test('never writes lib/main.dart while preparing', () async {
      await init([]);

      expect(read('lib/main.dart'), _appMain);
    });

    test('--no-pub does neither', () async {
      expect(await init(['--no-pub']), 0);

      expect(spawned, isEmpty);
      expect(exists('lib/beak'), isFalse);
      expect(out.toString(), contains('flutter pub get'));
      expect(out.toString(), contains('beak prepare'));
    });

    test(
      'a failed pub get is reported, exits 1, and keeps the files',
      () async {
        expect(await init([], pubExit: 1), 1);

        expect(
          err.toString(),
          endsWith(
            'error: `flutter pub get` failed (exit 1)\n'
            '  fix what it reports, then run `flutter pub get` and '
            '`beak prepare`\n',
          ),
        );
        expect(exists('lib/admin_main.dart'), isTrue);
        expect(read('pubspec.yaml'), contains('beak:'));
      },
    );

    test('a generation failure exits 1', () async {
      write('lib/models/broken.dart', '''
import 'package:beak_core/beak_core.dart';

final class BrokenModel extends BeakModel {
  BrokenModel(this.table);
  @override
  final String table;
}
''');

      expect(await init([]), 1);
      expect(err.toString(), contains('Cannot generate'));
    });

    test('tells the user to start the panel with the entrypoint', () async {
      await init([]);

      expect(
        out.toString(),
        contains('flutter run -d chrome -t lib/admin_main.dart'),
      );
    });

    test(
      '--example points at migrate before dev, with no make:resource',
      () async {
        await init(['--example']);

        final String next = out.toString().split('  next:').last;
        expect(next, isNot(contains('beak make:resource')));
        expect(next.indexOf('beak migrate'), greaterThan(-1));
        expect(
          next.indexOf('beak dev'),
          greaterThan(next.indexOf('beak migrate')),
        );
        expect(
          next.indexOf('flutter run'),
          greaterThan(next.indexOf('beak dev')),
        );
      },
    );

    test('without --example the list starts from make:resource, then '
        'migrate, then dev', () async {
      await init([]);

      final String next = out.toString().split('  next:').last;
      final int resource = next.indexOf('beak make:resource');
      final int migrate = next.indexOf('beak migrate');
      final int dev = next.indexOf('beak dev');
      expect(resource, greaterThan(-1));
      expect(migrate, greaterThan(resource));
      expect(dev, greaterThan(migrate));
    });

    test('prints the strict analyzer flags it did not add', () async {
      await init(['--no-pub']);

      expect(out.toString(), contains('strict-casts: true'));
      expect(out.toString(), contains('strict-inference: true'));
      expect(out.toString(), contains('strict-raw-types: true'));
      expect(exists('analysis_options.yaml'), isFalse);
    });

    test('leaves analysis_options.yaml exactly as it was', () async {
      write(
        'analysis_options.yaml',
        'include: package:lints/recommended.yaml\n',
      );

      await init(['--no-pub']);

      expect(
        read('analysis_options.yaml'),
        'include: package:lints/recommended.yaml\n',
      );
      expect(out.toString(), contains('strict-casts: true'));
    });

    test('says nothing about flags the app already has', () async {
      write('analysis_options.yaml', '''
analyzer:
  language:
    strict-casts: true
    strict-inference: true
    strict-raw-types: true
''');

      await init(['--no-pub']);

      expect(out.toString(), isNot(contains('strict-casts')));
    });

    test('hands over to the agent files after preparing', () async {
      expect(await initCounting([]), 0);

      expect(refreshed, 1);
    });

    test(
      'the real hand-over writes the embedded block and CLAUDE.md',
      () async {
        expect(await init([]), 0);

        final String agents = read('AGENTS.md');
        expect(
          agents,
          startsWith('# My App\n\n<!-- BEGIN:beak-agent-rules -->'),
        );
        expect(
          agents,
          contains('This app contains a Beak $beakCliVersion admin panel'),
        );
        expect(agents, contains('flutter run -t lib/admin_main.dart'));
        expect(read('CLAUDE.md'), '@AGENTS.md\n');
        expect(
          out.toString(),
          contains('  agents     AGENTS.md created · CLAUDE.md created'),
        );
      },
    );

    test('does not refresh agent files without packages to read', () async {
      await initCounting(['--no-pub']);

      expect(refreshed, 0);
    });

    test('does not refresh agent files after a failure', () async {
      write('lib/models/broken.dart', '''
import 'package:beak_core/beak_core.dart';

final class BrokenModel extends BeakModel {
  BrokenModel(this.table);
  @override
  final String table;
}
''');

      expect(await initCounting([]), 1);
      expect(refreshed, 0);
    });
  });

  group('preconditions', () {
    test('a directory without a pubspec is not a project', () async {
      File('${root.path}/pubspec.yaml').deleteSync();

      expect(await init([]), 1);

      expect(
        err.toString(),
        'error: there is no pubspec.yaml here\n'
        '  run `beak init` in the root of your Flutter app\n',
      );
      expect(out.toString(), isEmpty);
      expect(exists('beak.yaml'), isFalse);
    });

    test('a pure Dart project is refused', () async {
      write('pubspec.yaml', 'name: cli_tool\ndependencies:\n  args: ^2.0.0\n');
      final before = snapshot();

      expect(await init([]), 1);

      expect(err.toString(), startsWith('error: Flutter projects only'));
      expect(snapshot(), before);
    });

    test('a pubspec that is not valid YAML is reported', () async {
      write('pubspec.yaml', 'name: [oops\n');

      expect(await init([]), 1);

      expect(
        err.toString(),
        startsWith('error: pubspec.yaml is not a valid pubspec\n'),
      );
    });

    test('a pubspec whose dependencies are not a mapping is refused', () async {
      write('pubspec.yaml', 'name: odd\ndependencies: nothing\n');

      expect(await init([]), 1);

      expect(err.toString(), contains('Flutter projects only'));
    });

    /// Both ways into a Serverpod project are named, so the bridge is not a
    /// dead end the admin-app message leaves behind.
    final serverpodHint = allOf(
      startsWith('error: this project belongs to a Serverpod workspace'),
      contains(
        'add the admin app to your Serverpod workspace '
        '(see the Serverpod section of the docs)',
      ),
      contains('client bridge'),
      contains('docs/serverpod/bridge/index.md'),
    );

    test('a project depending on serverpod is refused', () async {
      write(
        'pubspec.yaml',
        _flutterPubspec.replaceFirst(
          '  cupertino_icons: ^1.0.8\n',
          '  cupertino_icons: ^1.0.8\n  serverpod_flutter: 4.0.0\n',
        ),
      );
      final before = snapshot();

      expect(await init([]), 1);

      expect(err.toString(), serverpodHint);
      expect(snapshot(), before);
      expect(spawned, isEmpty);
    });

    test('a workspace with a serverpod member is refused', () async {
      write('pubspec.yaml', '$_flutterPubspec\nworkspace:\n  - acme_server\n');
      write(
        'acme_server/pubspec.yaml',
        'name: acme_server\nresolution: workspace\n'
            'dependencies:\n  serverpod: 4.0.0\n',
      );
      final before = snapshot();

      expect(await init([]), 1);

      expect(err.toString(), serverpodHint);
      expect(snapshot(), before);
    });

    test('a workspace member without serverpod is fine', () async {
      write('pubspec.yaml', '$_flutterPubspec\nworkspace:\n  - shared\n');
      write('shared/pubspec.yaml', 'name: shared\nresolution: workspace\n');

      expect(await init(['--no-pub']), 0);
    });

    test('a workspace member that is missing is skipped', () async {
      write('pubspec.yaml', '$_flutterPubspec\nworkspace:\n  - ghost\n');

      expect(await init(['--no-pub']), 0);
    });

    test('an app inside a serverpod workspace is refused', () async {
      Directory('${root.path}/acme_flutter').createSync();
      File('${root.path}/pubspec.yaml').writeAsStringSync(
        'name: acme\nenvironment:\n  sdk: ^3.11.0\n'
        'workspace:\n  - acme_server\n  - acme_flutter\n',
      );
      write(
        'acme_server/pubspec.yaml',
        'name: acme_server\nresolution: workspace\n'
            'dependencies:\n  serverpod: 4.0.0\n',
      );
      write(
        'acme_flutter/pubspec.yaml',
        _flutterPubspec.replaceFirst(
          'environment:',
          'resolution: workspace\nenvironment:',
        ),
      );
      final app = Directory('${root.path}/acme_flutter');
      final runner = createBeakRunner(
        BeakCliEnvironment(
          out: out,
          err: err,
          rootDirectory: app,
          now: () => DateTime.utc(2026),
          probe: (host, port) async => false,
        ),
      );

      expect(await runner.run(['init', '--no-pub']), 1);

      expect(err.toString(), serverpodHint);
      expect(File('${app.path}/beak.yaml').existsSync(), isFalse);
    });

    test('an app in a workspace without serverpod is fine', () async {
      Directory('${root.path}/app').createSync();
      File('${root.path}/pubspec.yaml').writeAsStringSync(
        'name: mono\nenvironment:\n  sdk: ^3.11.0\nworkspace:\n  - app\n',
      );
      write(
        'app/pubspec.yaml',
        _flutterPubspec.replaceFirst(
          'environment:',
          'resolution: workspace\nenvironment:',
        ),
      );
      final app = Directory('${root.path}/app');
      final runner = createBeakRunner(
        BeakCliEnvironment(
          out: out,
          rootDirectory: app,
          now: () => DateTime.utc(2026),
          probe: (host, port) async => false,
        ),
      );

      expect(await runner.run(['init', '--no-pub']), 0);
    });
  });

  group('usage errors', () {
    for (final args in [
      ['stray'],
      ['--beak-ref', 'main', '--beak-path', '../beak'],
      ['--beak-path', 'nowhere'],
      ['--entrypoint', 'main.dart'],
    ]) {
      test('${args.join(' ')} carries the full usage', () async {
        await expectLater(
          init(args),
          throwsA(
            isA<UsageException>().having(
              (error) => error.usage,
              'usage',
              allOf(
                startsWith('Add the Beak admin panel'),
                contains('Usage: beak init'),
                contains('Report what would be written'),
              ),
            ),
          ),
        );
      });
    }
  });

  test('a theme preset the pubspec lacks is a warning on stderr', () async {
    write('beak.yaml', 'theme:\n  preset: gabel\n');

    expect(await init(['--no-pub']), 0);

    expect(
      err.toString(),
      startsWith(
        'warning: beak.yaml sets theme.preset: gabel; add beak_theme_gabel '
        'to pubspec.yaml',
      ),
    );
    expect(out.toString(), isNot(contains('theme.preset')));
  });

  group('repair mode', () {
    const withBeak = '''
name: my_app
environment:
  sdk: ^3.11.0
dependencies:
  # Pinned by hand.
  beak:
    path: ../beak/packages/beak
  flutter:
    sdk: flutter
''';

    test('leaves the dependency alone and exits 0', () async {
      write('pubspec.yaml', withBeak);

      expect(await init(['--no-pub']), 0);

      expect(read('pubspec.yaml'), withBeak);
      expect(out.toString(), contains('already depends on beak'));
    });

    test('writes whatever is missing', () async {
      write('pubspec.yaml', withBeak);

      await init(['--no-pub']);

      expect(exists('beak.yaml'), isTrue);
      expect(exists('lib/admin_main.dart'), isTrue);
      expect(read('.gitignore'), contains('# BEGIN beak'));
    });

    test('recognises the dependency under any spelling', () async {
      write(
        'pubspec.yaml',
        withBeak.replaceFirst(
          '  beak:\n    path: ../beak/packages/beak\n',
          '  beak: ^0.9.0\n',
        ),
      );

      expect(await init(['--no-pub']), 0);

      expect(read('pubspec.yaml'), contains('beak: ^0.9.0'));
    });

    test('still prepares', () async {
      write('pubspec.yaml', withBeak);

      expect(await init([]), 0);

      expect(spawned, [
        ['flutter', 'pub', 'get'],
      ]);
      expect(exists('lib/beak/registry.g.dart'), isTrue);
    });
  });

  group('running it again', () {
    test('writes nothing', () async {
      expect(await init(['--example']), 0);
      final after = snapshot();
      out.clear();

      expect(await init(['--example']), 0);

      expect(snapshot(), after);
      expect(out.toString(), isNot(contains('created')));
      expect(out.toString(), isNot(contains('updated')));
    });

    test('writes nothing without the example either', () async {
      await init([]);
      final after = snapshot();

      await init([]);

      expect(snapshot(), after);
    });

    test('keeps choosing the entrypoint it chose the first time', () async {
      File('${root.path}/lib/main.dart').deleteSync();
      await init(['--no-pub']);
      final after = snapshot();

      // After the first run lib/main.dart is Beak's authored entrypoint, not
      // the app's own: the second run must not go looking for another file.
      await init(['--no-pub']);

      expect(snapshot(), after);
      expect(exists('lib/admin_main.dart'), isFalse);
    });
  });

  group('--dry-run', () {
    test('writes and spawns nothing, and says what it would do', () async {
      final before = snapshot();

      expect(await init(['--dry-run', '--example']), 0);

      expect(snapshot(), before);
      expect(spawned, isEmpty);
      final String text = out.toString();
      expect(text, contains('would add the beak dependency'));
      expect(text, contains('would create beak.yaml'));
      expect(text, contains('would create lib/admin_main.dart'));
      expect(text, contains('would create .gitignore'));
      expect(
        text,
        contains('would create lib/resources/notes/models/note.dart'),
      );
    });

    test('describes an update of a file that is there', () async {
      write('.gitignore', 'build/\n');
      write('beak.yaml', 'name: Acme\n');

      await init(['--dry-run']);

      expect(out.toString(), contains('would update .gitignore'));
      expect(out.toString(), contains('would update beak.yaml'));
    });

    test('in repair mode leaves out the dependency', () async {
      write(
        'pubspec.yaml',
        _flutterPubspec.replaceFirst(
          'dependencies:\n',
          'dependencies:\n  beak: ^0.9.0\n',
        ),
      );

      await init(['--dry-run']);

      expect(out.toString(), isNot(contains('would add the beak dependency')));
    });
  });
}
