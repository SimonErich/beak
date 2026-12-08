import 'dart:io';

import '../../labels/project_label_loader.dart';
import '../../project/beak_authored_main.dart';
import '../../project/beak_discovery.dart';
import '../../schema/beak_migration_order.dart';
import '../../schema/beak_schema_emitter.dart';
import '../prepare_command.dart';
import 'beak_check.dart';
import 'project_checks.dart';

/// Whether every file in [expected], project-relative path to text, exists
/// under [root] with exactly that text.
///
/// Stale generated files are the one failure mode the hidden-entrypoint
/// design introduces, so the check names it explicitly rather than letting it
/// surface as a confusing compile error.
BeakCheck generatedFilesCheck(Directory root, Map<String, String> expected) {
  var missing = 0;
  var stale = 0;
  for (final MapEntry(key: path, value: contents) in expected.entries) {
    final file = File('${root.path}/$path');
    if (!file.existsSync()) {
      missing++;
    } else if (file.readAsStringSync() != contents) {
      stale++;
    }
  }
  if (missing == 0 && stale == 0) {
    return const BeakCheck(
      status: BeakCheckStatus.ok,
      label: 'generated files up to date',
    );
  }
  return BeakCheck(
    status: BeakCheckStatus.fail,
    label: 'generated files out of date ($missing missing, $stale stale)',
    remedy: 'beak prepare',
  );
}

/// Every file `beak prepare` writes for [project], project-relative path to
/// the text it writes there.
///
/// Empty while discovery has issues, because `prepare` writes nothing then.
/// An entrypoint on disk without [BeakAuthoredMain.generatedMarker] is the
/// project's own, which `prepare` never rewrites, so it is left out.
Map<String, String> expectedGeneratedFiles(BeakDoctorProject project) {
  final BeakDoctorProject(:root, :discovery, :schemas, :schemaIssues) = project;
  final expected = <String, String>{};
  if (discovery.issues.isNotEmpty) {
    return expected;
  }
  // The host registers migrations in the order `prepare` gave them, which is
  // not always the order of their names.
  final BeakDiscovery ordered = schemaIssues.isEmpty
      ? BeakMigrationOrder.orderedIn(
          discovery,
          tablesReferencedBy: BeakSchemaEmitter.foreignKeyTargets(schemas),
        )
      : discovery;
  for (final generated in beakGeneratedFiles(
    root: root,
    packageName: project.packageName,
    config: project.config,
    discovery: ordered,
  )) {
    final file = File('${root.path}/${generated.path}');
    if (!generated.isCommitted &&
        file.existsSync() &&
        !file.readAsStringSync().startsWith(BeakAuthoredMain.generatedMarker)) {
      continue;
    }
    expected[generated.path] = generated.contents;
  }
  // The part files too. They are not in `BeakEmitters.all`: the schema
  // emitter writes them a step earlier, before discovery can see the models
  // they declare, so they are compared here on their own.
  if (schemaIssues.isEmpty) {
    final labels = loadProjectLabels(
      root: root,
      settings: project.config.labels,
      schemas: schemas,
    ).labels;
    for (final schema in schemas) {
      expected[BeakSchemaEmitter.partPathOf(schema)] = BeakSchemaEmitter.emit(
        schema,
        schemas,
        labels: labels,
      );
    }
  }
  return expected;
}
