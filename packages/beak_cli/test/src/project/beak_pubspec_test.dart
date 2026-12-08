import 'dart:io';

import 'package:test/test.dart';

import '../../support/beak_cli_internals.dart';
import '../commands/prepare_command_test.dart'
    show environmentFor, noteModel, projectWith;

void main() {
  group('BeakPubspec', () {
    test('reads the name as YAML: a comment and quotes are not part of it', () {
      expect(BeakPubspec.parse('name: my_app # the admin\n')?.name, 'my_app');
      expect(BeakPubspec.parse("name: 'my_app'\n")?.name, 'my_app');
      expect(BeakPubspec.parse('name: "my_app"\n')?.name, 'my_app');
    });

    test('a pubspec without a name has none, rather than a made-up one', () {
      expect(BeakPubspec.parse('version: 1.0.0\n')?.name, isNull);
      expect(BeakPubspec.parse('name: 3\n')?.name, isNull);
      expect(BeakPubspec.parse('name: "  "\n')?.name, isNull);
    });

    test('a file that is not a YAML mapping is no pubspec', () {
      expect(BeakPubspec.parse('- a\n- b\n'), isNull);
      expect(BeakPubspec.parse('name: [unclosed\n'), isNull);
    });

    test(
      'nameIn reads the pubspec in a directory, null when there is none',
      () {
        final root = Directory.systemTemp.createTempSync('beak_pubspec_');
        addTearDown(() => root.deleteSync(recursive: true));
        expect(BeakPubspec.nameIn(root), isNull);
        File('${root.path}/pubspec.yaml').writeAsStringSync('name: shop\n');
        expect(BeakPubspec.nameIn(root), 'shop');
      },
    );

    test('reads the version, the dependencies and the workspace', () {
      final BeakPubspec? pubspec = BeakPubspec.parse('''
name: app
version: 1.2.3
resolution: workspace
workspace:
  - packages/*
  - 3
dependencies:
  flutter:
    sdk: flutter
  beak: any
dev_dependencies:
  test: any
''');
      expect(pubspec?.version, '1.2.3');
      expect(pubspec?.dependencies, {'flutter', 'beak'});
      expect(pubspec?.dependencyNames, {'flutter', 'beak', 'test'});
      expect(pubspec?.dependsOnFlutter, isTrue);
      expect(pubspec?.resolvesInWorkspace, isTrue);
      expect(pubspec?.isWorkspaceRoot, isTrue);
      expect(pubspec?.workspaceMembers, ['packages/*']);
    });

    test('a Dart package does not depend on Flutter', () {
      final BeakPubspec? pubspec = BeakPubspec.parse(
        'name: cli\ndependencies:\n  flutter: any\n',
      );
      expect(pubspec?.dependsOnFlutter, isFalse);
      expect(pubspec?.workspaceMembers, isEmpty);
      expect(pubspec?.isWorkspaceRoot, isFalse);
    });
  });

  test('prepare refuses a pubspec that declares no name instead of '
      'generating imports of a made-up package', () {
    final root = projectWith({
      'pubspec.yaml': 'dependencies:\n  beak: any\n',
      'lib/models/note.dart': noteModel,
    });
    final out = StringBuffer();

    final result = runPrepare(environmentFor(root, out: out));

    expect(result.isSuccess, isFalse);
    expect('$out', contains('declares no package `name:`'));
    expect(File('${root.path}/lib/beak/registry.g.dart').existsSync(), isFalse);
  });

  test('a commented package name generates imports of the package', () {
    final root = projectWith({
      'pubspec.yaml':
          'name: acme_admin # the admin\ndependencies:\n  beak: any\n',
      'lib/models/note.dart': noteModel,
    });

    final result = runPrepare(environmentFor(root));

    expect(result.isSuccess, isTrue, reason: '${result.discovery.issues}');
    expect(
      File('${root.path}/bin/serve.dart').readAsStringSync(),
      contains("import 'package:acme_admin/beak/server.g.dart';"),
    );
  });
}
