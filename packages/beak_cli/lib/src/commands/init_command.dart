import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';
import 'package:yaml_edit/yaml_edit.dart';

import '../cli_environment.dart';
import '../project/beak_authored_main.dart';
import '../project/beak_discovery.dart';
import '../project/beak_emitters.dart';
import '../project/beak_project_config.dart';
import '../project/beak_pubspec.dart';
import '../project/beak_scaffold.dart';
import 'prepare_command.dart';

/// Brings the files a coding agent reads up to date after `beak init`.
///
/// Injected so `beak init` does not know how they are written: the agent
/// files are the concern of their own command, and this is the one place
/// `init` hands over to it.
typedef BeakAgentFilesRefresher =
    Future<void> Function(BeakCliEnvironment environment);

/// Adds Beak's admin panel to an existing Flutter app.
///
/// `beak create` starts a project where Beak owns the entrypoint. An app that
/// exists already cannot give up `lib/main.dart`, so `init` embeds the panel
/// next to it: a `beak` dependency, a `beak.yaml` that records where the
/// panel boots from, an authored entrypoint for it, and a `.gitignore` block
/// for what Beak generates. The app's own files are never rewritten, and the
/// panel starts with `flutter run -t <entrypoint>`.
///
/// Every step is idempotent and comment-preserving, so running it again
/// repairs whatever is missing and writes nothing else. It refuses what it
/// cannot do: a project that is not Flutter, and a Serverpod workspace, whose
/// admin belongs in the workspace.
///
/// ```console
/// $ cd my_app
/// $ beak init
///   updated pubspec.yaml (added the beak dependency)
///   created beak.yaml
///   created lib/admin_main.dart
///   created .gitignore
/// $ beak dev
/// $ flutter run -d chrome -t lib/admin_main.dart
/// ```
final class InitCommand extends Command<int> {
  /// Creates the command against [environment].
  ///
  /// [refreshAgentFiles] runs once at the end, after a successful `prepare`.
  InitCommand(this.environment, {BeakAgentFilesRefresher? refreshAgentFiles})
    : _refreshAgentFiles = refreshAgentFiles {
    argParser.addOption(
      'entrypoint',
      help:
          'The Dart file, directly under lib/, that boots the panel. '
          'Defaults to lib/main.dart when the app has none of its own, '
          'and lib/admin_main.dart otherwise.',
      valueHelp: 'path',
    );
    BeakDependency.addOptions(argParser);
    argParser
      ..addFlag(
        'example',
        help:
            'Also write a first schema class and its resource, a Note. Off '
            'by default here, on in `beak create`.',
      )
      ..addFlag(
        'pub',
        help: 'Run `flutter pub get` and `beak prepare` afterwards.',
        defaultsTo: true,
      )
      ..addFlag(
        'dry-run',
        help: 'Report what would be written without writing it.',
        negatable: false,
      );
  }

  /// The injected seams.
  final BeakCliEnvironment environment;

  final BeakAgentFilesRefresher? _refreshAgentFiles;

  /// Opens the block of `.gitignore` that Beak owns.
  static const String gitignoreBegin = '# BEGIN beak';

  /// Closes the block of `.gitignore` that Beak owns.
  static const String gitignoreEnd = '# END beak';

  /// The default entrypoint of an app whose `lib/main.dart` is its own.
  static const String adminEntrypoint = 'lib/admin_main.dart';

  /// A Dart file directly under `lib/`, the only place the entrypoint that
  /// `init` writes can import the app's files from by a short relative path.
  static final RegExp _entrypointShape = RegExp(r'^lib/[^/]+\.dart$');

  @override
  String get name => 'init';

  @override
  String get description =>
      'Add the Beak admin panel to an existing Flutter app.';

  @override
  String get invocation =>
      'beak init [--entrypoint <path>] [--beak-ref <ref> | --beak-path <dir>] '
      '[--[no-]example] [--[no-]pub] [--dry-run]';

