import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// A package's `pubspec.yaml`, as far as Beak reads one: its name, its
/// version, what it depends on, and the workspace it is part of.
///
/// Parsed as YAML, so `name: my_app # the admin` is `my_app` and
/// `name: 'my_app'` has no quotes. A value the file does not declare is
/// `null`: the caller decides what a pubspec without a name means, rather
/// than generating `package:` imports of a name nobody wrote.
///
/// ```dart
/// final BeakPubspec? pubspec = BeakPubspec.readIn(Directory.current);
/// final String? name = pubspec?.name;
/// ```
final class BeakPubspec {
  BeakPubspec._(this._document);

  /// The parsed mapping.
  final YamlMap _document;

  /// The file name a package's pubspec has.
  static const String fileName = 'pubspec.yaml';

  /// The pubspec in [directory], or `null` when there is none or it does
  /// not parse as a YAML mapping.
  static BeakPubspec? readIn(Directory directory) {
    final file = File(p.join(directory.path, fileName));
    return file.existsSync() ? parse(file.readAsStringSync()) : null;
  }

  /// [source] as a pubspec, or `null` when it is not YAML or not a mapping.
  static BeakPubspec? parse(String source) {
    try {
      return switch (loadYaml(source)) {
        final YamlMap document => BeakPubspec._(document),
        _ => null,
      };
    } on YamlException {
      return null;
    }
  }

  /// The package name in [directory]'s pubspec, or `null` when it has no
  /// readable pubspec or the pubspec declares no `name:`.
  static String? nameIn(Directory directory) => readIn(directory)?.name;

  /// The `name:` the pubspec declares, or `null` when it declares none.
  String? get name => _textAt('name');

  /// The `version:` the pubspec declares, or `null` when it declares none.
  String? get version => _textAt('version');

  /// The packages named under `dependencies:`.
  Set<String> get dependencies => _namesUnder('dependencies');

  /// The packages named under `dependencies:` and `dev_dependencies:`.
  Set<String> get dependencyNames => {
    ...dependencies,
    ..._namesUnder('dev_dependencies'),
  };

  /// Whether `dependencies:` holds `flutter: {sdk: flutter}`, which is what
  /// makes the package a Flutter app or library.
  bool get dependsOnFlutter => switch (_document['dependencies']) {
    {'flutter': {'sdk': 'flutter'}} => true,
    _ => false,
  };

  /// Whether the pubspec says `resolution: workspace`: it resolves as a
  /// member of a workspace above it.
  bool get resolvesInWorkspace => _document['resolution'] == 'workspace';

  /// The member paths `workspace:` lists (each may hold a `*`), or an empty
  /// list when the pubspec is not a workspace root.
  List<String> get workspaceMembers => switch (_document['workspace']) {
    final YamlList entries => [
      for (final entry in entries)
        if (entry is String) entry,
    ],
    _ => const [],
  };

  /// Whether the pubspec has a `workspace:` key at all.
  bool get isWorkspaceRoot => _document['workspace'] != null;

  /// The keys of the mapping at [section], or nothing when it is not one.
  Set<String> _namesUnder(String section) => {
    if (_document[section] case final YamlMap packages)
      for (final name in packages.keys) '$name',
  };

  /// The trimmed string at [key], or `null` when it is missing, empty or
  /// not a string.
  String? _textAt(String key) => switch (_document[key]) {
    final String text when text.trim().isNotEmpty => text.trim(),
    _ => null,
  };
}
