import 'dart:io';

import '../../agents/beak_project_kind.dart';
import '../../cli_environment.dart';
import '../../introspect/beak_live_schema.dart';
import 'agent_checks.dart';
import 'authored_resource_checks.dart';
import 'beak_check.dart';
import 'database_checks.dart';
import 'generated_files_check.dart';
import 'leftover_wiring_checks.dart';
import 'migration_checks.dart';
import 'models_only_checks.dart';
import 'project_checks.dart';
import 'server_import_checks.dart';
import 'serverpod_checks.dart';
import 'web_scaffold_check.dart';

/// Runs every diagnostic against [environment], in report order.
///
/// Separate from the command so the checks can be asserted on directly.
/// [readSchema] reads the live schema for the drift check, and defaults to a
/// real connection.
///
/// A directory with no `pubspec.yaml` gets that one failure, and a package
/// of schema classes only the checks that apply to one. Everything else is a
/// check, never an exception: what is wrong with the project is the report.
Future<List<BeakCheck>> diagnose(
  BeakCliEnvironment environment, {
  BeakLiveSchemaReader readSchema = beakReadLiveSchema,
}) async {
  final Directory root = environment.rootDirectory;
  final File pubspec = environment.fileAt('pubspec.yaml');
  if (!pubspec.existsSync()) {
    return const [
      BeakCheck(
        status: BeakCheckStatus.fail,
        label: 'no pubspec.yaml: this is not a Dart project',
        remedy: 'run `beak create <name>` to scaffold one',
      ),
    ];
  }
  if (BeakProjectKind.isModelsOnly(root)) {
    return modelsOnlyChecks(root);
  }

  final (List<BeakCheck> checks, BeakDoctorProject? project) = projectChecks(
    root,
    pubspec,
  );
  if (project == null) {
    return checks;
  }
  checks.addAll(authoredResourceChecks(project));
  checks.addAll(schemaIssueChecks(project.schemaIssues, reported: checks));
  checks
    ..addAll(migrationImportChecks(root, project.packageName))
    ..add(generatedFilesCheck(root, expectedGeneratedFiles(project)))
    ..addAll(serverpodChecks(environment))
    ..addAll(leftoverWiringChecks(root, project.config))
    ..add(migrationCoverageCheck(project))
    ..add(webScaffoldCheck(root))
    ..addAll(
      serverImportChecks(
        root,
        packageName: project.packageName,
        entrypoint: project.config.panel.entrypoint,
      ),
    )
    ..addAll(await databaseChecks(environment, project, readSchema))
    ..addAll(agentChecks(root, config: project.config));
  return checks;
}