  @override
  Future<int> run() async {
    if ((argResults?.rest ?? const []).isNotEmpty) {
      throw UsageException('beak init takes no arguments.', usage);
    }
    // Resolved against the app, where the path was typed and where the
    // pubspec it is written into sits.
    final BeakDependency dependency = BeakDependency.fromArguments(
      argResults,
      base: environment.rootDirectory,
      usage: usage,
    );
    final String? requestedEntrypoint = argResults?.option('entrypoint');
    if (requestedEntrypoint != null &&
        !_entrypointShape.hasMatch(requestedEntrypoint)) {
      throw UsageException(
        '--entrypoint must be a Dart file directly under lib/, such as '
        '$adminEntrypoint (got "$requestedEntrypoint").',
        usage,
      );
    }
    final bool example = argResults?.flag('example') ?? false;
    final bool dryRun = argResults?.flag('dry-run') ?? false;
    final bool pub = argResults?.flag('pub') ?? true;

    final Directory root = environment.rootDirectory;
    final pubspecFile = File(p.join(root.path, 'pubspec.yaml'));
    if (!pubspecFile.existsSync()) {
      return environment.fail(
        'there is no pubspec.yaml here',
        hint: 'run `beak init` in the root of your Flutter app',
      );
    }
    final String pubspecSource = pubspecFile.readAsStringSync();
    final BeakPubspec? pubspec = BeakPubspec.parse(pubspecSource);
    if (pubspec == null) {
      return environment.fail(
        'pubspec.yaml is not a valid pubspec',
        hint: 'fix it, then run `beak init` again',
      );
    }
    if (!pubspec.dependsOnFlutter) {
      return environment.fail(
        'Flutter projects only: this pubspec.yaml has no '
        '`flutter: sdk: flutter` dependency',
        hint: '`beak init` embeds a Flutter panel, so run it in a Flutter app',
      );
    }
    if (_belongsToServerpod(root, pubspec)) {
      return environment.fail(
        'this project belongs to a Serverpod workspace, and `beak init` does '
        'not embed Beak in one',
        hint: [
          'two other ways in:',
          '  the admin app: add the admin app to your Serverpod workspace '
              '(see the Serverpod section of the docs)',
          '  the client bridge: a panel over the endpoints you already have, '
              'wired by hand; see docs/serverpod/bridge/index.md',
        ].join('\n  '),
      );
    }

    final String? packageName = pubspec.name;
    if (packageName == null) {
      return environment.fail(
        'pubspec.yaml declares no package `name:`',
        hint: 'add one, then run `beak init` again',
      );
    }
    // Read before anything is written: a beak.yaml that cannot be understood
    // stops the command with nothing changed.
    final BeakProjectConfig config = BeakProjectConfig.load(root);
    final String? configured = config.panel.entrypoint;
    if (configured != null &&
        requestedEntrypoint != null &&
        configured != requestedEntrypoint) {
      return environment.fail(
        'beak.yaml already sets panel.entrypoint to $configured',
        hint:
            'change it there rather than passing --entrypoint '
            '$requestedEntrypoint',
      );
    }
    final String entrypoint =
        requestedEntrypoint ?? configured ?? _defaultEntrypoint(root);

    final bool alreadyDependsOnBeak = pubspec.dependencies.contains('beak');
    if (alreadyDependsOnBeak) {
      environment.out.writeln(
        '  this project already depends on beak; repairing what is missing',
      );
    } else {
      _addDependency(
        pubspecFile,
        pubspecSource,
        dependency: dependency,
        dryRun: dryRun,
      );
    }
    _writeBeakYaml(
      packageName: packageName,
      entrypoint: entrypoint,
      config: config,
      dryRun: dryRun,
    );
    _warnThemePackage(config, pubspecSource);
    _writeEntrypoint(
      entrypoint,
      config: config,
      example: example,
      dryRun: dryRun,
    );
    if (example) {
      _writeExample(dryRun: dryRun);
    }
    _writeGitignore(dryRun: dryRun);
    _recommendStrictAnalysis();

    if (dryRun) {
      return 0;
    }
    if (!pub) {
      environment.out
        ..writeln()
        ..writeln('  next: run `flutter pub get`, then `beak prepare`');
      return 0;
    }
    return _finish(entrypoint, example: example);
  }

  /// Resolves packages, generates the wiring, and hands over to the agent
  /// files.
  ///
  /// [example] is whether `--example` wrote a Note, which the steps printed
  /// after it start from.
  Future<int> _finish(String entrypoint, {required bool example}) async {
    final int pubExit = await environment.runInteractive('flutter', const [
      'pub',
      'get',
    ], workingDirectory: environment.rootDirectory.path);
    final BeakPrepareResult prepared = runPrepare(environment);
    if (pubExit != 0) {
      return environment.fail(
        '`flutter pub get` failed (exit $pubExit)',
        hint:
            'fix what it reports, then run `flutter pub get` and '
            '`beak prepare`',
      );
    }
    if (!prepared.isSuccess) {
      return BeakCliEnvironment.failureExitCode;
    }
    await _refreshAgentFiles?.call(environment);
    // Migrate before dev: the API serves the tables the migration creates,
    // and a first `beak dev` without them fails every request.
    environment.out
      ..writeln()
      ..writeln('  next:');
    if (!example) {
      environment.out.writeln(
        '    beak make:resource Product --fields name:string!',
      );
    }
    environment.out
      ..writeln('    beak migrate')
      ..writeln('    beak dev')
      ..writeln('    flutter run -d chrome -t $entrypoint');
    return 0;
  }

