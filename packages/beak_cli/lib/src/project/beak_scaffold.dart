/// What `beak create` and `beak init` both write into a project: the
/// dependency on Beak, the opening of `beak.yaml`, the `.gitignore` lines for
/// what Beak writes, and the `Note` example.
///
/// A project `beak create` starts and an app `beak init` embeds the panel in
/// get the same text wherever they get the same thing, so each piece is
/// written once, here.
library;

import 'dart:io';

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:yaml/yaml.dart';

import '../naming.dart';
import '../templates.dart';
import '../version.dart';
import 'beak_checkout.dart';
import 'beak_discovery.dart';
import 'beak_emitters.dart';
import 'beak_project_config.dart';

/// Where a project's Beak packages resolve from: git at a ref
/// ([BeakGitDependency]), or a local checkout ([BeakPathDependency]).
///
/// `--beak-ref` and `--beak-path` choose it, on `beak create` and
/// `beak init` alike.
///
/// ```dart
/// BeakDependency.addOptions(argParser);
/// final BeakDependency dependency = BeakDependency.fromArguments(
///   argResults,
///   base: environment.rootDirectory,
///   usage: usage,
/// );
/// final String entry = dependency.pubspecEntry('beak', indent: 4);
/// ```
sealed class BeakDependency {
  /// Creates a dependency source.
  const BeakDependency();

  /// Adds `--beak-ref` and `--beak-path` to [parser].
  static void addOptions(ArgParser parser) {
    parser
      ..addOption(
        'beak-ref',
        help: 'The git ref of Beak to depend on.',
        valueHelp: 'ref',
        defaultsTo: beakReleaseRef,
      )
      ..addOption(
        'beak-path',
        help:
            'Depend on a local Beak checkout, the repo root that holds '
            'packages/beak, instead of git. Use it when developing Beak '
            'itself.',
        valueHelp: 'dir',
      );
  }

  /// The dependency [results] asks for: the checkout `--beak-path` names,
  /// typed relative to [base], or git at `--beak-ref` otherwise.
  ///
  /// Throws a [UsageException] carrying [usage] when both are passed (a
  /// checkout replaces the git dependency, so a ref would silently mean
  /// nothing) and when `--beak-path` names no checkout.
  static BeakDependency fromArguments(
    ArgResults? results, {
    required Directory base,
    required String usage,
  }) {
    final String? typedPath = results?.option('beak-path');
    if (typedPath == null) {
      return BeakGitDependency(results?.option('beak-ref') ?? beakReleaseRef);
    }
    if (results?.wasParsed('beak-ref') ?? false) {
      throw UsageException(
        '--beak-ref pins the git dependency and --beak-path replaces it; '
        'pass one of them.',
        usage,
      );
    }
    return BeakPathDependency(
      resolveBeakCheckout(base, typedPath, usage: usage),
    );
  }

  /// The pubspec entry of the Beak package [package] (`beak`): the block
  /// that goes under `package:`, each line indented by [indent] spaces.
  String pubspecEntry(String package, {int indent = 0}) => [
    for (final line in _entryLines(package)) '${' ' * indent}$line\n',
  ].join();

  /// The lines of [pubspecEntry], unindented.
  List<String> _entryLines(String package);
}

/// Beak from its git repository, at [ref].
final class BeakGitDependency extends BeakDependency {
  /// Depends on Beak's repository at [ref].
  const BeakGitDependency(this.ref);

  /// Beak's repository.
  static const String url = 'https://github.com/SimonErich/beak.git';

  /// The git ref the dependency is pinned to: by default the release tag of
  /// this CLI, [beakReleaseRef].
  final String ref;

  @override
  List<String> _entryLines(String package) => [
    'git:',
    '  url: ${yamlScalar(url)}',
    '  ref: ${yamlScalar(ref)}',
    '  path: ${yamlScalar('packages/$package')}',
  ];
}

/// Beak from a local checkout at [checkoutRoot].
final class BeakPathDependency extends BeakDependency {
  /// Depends on the checkout whose repo root is [checkoutRoot].
  const BeakPathDependency(this.checkoutRoot);

  /// The absolute, normalised repo root of the checkout: the folder that
  /// holds `packages/beak`.
  final String checkoutRoot;

  @override
  List<String> _entryLines(String package) => [
    'path: ${yamlScalar('$checkoutRoot/packages/$package')}',
  ];
}

/// [value] as a YAML scalar: plain when it reads back as exactly [value],
/// and single-quoted otherwise.
///
/// Quoted are a path holding `: ` or ` #`, a ref such as `1.0` that would
/// read back as a number, and text with spaces at either end.
///
/// ```dart
/// yamlScalar('packages/beak'); // packages/beak
/// yamlScalar('/srv/my beak: #1'); // '/srv/my beak: #1'
/// ```
String yamlScalar(String value) =>
    _readsBackAs(value) ? value : "'${value.replaceAll("'", "''")}'";

