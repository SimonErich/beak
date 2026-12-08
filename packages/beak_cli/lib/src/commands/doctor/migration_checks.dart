import 'dart:io';

import 'package:path/path.dart' as p;

import '../../schema/beak_migration_emitter.dart';
import 'beak_check.dart';
import 'import_directives.dart';
import 'project_checks.dart';

/// Whether every model Beak owns has a migration that creates its table.
///
/// A model with no table is a resource whose every endpoint fails, and the
/// failure surfaces as a database error at request time rather than as
/// anything a project could act on. Computed from the same emitter
/// `beak prepare` writes with, so the check and the generator cannot report
/// different things.
BeakCheck migrationCoverageCheck(BeakDoctorProject project) {
  if (project.schemaIssues.isNotEmpty) {
    // A schema that does not parse is already a failure of its own.
    return const BeakCheck(
      status: BeakCheckStatus.ok,
      label: 'migration coverage not checked: fix the schema issues first',
    );
  }
  final missing = BeakMigrationEmitter.missing(
    models: project.discovery.models,
    schemas: project.schemas,
    coveredTables: project.discovery.migratedTables,
    // Only the tables are read, never the timestamped file names.
    now: DateTime.utc(2026),
  );
  if (missing.isEmpty) {
    return const BeakCheck(
      status: BeakCheckStatus.ok,
      label: 'every model has a migration',
    );
  }
  return BeakCheck(
    status: BeakCheckStatus.fail,
    label:
        'no migration creates '
        '${missing.map((file) => file.table).join(', ')}',
    remedy: 'beak prepare',
  );
}

/// A failure for each import of a migration that names a file which is gone.
///
/// A create-table migration imports the schema file its model lives in, by a
/// relative path, so moving that file breaks the migration and with it the
/// whole project. The analyzer says so too, but doctor is the command that
/// answers "is this project all right", and a project that does not compile
/// is not.
List<BeakCheck> migrationImportChecks(Directory root, String packageName) {
  final directory = Directory(p.join(root.path, 'lib', 'migrations'));
  if (!directory.existsSync()) {
    return const [];
  }
  final broken = <BeakCheck>[];
  final files =
      directory
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final String from = p.posix.joinAll(
      p.split(p.relative(file.path, from: root.path)),
    );
    for (final uri in referencedUrisIn(file.readAsStringSync())) {
      final String? target = resolveWithinProject(
        uri,
        from: from,
        packageName: packageName,
      );
      if (target != null && !File(p.join(root.path, target)).existsSync()) {
        broken.add(
          BeakCheck(
            status: BeakCheckStatus.fail,
            label: '$from imports $uri, which does not exist',
            remedy:
                'point the import at the file, which may have moved; the '
                'migration does not compile until it does',
          ),
        );
      }
    }
  }
  return broken.isEmpty
      ? const [
          BeakCheck(
            status: BeakCheckStatus.ok,
            label: 'migrations import files that exist',
          ),
        ]
      : broken;
}