  /// The entrypoint for an app that names none: `lib/main.dart` while that
  /// file is absent or Beak's own, and a file beside it otherwise.
  static String _defaultEntrypoint(Directory root) {
    final main = File(p.join(root.path, BeakPanelSettings.defaultEntrypoint));
    final bool isFree =
        !main.existsSync() ||
        main.readAsStringSync().startsWith(BeakAuthoredMain.generatedMarker);
    return isFree ? BeakPanelSettings.defaultEntrypoint : adminEntrypoint;
  }

  /// Warns which package a `theme.preset` in an existing `beak.yaml` needs,
  /// when the pubspec does not have it yet.
  ///
  /// `init` adds `beak` itself and nothing else, and the preset's package
  /// comes from the same repository, so it names the entry to add rather
  /// than guessing at a ref or a path that may not match.
  void _warnThemePackage(BeakProjectConfig config, String pubspecSource) {
    final String? package = config.themePreset.package;
    if (package == null || config.themePreset.isAvailableIn(pubspecSource)) {
      return;
    }
    environment.err.writeln(
      'warning: beak.yaml sets theme.preset: ${config.themePreset.name}; add '
      '$package to pubspec.yaml next to beak (same git ref, '
      '`path: packages/$package`)',
    );
  }

  /// Adds the `beak` dependency to the pubspec, leaving the rest of it as it
  /// was.
  ///
  /// The entry is the one `beak create` writes, read back as YAML so the
  /// editor keeps its quoting.
  void _addDependency(
    File pubspecFile,
    String source, {
    required BeakDependency dependency,
    required bool dryRun,
  }) {
    if (dryRun) {
      environment.out.writeln(
        '  would add the beak dependency to pubspec.yaml',
      );
      return;
    }
    final editor = YamlEditor(source)
      ..update([
        'dependencies',
        'beak',
      ], loadYamlNode(dependency.pubspecEntry('beak')));
    pubspecFile.writeAsStringSync(editor.toString());
    environment.out.writeln(
      '  updated pubspec.yaml (added the beak dependency)',
    );
  }

  /// Writes `beak.yaml`, or adds the `panel` key to the one the app has.
  void _writeBeakYaml({
    required String packageName,
    required String entrypoint,
    required BeakProjectConfig config,
    required bool dryRun,
  }) {
    final file = File(p.join(environment.rootDirectory.path, 'beak.yaml'));
    if (!file.existsSync()) {
      _create('beak.yaml', _beakYaml(packageName, entrypoint), dryRun: dryRun);
      return;
    }
    if (config.panel.entrypoint != null) {
      return;
    }
    final String current = file.readAsStringSync();
    _update(
      'beak.yaml',
      loadYaml(current) is YamlMap
          ? (YamlEditor(
              current,
            )..update(['panel'], {'entrypoint': entrypoint})).toString()
          // An empty file, or one that is only comments, has no mapping to
          // edit: the key goes after what is there.
          : '$current${current.isEmpty || current.endsWith('\n') ? '' : '\n'}'
                'panel:\n  entrypoint: ${yamlScalar(entrypoint)}\n',
      dryRun: dryRun,
    );
  }

  /// Writes the authored entrypoint, unless the app already has that file.
  void _writeEntrypoint(
    String entrypoint, {
    required BeakProjectConfig config,
    required bool example,
    required bool dryRun,
  }) {
    final file = File(p.join(environment.rootDirectory.path, entrypoint));
    final bool isBeaks =
        file.existsSync() &&
        file.readAsStringSync().startsWith(BeakAuthoredMain.generatedMarker);
    if (file.existsSync() && !isBeaks) {
      environment.out.writeln('  $entrypoint already exists; left as it was');
      return;
    }
    if (!_entrypointShape.hasMatch(entrypoint)) {
      environment.err.writeln(
        'warning: $entrypoint does not exist and is not directly under lib/, '
        'so `beak init` cannot write it; create it yourself',
      );
      return;
    }
    final String source = BeakEmitters.authoredMain(
      config: config,
      discovery: example ? BeakNoteExample.discovery : const BeakDiscovery(),
    );
    if (isBeaks) {
      _update(entrypoint, source, dryRun: dryRun);
    } else {
      _create(entrypoint, source, dryRun: dryRun);
    }
  }

  /// Writes the Note schema class and its resource, the ones `beak create`
  /// writes, each unless it is there.
  void _writeExample({required bool dryRun}) {
    final files = {
      BeakNoteExample.schemaPath: BeakNoteExample.schemaSource,
      BeakNoteExample.resourcePath: BeakNoteExample.resourceSource,
    };
    for (final MapEntry(key: path, value: source) in files.entries) {
      if (File(p.join(environment.rootDirectory.path, path)).existsSync()) {
        environment.out.writeln('  $path already exists; left as it was');
      } else {
        _create(path, source, dryRun: dryRun);
      }
    }
  }

