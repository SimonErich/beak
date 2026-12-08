import 'dart:io';

import '../../project/beak_authored_main.dart';
import 'beak_check.dart';
import 'project_checks.dart';

/// A warning for each resource class the authored entrypoint does not list.
///
/// The entrypoint is `lib/main.dart`, or the file `panel.entrypoint` names in
/// an app that embeds the panel. `beak prepare` never rewrites an entrypoint
/// the project owns, so a new `BeakResource` subclass reaches the panel only
/// once someone adds it to the `resources: [...]` list there, and forgetting
/// is silent: the class compiles, the resource simply never appears. A
/// generated entrypoint is wired by `beak prepare`, and one whose list cannot
/// be read statically (a variable, a spread of one) is not second-guessed.
List<BeakCheck> authoredResourceChecks(BeakDoctorProject project) {
  final String entrypoint = project.config.panel.entrypointPath;
  final file = File('${project.root.path}/$entrypoint');
  final String? source = file.existsSync() ? file.readAsStringSync() : null;
  final Set<String>? listed =
      source == null || source.startsWith(BeakAuthoredMain.generatedMarker)
      ? null
      : BeakAuthoredMain.parse(source).listedResources;
  if (listed == null || project.discovery.resources.isEmpty) {
    return const [];
  }
  final unlisted = [
    for (final resource in project.discovery.resources)
      if (!listed.contains(resource.className)) resource,
  ];
  if (unlisted.isEmpty) {
    return [
      BeakCheck(
        status: BeakCheckStatus.ok,
        label: '$entrypoint lists every resource class',
      ),
    ];
  }
  return [
    for (final resource in unlisted)
      BeakCheck(
        status: BeakCheckStatus.warn,
        label:
            '${resource.className} (lib/${resource.importPath}) is not listed '
            "in $entrypoint's resources: [...], so the panel never shows it",
        remedy:
            'add ${resource.className}() to the resources list in '
            '$entrypoint; `beak prepare` never rewrites an authored '
            'entrypoint',
      ),
  ];
}
