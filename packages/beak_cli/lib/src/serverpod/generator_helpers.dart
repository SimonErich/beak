import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../naming.dart';
import '../project/beak_pubspec.dart';
import '../version.dart';
import 'generate_issue.dart';

/// The package name [pubspec] declares, or a [BeakGenerateException] when it
/// declares none: every generated import names it.
String packageNameOf(File pubspec) {
  if (BeakPubspec.parse(pubspec.readAsStringSync())?.name
      case final String name) {
    return name;
  }
  throw BeakGenerateException.single(
    pubspec.path,
    'pubspec.yaml needs a package `name:`.',
  );
}

/// The `UpperCamelCase` prefix of the generated names when `beak.yaml` sets
/// none: the definitions package's name without `_definitions`.
String generatedPrefixOf(String packageName) {
  final base = packageName.endsWith('_definitions')
      ? packageName.substring(0, packageName.length - '_definitions'.length)
      : packageName;
  return pascalCaseOf(base.replaceAll('-', '_'));
}

/// The inputs stamp `--check` and `beak doctor` compare: one hash over the
/// path and contents of every input of the run.
///
/// The inputs are [configFile], the server's `*.spy.yaml` models and
/// migrations under [serverRoot], the definition classes under [definitions]
/// (its generated parts and `src/generated/` excluded) and [labelFiles]. The
/// stamp also names the CLI version and the definitions [package].
String generateStampOf({
  required Directory root,
  required File configFile,
  required Directory serverRoot,
  required Directory definitions,
  required List<File> labelFiles,
  required String package,
}) {
  final generated = p.join(definitions.path, 'src', 'generated');
  final inputs = <String>[];
  for (final file in [
    configFile,
    for (final entity in serverRoot.listSync(recursive: true))
      if (entity is File &&
          (entity.path.endsWith('.spy.yaml') ||
              entity.path.endsWith('definition_project.json')))
        entity,
    for (final entity in definitions.listSync(recursive: true))
      if (entity is File &&
          entity.path.endsWith('.dart') &&
          !entity.path.endsWith('.beak.dart') &&
          !p.isWithin(generated, entity.path))
        entity,
    ...labelFiles,
  ]..sort((a, b) => a.path.compareTo(b.path))) {
    final path = p.relative(file.path, from: root.path);
    inputs.add(
      '${sha256.convert(utf8.encode(path)).toString()}:'
      '${sha256.convert(file.readAsBytesSync()).toString()}',
    );
  }
  final stamp = {
    'tool': 'beak generate',
    'beak': beakCliVersion,
    'package': package,
    'inputs': sha256.convert(utf8.encode(inputs.join('\n'))).toString(),
  };
  return '${const JsonEncoder.withIndent('  ').convert(stamp)}\n';
}

/// Whether the project at [root] configures `beak generate`.
bool hasServerpodGenerate(Directory root) {
  final file = File(p.join(root.path, 'beak.yaml'));
  if (!file.existsSync()) return false;
  try {
    final Object? yaml = loadYaml(file.readAsStringSync());
    return yaml is YamlMap &&
        yaml['serverpod'] is YamlMap &&
        yaml['generate'] is YamlMap;
  } on Object {
    // `beak prepare` reports a malformed config itself.
    return false;
  }
}