  /// Inserts the block of ignores for what Beak generates, once.
  void _writeGitignore({required bool dryRun}) {
    final file = File(p.join(environment.rootDirectory.path, '.gitignore'));
    if (!file.existsSync()) {
      _create('.gitignore', _gitignoreBlock, dryRun: dryRun);
      return;
    }
    final String current = file.readAsStringSync();
    if (current.contains(gitignoreBegin)) {
      return;
    }
    _update(
      '.gitignore',
      '$current${current.isEmpty || current.endsWith('\n') ? '' : '\n'}'
          '${current.isEmpty ? '' : '\n'}$_gitignoreBlock',
      dryRun: dryRun,
    );
  }

  /// Prints the analyzer flags Beak's files are written for, if the app does
  /// not set them.
  ///
  /// `analysis_options.yaml` is the app's; tightening it would change what the
  /// app's own code reports.
  void _recommendStrictAnalysis() {
    final file = File(
      p.join(environment.rootDirectory.path, 'analysis_options.yaml'),
    );
    final String current = file.existsSync() ? file.readAsStringSync() : '';
    const flags = ['strict-casts', 'strict-inference', 'strict-raw-types'];
    if (flags.every(current.contains)) {
      return;
    }
    environment.out
      ..writeln(
        '  analysis_options.yaml is yours, so Beak leaves it alone. Its files '
        'are written for these flags:',
      )
      ..writeln('    analyzer:')
      ..writeln('      language:');
    for (final flag in flags) {
      environment.out.writeln('        $flag: true');
    }
  }

  void _create(String path, String source, {required bool dryRun}) {
    if (dryRun) {
      environment.out.writeln('  would create $path');
    } else {
      environment.writeFile(path, source);
    }
  }

  void _update(String path, String source, {required bool dryRun}) {
    if (dryRun) {
      environment.out.writeln('  would update $path');
      return;
    }
    File(
      p.join(environment.rootDirectory.path, path),
    ).writeAsStringSync(source);
    environment.out.writeln('  updated $path');
  }

  /// The contents of a new `beak.yaml`: the opening `beak create` writes
  /// too, then the entrypoint the panel boots from.
  static String _beakYaml(String packageName, String entrypoint) =>
      '''
${beakYamlPreamble(packageName)}
panel:
  # This app keeps its own lib/main.dart, so `beak prepare` never writes it.
  # The panel boots from this file instead: flutter run -t $entrypoint
  entrypoint: ${yamlScalar(entrypoint)}
''';

  /// The block of `.gitignore` Beak owns: the lines `beak create` writes,
  /// less the generated `lib/main.dart`, since the app keeps its own.
  static final String _gitignoreBlock =
      '''
$gitignoreBegin
${beakGitignoreLines(ignoresMain: false)}$gitignoreEnd
''';

  /// Whether the project at [root] is part of a Serverpod workspace.
  ///
  /// It is when it depends on Serverpod itself, when a member of its own
  /// `workspace:` does, or when it is a member of a workspace above it that
  /// does. Only pubspecs are read: this decides whether Beak may embed
  /// itself, not how the workspace is laid out.
  static bool _belongsToServerpod(Directory root, BeakPubspec pubspec) {
    if (_dependsOnServerpod(pubspec) || _membersUseServerpod(root, pubspec)) {
      return true;
    }
    if (!pubspec.resolvesInWorkspace) {
      return false;
    }
    for (
      Directory parent = root.parent;
      parent.path != parent.parent.path;
      parent = parent.parent
    ) {
      final BeakPubspec? above = BeakPubspec.readIn(parent);
      if (above != null && above.isWorkspaceRoot) {
        return _dependsOnServerpod(above) ||
            _membersUseServerpod(parent, above);
      }
    }
    return false;
  }

  /// Whether a member of the workspace [pubspec] declares in [root] depends on
  /// Serverpod. A member that is missing or unreadable is skipped.
  static bool _membersUseServerpod(Directory root, BeakPubspec pubspec) =>
      pubspec.workspaceMembers.any((member) {
        final BeakPubspec? memberPubspec = BeakPubspec.readIn(
          Directory(p.join(root.path, member)),
        );
        return memberPubspec != null && _dependsOnServerpod(memberPubspec);
      });

  /// Whether [pubspec] depends on `serverpod` or one of its packages.
  static bool _dependsOnServerpod(BeakPubspec pubspec) => pubspec
      .dependencyNames
      .any((name) => name == 'serverpod' || name.startsWith('serverpod_'));
}
