import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:path/path.dart' as p;

import '../cli_environment.dart';
import '../field_spec.dart';
import '../naming.dart';
import '../project/beak_authored_main.dart';
import '../project/beak_project_config.dart';
import '../schema/beak_reserved_names.dart';
import '../templates.dart';
import 'command_arguments.dart';
import 'prepare_command.dart';

/// The `beak make:resource Name --fields ...` command.
///
/// Writes two files under [BeakCliEnvironment.rootDirectory], in the feature
/// folder of the resource's table: the annotated schema class at
/// `lib/resources/<plural>/models/<snake>.dart`, and the `BeakResource` class
/// presenting it at `lib/resources/<plural>/<snake>_resource.dart`. Then it
/// runs `beak prepare`, which derives the columns, the model, both sides of
/// every relationship, the panel wiring and the create-table migration from
/// the schema. `--fields` is written once, so there is no second place for
/// the field list to drift out of step. In a project whose `lib/main.dart`
/// is authored, it prints the line that registers the new class there.
/// Registered on the runner by `createBeakRunner`; run it rather than
/// constructing it directly.
///
/// ```console
/// $ beak make:resource Product \
///     --fields name:string,price:decimal,active:bool
/// ```
final class MakeResourceCommand extends Command<int> {
  /// Creates the command bound to [environment].
  MakeResourceCommand(this.environment) {
    argParser.addOption(
      'fields',
      help:
          'Comma-separated name:kind pairs '
          '(string|text|int|decimal|double|bool|datetime).',
      defaultsTo: '',
    );
  }

  /// The seams this command runs against.
  final BeakCliEnvironment environment;

  @override
  String get name => 'make:resource';

  @override
  String get description =>
      'Scaffold a resource: its schema class and its resource class.';

  @override
  String get invocation => 'beak make:resource <Name> [--fields name:kind,...]';

  /// The `UpperCamelCase` resource name argument, refused when the code
  /// generated for it uses that name for something else.
  String _resourceName() {
    final String resource = upperCamelArgument(
      argResults,
      what: 'resource',
      usage: usage,
    );
    if (BeakReservedNames.generatedCodeTypes.contains(resource)) {
      throw UsageException(
        '"$resource" cannot be the name of a resource: the code generated for '
        'it uses that name for something else. Try "${resource}Entry".',
        usage,
      );
    }
    return resource;
  }

  /// The parsed `--fields` specs.
  List<BeakFieldSpec> _fields() {
    try {
      return BeakFieldSpec.parseList(argResults?.option('fields') ?? '');
    } on FormatException catch (exception) {
      throw UsageException(exception.message, usage);
    }
  }

  @override
  Future<int> run() async {
    final String resource = _resourceName();
    final List<BeakFieldSpec> fields = _fields();
    final String snake = snakeCaseOf(resource);
    final String table = tableNameOf(resource);
    final String folder = 'lib/resources/$table';
    final String schemaPath = '$folder/models/$snake.dart';
    final String resourcePath = '$folder/${snake}_resource.dart';
    final BeakProjectConfig config = BeakProjectConfig.load(
      environment.rootDirectory,
    );
    // Before anything is written: a resource scaffolded into a directory that
    // is not a Beak project has nothing to generate it and nowhere to run.
    if (beakNotAProject(environment.rootDirectory, config)
        case final String reason) {
      return environment.fail(reason);
    }
    final String entrypoint = config.panel.entrypointPath;
    final File entrypointFile = environment.fileAt(entrypoint);
    // The panel's entrypoint is `lib/main.dart`, or the file `beak.yaml` names
    // in an app that embeds the panel; either is the project's own once Beak
    // did not write it.
    final String? entrypointSource = entrypointFile.existsSync()
        ? entrypointFile.readAsStringSync()
        : null;
    final bool authored =
        entrypointSource != null &&
        !entrypointSource.startsWith(BeakAuthoredMain.generatedMarker);
    for (final path in [schemaPath, resourcePath]) {
      if (environment.fileAt(path).existsSync()) {
        return environment.fail(
          '$path already exists',
          hint: 'pick another name, or edit it',
        );
      }
    }
    environment
      ..writeFile(schemaPath, generateSchemaClass(resource, fields))
      ..writeFile(
        resourcePath,
        generateResourceClass(
          className: '${resource}Resource',
          modelClass: '${resource}Model',
          modelImport: 'models/$snake.dart',
          table: table,
          authored: authored,
        ),
      );
    final int exitCode = runPrepare(environment).exitCode;
    if (entrypointSource != null && authored) {
      // `prepare` never touches an authored entrypoint, so the class is not
      // in the panel until someone adds it. Inside a `const` list a second
      // `const` is a lint, so the line matches where it will be pasted.
      final bool isConstantList = BeakAuthoredMain.parse(
        entrypointSource,
      ).resourcesAreConstant;
      final String importPath = p.posix.relative(
        resourcePath,
        from: p.posix.dirname(entrypoint),
      );
      environment.out
        ..writeln()
        ..writeln('  $entrypoint is yours; register the resource there:')
        ..writeln("    import '$importPath';")
        ..writeln(
          '    ${isConstantList ? '' : 'const '}${resource}Resource(),'
          '  // in resources: [...]',
        );
    }
    return exitCode;
  }
}
