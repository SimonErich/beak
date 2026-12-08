import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

/// The Beak packages under `packages/`: every `beak*` directory with a
/// pubspec. The vendored `worm*` packages keep their own version line.
List<Directory> _beakPackages() => [
  for (final entity in Directory('packages').listSync(followLinks: false))
    if (entity is Directory &&
        entity.uri.pathSegments
            .lastWhere((s) => s.isNotEmpty)
            .startsWith('beak') &&
        File('${entity.path}/pubspec.yaml').existsSync())
      entity,
]..sort((a, b) => a.path.compareTo(b.path));

/// The release version: `beakCliVersion`, which also names the git tag
/// `beak create` pins.
String _releaseVersion() {
  final source = File(
    'packages/beak_cli/lib/src/version.dart',
  ).readAsStringSync();
  final match = RegExp(
    r"const String beakCliVersion = '([^']+)';",
  ).firstMatch(source);
  if (match == null) {
    fail('packages/beak_cli/lib/src/version.dart declares no beakCliVersion.');
  }
  return match.group(1)!;
}

void main() {
  final version = _releaseVersion();
  final packages = _beakPackages();

  test('the Beak packages are found', () {
    expect(packages.length, greaterThanOrEqualTo(15));
  });

  test('every Beak pubspec declares the release version', () {
    final mismatched = {
      for (final package in packages)
        if (loadYaml(File('${package.path}/pubspec.yaml').readAsStringSync())
            case {'version': final Object? declared} when declared != version)
          package.path: declared,
    };
    expect(
      mismatched,
      isEmpty,
      reason: 'Beak packages are released in lockstep at $version.',
    );
  });

  test('every version constant in a Beak barrel equals the release', () {
    final pattern = RegExp(r"const String (beak\w*Version) = '([^']+)';");
    final mismatched = <String>[];
    for (final package in packages) {
      final lib = Directory('${package.path}/lib');
      if (!lib.existsSync()) {
        continue;
      }
      for (final file in lib.listSync().whereType<File>()) {
        if (!file.path.endsWith('.dart')) {
          continue;
        }
        for (final match in pattern.allMatches(file.readAsStringSync())) {
          if (match.group(2) != version) {
            mismatched.add('${file.path}: ${match.group(1)}');
          }
        }
      }
    }
    expect(mismatched, isEmpty, reason: 'The release is $version.');
  });

  test('every Beak package ships the root LICENSE unchanged', () {
    final license = File('LICENSE').readAsStringSync();
    final differing = [
      for (final package in packages)
        if (!File('${package.path}/LICENSE').existsSync() ||
            File('${package.path}/LICENSE').readAsStringSync() != license)
          package.path,
    ];
    expect(
      differing,
      isEmpty,
      reason: 'Run `melos run license-sync` to copy the root LICENSE.',
    );
  });
}