/// Whether [value], read as YAML, is the string [value] itself.
bool _readsBackAs(String value) {
  try {
    return loadYaml(value) == value;
  } on YamlException {
    return false;
  }
}

/// The opening of a new `beak.yaml`: the comment saying every key is
/// optional, the panel's title from [packageName], and the API origin.
///
/// `beak create` and `beak init` each go on from here with the keys their
/// project needs.
String beakYamlPreamble(String packageName) =>
    '''
# Beak project configuration. Every key is optional: delete this file and
# Beak still boots, titling the panel after the package.
name: ${yamlScalar(titleOfName(packageName))}

api:
  # The origin the panel calls. Use `auto` to call the origin the panel was
  # served from, which is what a single-host deployment wants.
  baseUrl: ${BeakApiSettings.defaultBaseUrl}
''';

/// The `.gitignore` lines for what Beak writes into a project or keeps local
/// to it: the generated `bin/` entrypoints, `.env`, uploads under `storage/`
/// and the default SQLite database, each group under a comment saying why.
///
/// [ignoresMain] adds the generated `lib/main.dart` and the comment pointing
/// at `beak eject main`, for a project whose entrypoint Beak writes. Leaving
/// it out gives what `EjectCommand.withoutMainIgnore` leaves of those lines.
String beakGitignoreLines({required bool ignoresMain}) =>
    '''
# Beak writes these entrypoints at the paths `flutter run`, IDE run buttons
# and `dart compile exe` expect, and rewrites them on every `beak` command,
# so they are not worth reviewing.
${ignoresMain ? _mainIgnore : ''}/bin/serve.dart
/bin/migrate.dart

# Secrets
.env

# Uploads land here until BEAK_STORAGE_DRIVER points somewhere else.
/storage/

# The default SQLite database, so the first `beak dev` needs no setup. A real
# deployment sets DATABASE_URL and this file never appears.
/*.db
/*.db-journal
/*.db-wal
/*.db-shm
''';

/// The generated `lib/main.dart`, ignored until `beak eject main`.
const String _mainIgnore = '''
# `beak eject main` hands lib/main.dart over to you, and un-ignores it.
/lib/main.dart
''';

/// The example resource a new project can start from: a `Note` schema
/// class, the resource class that presents it, and what discovery finds in
/// them.
///
/// `beak create` writes it unless `--no-example`, and `beak init` with
/// `--example`. Both write these same files.
abstract final class BeakNoteExample {
  /// Where the schema class lives: the feature-folder layout every scaffold
  /// uses, `lib/resources/<plural>/models/<name>.dart`.
  static const String schemaPath = 'lib/resources/notes/models/note.dart';

  /// Where the resource class lives, beside the folder holding its schema.
  static const String resourcePath = 'lib/resources/notes/note_resource.dart';

  /// The `Note` schema class.
  static const String schemaSource = '''
import 'package:beak/beak.dart';
import 'package:beak/schema.dart';

part 'note.beak.dart';

/// A note.
///
/// Declared once. `beak prepare` generates the typed columns, the model, the
/// relationships (both sides), and a typed record view into `note.beak.dart`,
/// so there is no registry to edit.
@Resource(timestamps: true)
final class Note extends BeakSchema {
  /// What the note is called.
  ///
  /// Non-nullable, so it is required: the form validator, the API and the
  /// schema all derive that from the type rather than restating it.
  @Display()
  @Column(searchable: true, sortable: true, rules: [BeakMaxLength(255)])
  late final String title;

  /// The note itself.
  @Column(visibleOn: {BeakContext.form, BeakContext.detail})
  late final BeakText? body;

  /// Whether the note is pinned to the top of the list.
  @Column(filterable: true)
  late final bool pinned;
}
''';

  /// The resource class an authored entrypoint lists, formatted, presenting
  /// notes as the generated panel presents their default resource.
  static final String resourceSource = BeakEmitters.format(
    generateResourceClass(
      className: 'NoteResource',
      modelClass: 'NoteModel',
      modelImport: 'models/note.dart',
      table: 'notes',
      icon: 'fileText',
      navigationGroup: 'Content',
      authored: true,
    ),
  );

  /// What discovery finds in the two files: the model and the resource
  /// class an authored entrypoint imports and lists.
  static const BeakDiscovery discovery = BeakDiscovery(
    models: [
      BeakDiscoveredSymbol(
        name: 'NoteModel',
        importPath: 'resources/notes/models/note.dart',
        isConstructible: true,
        table: 'notes',
      ),
    ],
    resources: [
      BeakDiscoveredResource(
        className: 'NoteResource',
        importPath: 'resources/notes/note_resource.dart',
        isConst: true,
        modelClass: 'NoteModel',
      ),
    ],
  );
}
