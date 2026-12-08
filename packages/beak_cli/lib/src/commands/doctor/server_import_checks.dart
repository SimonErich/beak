import 'dart:io';

import '../../project/beak_project_config.dart';
import 'beak_check.dart';
import 'import_directives.dart';

/// Libraries that cannot run in a browser, because they reach `dart:io` and a
/// database driver.
const Set<String> _serverLibraries = {
  'package:beak/server.dart',
  'package:beak/migrations.dart',
};

/// Panel files that reach the server, one check each.
///
/// This is the failure the library split exists to prevent: the panel runs in
/// a browser and the server half imports `dart:io` and a database driver, so
/// one such import compiles fine and then fails at runtime — or takes the
/// server's ahead-of-time build down with it when the file is also reachable
/// from `bin/serve.dart`. An `export` of a server library reaches it just as
/// an `import` does, and the directives are read, not searched for, so the
/// quoting does not matter and a doc comment naming one is not an import.
///
/// Only files the panel actually reaches are checked. Membership is the
/// import graph, not the path: a project may keep server-side code anywhere
/// under `lib/` — an authored `lib/database_setup.dart` may migrate the host
/// system's own table and is imported by `bin/host.dart` alone. A path
/// allowlist would call that a failure, and miss a server import in a file
/// the panel does import.
List<BeakCheck> serverImportChecks(
  Directory root, {
  required String packageName,
  String? entrypoint,
}) {
  final Set<String>? reachable = _panelGraphOf(root, packageName, entrypoint);
  if (reachable == null) {
    // No panel entrypoint to protect. `beak prepare` writes one; until then
    // there is nothing to say.
    return const [];
  }

  final offenders = <String, String>{};
  for (final relative in reachable) {
    final file = File('${root.path}/$relative');
    if (!file.existsSync()) {
      continue;
    }
    final Set<String> uris = referencedUrisIn(file.readAsStringSync()).toSet();
    for (final library in _serverLibraries) {
      if (uris.contains(library)) {
        offenders[relative] = library;
        break;
      }
    }
  }
  if (offenders.isEmpty) {
    return const [
      BeakCheck(
        status: BeakCheckStatus.ok,
        label: 'no panel file imports the server',
      ),
    ];
  }
  return [
    for (final entry
        in offenders.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))
      BeakCheck(
        status: BeakCheckStatus.fail,
        label:
            '${entry.key} imports ${entry.value}, which cannot run on the '
            'web',
        remedy:
            'move the server-side part to lib/server.dart, or import '
            'package:beak/beak.dart instead',
      ),
  ];
}

/// Every project file the panel reaches, as `lib/`-rooted relative paths.
///
/// `null` when the project has no panel entrypoint at all. Walks this
/// package's own sources only: what `package:beak` does internally is the
/// framework's problem, and `melos run guard-web` covers it there.
///
/// The roots are the [entrypoint] `beak.yaml` names, or `lib/main.dart`, and
/// the generated app widget. In an app that embeds the panel `lib/main.dart`
/// is the app's own and is not part of the panel, so it is not a root.
Set<String>? _panelGraphOf(
  Directory root,
  String packageName,
  String? entrypoint,
) {
  // `lib/main.dart` is generated and often git-ignored, so fall back to the
  // root widget it is one line of.
  final roots = [
    entrypoint ?? BeakPanelSettings.defaultEntrypoint,
    'lib/beak/app.g.dart',
  ];
  final queue = <String>[
    for (final path in roots)
      if (File('${root.path}/$path').existsSync()) path,
  ];
  if (queue.isEmpty) {
    return null;
  }

  final seen = <String>{...queue};
  while (queue.isNotEmpty) {
    final String current = queue.removeLast();
    final file = File('${root.path}/$current');
    if (!file.existsSync()) {
      continue;
    }
    for (final uri in referencedUrisIn(file.readAsStringSync())) {
      final String? next = resolveWithinProject(
        uri,
        from: current,
        packageName: packageName,
      );
      if (next != null && seen.add(next)) {
        queue.add(next);
      }
    }
  }
  return seen;
}
