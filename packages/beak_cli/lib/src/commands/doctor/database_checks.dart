import '../../cli_environment.dart';
import '../../introspect/beak_live_schema.dart';
import 'beak_check.dart';
import 'drift_checks.dart';
import 'project_checks.dart';

/// Whether the configured database is reachable, and whether it still
/// matches the schema classes.
///
/// Reachability is a warning rather than a failure: the panel and the
/// generator work fine without a database, and plenty of `doctor` runs happen
/// before one exists. [readSchema] reads the live schema for the drift
/// checks.
Future<List<BeakCheck>> databaseChecks(
  BeakCliEnvironment environment,
  BeakDoctorProject project,
  BeakLiveSchemaReader readSchema,
) async {
  final BeakDoctorProject(:root, :schemas, :schemaIssues) = project;
  final Set<String> createdTables = project.discovery.migratedTables;
  // No DATABASE_URL is the supported zero-setup default rather than a
  // misconfiguration, so it resolves to the same file the server would use
  // and is checked like any other database. Telling someone their working
  // project is wrong trains them to ignore this output.
  final Uri? configuredUrl = beakDatabaseUrlOf(
    root,
    processEnvironment: environment.processEnvironment,
  );
  final Uri url = configuredUrl ?? Uri.parse(defaultSqliteUrl);
  final bool isDefault = configuredUrl == null;
  final bool canDrift = schemaIssues.isEmpty && schemas.isNotEmpty;

  if (beakIsSqliteUrl(url)) {
    final String? file = beakSqliteFileOf(url);
    if (file == null) {
      // In-memory: it belongs to the process that opened it, so there is
      // nothing here to be out of step with, and nothing to probe.
      return const [
        BeakCheck(
          status: BeakCheckStatus.ok,
          label: 'database is in-memory SQLite, so nothing persists',
        ),
      ];
    }
    if (!beakSqliteFileExists(url, root)) {
      // Before the first migrate there is no file, and no schema that could
      // be out of step with the models.
      return [
        BeakCheck(
          status: BeakCheckStatus.ok,
          label: isDefault
              ? 'no DATABASE_URL: the default SQLite file is not created yet'
              : 'database is SQLite ($file), not created yet',
          remedy: 'beak migrate',
        ),
      ];
    }
    return [
      BeakCheck(
        status: BeakCheckStatus.ok,
        label: isDefault
            ? 'no DATABASE_URL: using the default SQLite file ($file)'
            : 'database is SQLite ($file)',
      ),
      if (canDrift)
        ...await driftChecks(url, readSchema, schemas, root, createdTables),
    ];
  }

  final int port = url.hasPort ? url.port : 5432;
  final bool reachable = await environment.probe(url.host, port);
  if (!reachable) {
    return [
      BeakCheck(
        status: BeakCheckStatus.warn,
        label: 'database unreachable at ${url.host}:$port',
        remedy: 'start it, or correct DATABASE_URL in .env',
      ),
    ];
  }
  return [
    BeakCheck(
      status: BeakCheckStatus.ok,
      label: 'database reachable at ${url.host}:$port',
    ),
    if (canDrift && beakCanReadSchema(url))
      ...await driftChecks(url, readSchema, schemas, root, createdTables),
  ];
}
