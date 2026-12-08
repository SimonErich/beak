import 'dart:io';

import '../../project/beak_discovery.dart';
import '../../project/beak_project_config.dart';
import '../../project/beak_pubspec.dart';
import '../../project/beak_theme_preset.dart';
import '../../schema/beak_schema_ir.dart';
import '../../schema/beak_schema_reader.dart';
import '../prepare_command.dart';
import 'beak_check.dart';

/// The project the checks after [projectChecks] ask about: its package name,
/// its `beak.yaml`, what discovery found and its schema classes.
///
/// The schema classes are read once: the schema check, the generated-files
/// check, the migration check and the drift check all ask about the same
/// files, so they share one reading.
final class BeakDoctorProject {
  /// Creates the project from what was read of it.
  const BeakDoctorProject({
    required this.root,
    required this.packageName,
    required this.config,
    required this.discovery,
    required this.schemas,
    required this.schemaIssues,
  });

  /// The project directory.
  final Directory root;

  /// The `name:` of `pubspec.yaml`, which every generated `package:` import
  /// names.
  final String packageName;

  /// The parsed `beak.yaml`, or its defaults.
  final BeakProjectConfig config;

  /// The models, resources and migrations discovery found under `lib/`.
  final BeakDiscovery discovery;

  /// The schema classes that read cleanly.
  final List<BeakSchemaIr> schemas;

  /// Why the other schema classes could not be read.
  final List<BeakDiscoveryIssue> schemaIssues;
}

/// The checks of `pubspec.yaml`, `beak.yaml` and discovery, in report order,
/// and the project they read.
///
/// The project is `null` when a check stops the diagnosis: without a package
/// name no generated import can be compared, and a malformed `beak.yaml`
/// stops generation dead.
(List<BeakCheck>, BeakDoctorProject?) projectChecks(
  Directory root,
  File pubspec,
) {
  final BeakPubspec? document = BeakPubspec.parse(pubspec.readAsStringSync());
  // The umbrella is the supported dependency, but a project that predates it
  // — or that deliberately depends on the parts — is not broken, so accept
  // either rather than telling a working project it is wrong.
  final bool dependsOnBeak =
      document?.dependencyNames.any(
        const {'beak', 'beak_core', 'beak_frontend', 'beak_backend'}.contains,
      ) ??
      false;
  final checks = <BeakCheck>[
    BeakCheck(
      status: dependsOnBeak ? BeakCheckStatus.ok : BeakCheckStatus.fail,
      label: dependsOnBeak
          ? 'project depends on Beak'
          : 'project does not depend on beak',
      remedy: dependsOnBeak ? null : 'add beak to pubspec.yaml',
    ),
  ];
  final String? packageName = document?.name;
  if (packageName == null) {
    checks.add(
      const BeakCheck(
        status: BeakCheckStatus.fail,
        label: 'pubspec.yaml declares no package name',
        remedy: 'add `name: <your_package>` to pubspec.yaml',
      ),
    );
    return (checks, null);
  }

  // beak.yaml is optional, but a malformed one stops generation dead.
  final BeakProjectConfig config;
  try {
    config = BeakProjectConfig.load(root);
  } on BeakProjectConfigException catch (exception) {
    checks.add(
      BeakCheck(
        status: BeakCheckStatus.fail,
        label: 'beak.yaml: ${exception.message}',
        remedy: 'fix the key, or delete beak.yaml to use defaults',
      ),
    );
    return (checks, null);
  }
  checks.add(
    const BeakCheck(status: BeakCheckStatus.ok, label: 'beak.yaml parses'),
  );

  final BeakDiscovery discovery = BeakProjectScanner(root).scan();
  // Discovery's own issues, plus the ones only `beak.yaml` and discovery
  // together can see, such as a `resources:` key naming no table. `prepare`
  // refuses to generate on every one of them, so each is a failure here.
  for (final issue in [
    ...discovery.issues,
    ...beakConfigIssues(config, discovery),
    ...beakThemeIssues(config, discovery, root: root),
  ]) {
    checks.add(
      BeakCheck(
        status: BeakCheckStatus.fail,
        label: '${issue.path}: ${issue.message}',
      ),
    );
  }
  checks.add(
    BeakCheck(
      status: discovery.models.isEmpty
          ? BeakCheckStatus.warn
          : BeakCheckStatus.ok,
      label: discovery.models.isEmpty
          ? 'no models found under lib/'
          : 'discovered ${beakDiscoverySummary(discovery, root, config)}',
      remedy: discovery.models.isEmpty
          ? 'run `beak make:resource <Name>`, which writes a schema class '
                'under lib/resources/<plural>/models/'
          : null,
    ),
  );

  final (schemas, schemaIssues) = BeakSchemaReader(root).readChecked();
  return (
    checks,
    BeakDoctorProject(
      root: root,
      packageName: packageName,
      config: config,
      discovery: discovery,
      schemas: schemas,
      schemaIssues: schemaIssues,
    ),
  );
}

/// A failure for each schema class [issues] names, leaving out any whose
/// label a check in [reported] already carries.
///
/// `prepare` refuses to generate on these, so a project that has one is not
/// healthy. Discovery reads the same files and may already have named the
/// problem, and one problem is reported once.
List<BeakCheck> schemaIssueChecks(
  List<BeakDiscoveryIssue> issues, {
  required Iterable<BeakCheck> reported,
}) {
  final labels = {for (final check in reported) check.label};
  return [
    for (final issue in issues)
      if (labels.add('${issue.path}: ${issue.message}'))
        BeakCheck(
          status: BeakCheckStatus.fail,
          label: '${issue.path}: ${issue.message}',
        ),
  ];
}
