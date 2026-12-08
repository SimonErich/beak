import 'dart:io';

import 'package:path/path.dart' as p;

import '../../project/beak_discovery.dart';
import '../../project/beak_emitters.dart';
import '../../schema/beak_schema_emitter.dart';
import '../../schema/beak_schema_reader.dart';
import 'beak_check.dart';
import 'generated_files_check.dart';
import 'import_directives.dart';

/// The diagnosis of a package that only holds schema classes.
///
/// It asks what applies there and nothing else: the schema classes read
/// cleanly, the generated parts and registry are current, and no file reaches
/// the server, the panel or Flutter, because the package is shared by a
/// server and an admin. There is no panel, entrypoint, `beak.yaml`, migration,
/// database or agent file to be missing.
List<BeakCheck> modelsOnlyChecks(Directory root) {
  final (schemas, schemaIssues) = BeakSchemaReader(root).readChecked();
  final BeakDiscovery discovery = BeakProjectScanner(root).scanModels(
    tablesByModelClass: {
      for (final schema in schemas) schema.modelClass: schema.table,
    },
  );
  final issues = <BeakDiscoveryIssue>[...schemaIssues, ...discovery.issues];
  final checks = <BeakCheck>[
    const BeakCheck(
      status: BeakCheckStatus.ok,
      label: 'models-only package: depends on beak_core, no app',
    ),
    BeakCheck(
      status: discovery.models.isEmpty
          ? BeakCheckStatus.warn
          : BeakCheckStatus.ok,
      label: discovery.models.isEmpty
          ? 'no models found under lib/'
          : 'discovered ${discovery.models.length} '
                '${discovery.models.length == 1 ? 'model' : 'models'}',
      remedy: discovery.models.isEmpty
          ? 'write a schema class annotated with @Resource under lib/'
          : null,
    ),
    for (final issue in issues)
      BeakCheck(
        status: BeakCheckStatus.fail,
        label: '${issue.path}: ${issue.message}',
      ),
  ];
  if (issues.isEmpty) {
    checks
      ..add(
        const BeakCheck(
          status: BeakCheckStatus.ok,
          label: 'schema classes read cleanly',
        ),
      )
      ..add(
        generatedFilesCheck(root, {
          for (final generated in BeakEmitters.modelsOnly(discovery))
            generated.path: generated.contents,
          for (final schema in schemas)
            BeakSchemaEmitter.partPathOf(schema): BeakSchemaEmitter.emit(
              schema,
              schemas,
            ),
        }),
      );
  } else {
    checks.add(
      const BeakCheck(
        status: BeakCheckStatus.ok,
        label: 'generated files not checked: fix the schema issues first',
      ),
    );
  }
  checks.addAll(_appImportChecks(root));
  return checks;
}

/// Prefixes of the libraries a package of schema classes must not import: the
/// app, the server, the panel and Flutter, none of which its consumers all
/// share.
const List<String> _appLibraryPrefixes = [
  'package:beak/',
  'package:beak_frontend/',
  'package:beak_backend/',
  'package:flutter/',
];

/// A check for each import in a models-only package that reaches the app.
///
/// The package is pure Dart, shared by a server and a web admin, so an import
/// of the panel, the server, Flutter or `dart:io` breaks one of them:
/// `dart:io` compiles on the web and only fails when it runs.
List<BeakCheck> _appImportChecks(Directory root) {
  final lib = Directory('${root.path}/lib');
  final offenders = <(String, String)>[];
  if (lib.existsSync()) {
    for (final entity in lib.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final String relative = p.posix.joinAll(
        p.split(p.relative(entity.path, from: root.path)),
      );
      for (final uri in referencedUrisIn(entity.readAsStringSync())) {
        if (uri == 'dart:io' ||
            _appLibraryPrefixes.any((prefix) => uri.startsWith(prefix))) {
          offenders.add((relative, uri));
        }
      }
    }
  }
  if (offenders.isEmpty) {
    return const [
      BeakCheck(
        status: BeakCheckStatus.ok,
        label: 'no file imports the server, the panel or Flutter',
      ),
    ];
  }
  offenders.sort(
    (a, b) => a.$1 == b.$1 ? a.$2.compareTo(b.$2) : a.$1.compareTo(b.$1),
  );
  return [
    for (final (path, uri) in offenders)
      BeakCheck(
        status: BeakCheckStatus.fail,
        label:
            '$path imports $uri, which a models-only package shared by a '
            'server and an admin must not reach',
        remedy: 'move that code to the app that uses these models',
      ),
  ];
}
