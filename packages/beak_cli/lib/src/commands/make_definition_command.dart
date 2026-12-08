import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:path/path.dart' as p;

import '../cli_environment.dart';
import '../naming.dart';
import '../project/beak_project_config.dart';
import '../project/beak_pubspec.dart';
import '../serverpod/database_definition.dart';
import '../serverpod/definition_reader.dart';
import '../serverpod/definition_scaffold.dart';
import '../serverpod/generate_issue.dart';
import '../serverpod/generate_settings.dart';
import '../serverpod/spy_model.dart';
import '../serverpod/spy_reader.dart';
import 'command_arguments.dart';

/// Writes a new definition class from a Serverpod model.
///
/// The class is a read-only allowlist until its writes are opened: every
/// stored field is declared with Serverpod's type and nullability, relations
/// become `@BelongsTo`, `@HasOne` or `@HasMany`, timestamps and the version
/// are `@ReadOnly`, and Serverpod's `###` docs are copied. The class gets its
/// `part` directive so `beak generate` can write the model beside it.
///
/// ```console
/// $ beak make:definition Book --project apps/shop_admin
///   created apps/shop_admin/definitions/lib/src/catalog/book.dart
/// ```
final class MakeDefinitionCommand extends Command<int> {
  /// Creates the command against [environment].
  MakeDefinitionCommand(this.environment) {
    argParser
      ..addOption(
        'project',
        help: 'The panel package whose beak.yaml configures the run.',
        valueHelp: 'path',
      )
      ..addOption(
        'area',
        help: 'The definition area, when beak.yaml declares more than one.',
        valueHelp: 'name',
      );
  }

  /// The injected seams.
  final BeakCliEnvironment environment;

  @override
  String get name => 'make:definition';

  @override
  String get description =>
      'Write a read-only definition class from a Serverpod model.';

  @override
  String get invocation =>
      'beak make:definition <Model> [--project <path>] [--area <name>]';

  @override
  Future<int> run() async {
    final String name = upperCamelArgument(
      argResults,
      what: 'model',
      usage: usage,
    );
    final root = switch (argResults!.option('project')) {
      final String path => Directory(
        p.join(environment.rootDirectory.path, path),
      ),
      null => environment.rootDirectory,
    };
    final configFile = File(p.join(root.path, 'beak.yaml'));
    if (!configFile.existsSync()) {
      return environment.fail(
        'no beak.yaml in ${root.path}',
        hint: 'run this from the panel package, or pass --project <path>',
      );
    }
    final config = BeakProjectConfig.load(root);
    final serverpod = config.serverpod;
    final settings = config.generate;
    if (serverpod == null || settings == null) {
      return environment.fail(
        'beak.yaml needs serverpod: and generate: to scaffold a definition',
        hint:
            'add `serverpod:`, which says where the Serverpod server is, and '
            '`generate:` to beak.yaml',
      );
    }
    final serverRoot = Directory(
      p.normalize(p.join(root.path, serverpod.server)),
    );
    final project = SpyReader(serverRoot, serverpod).read();
    final spy = project.classes[name];
    if (spy == null) {
      return environment.fail(
        '$name is not a Serverpod model',
        hint:
            'name a `class:` declared in a *.spy.yaml file of the server at '
            '${serverRoot.path}',
      );
    }
    final definitions = Directory(
      p.normalize(p.join(root.path, settings.definitions)),
    );
    final definitionsPubspec = File(p.join(definitions.path, 'pubspec.yaml'));
    if (!definitionsPubspec.existsSync()) {
      return environment.fail(
        '${definitions.path} has no pubspec.yaml',
        hint:
            'generate.definitions names the pure-Dart package of definition '
            'classes',
      );
    }
    final String? definitionsPackage = BeakPubspec.readIn(definitions)?.name;
    if (definitionsPackage == null) {
      return environment.fail(
        '${definitionsPubspec.path} declares no package `name:`',
      );
    }
    final area = _areaOf(argResults!.option('area'), spy, settings);
    if (area == null) {
      return environment.fail(
        '${spy.path} has no area',
        hint:
            'pass --area <name>; the areas are '
            '${settings.areas.keys.join(', ')}',
      );
    }
    final issues = BeakIssueSink();
    final existing = readDefinitions(definitions, settings.definitions, issues);
    issues.throwIfAny();
    final database = DatabaseDefinition.read(serverRoot, serverpod.migrations);
    final docs = readSpyDocs(
      File(p.join(serverRoot.path, spy.path)).readAsStringSync(),
    );
    final String source;
    try {
      source = scaffoldDefinition(
        spy,
        project,
        database,
        area: area,
        package: definitionsPackage,
        libraryOf: {
          for (final definition in existing)
            definition.name: definition.library,
        },
        classDoc: docs.classDoc,
        fieldDocs: docs.fields,
      );
    } on DefinitionScaffoldException catch (error) {
      return environment.fail(error.message);
    }
    final path = p.join(
      definitions.path,
      'lib',
      'src',
      area,
      '${snakeCaseOf(name)}.dart',
    );
    if (File(path).existsSync()) {
      return environment.fail('$path already exists');
    }
    File(path)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(source);
    environment.out.writeln('  created $path');
    return 0;
  }

  String? _areaOf(
    String? requested,
    SpyClass spy,
    BeakGenerateSettings settings,
  ) {
    if (requested != null) {
      return settings.areas.containsKey(requested) ? requested : null;
    }
    if (settings.areas.length == 1) return settings.areas.keys.single;
    final parent = p.posix.basename(p.posix.dirname(spy.path));
    return settings.areas.containsKey(parent) ? parent : null;
  }
}
