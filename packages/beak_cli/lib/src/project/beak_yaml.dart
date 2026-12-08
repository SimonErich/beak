/// Reading `beak.yaml`: the document, its mappings and its scalars.
///
/// Every section of the file (`panel:`, `agents:`, `serverpod:`,
/// `generate:`, ...) is read with these, so a wrong value is refused with the
/// same words, naming the same dotted key, wherever it is written.
library;

import 'package:yaml/yaml.dart';

/// Thrown when `beak.yaml` cannot be understood: a syntax error, or a key or
/// value Beak does not accept.
///
/// Unknown keys are errors rather than silent no-ops: a typo in a config file
/// that quietly does nothing is worse than one that fails at generate time.
final class BeakProjectConfigException implements Exception {
  /// Creates a config failure described by [message].
  const BeakProjectConfigException(this.message);

  /// What is wrong, and how to fix it.
  final String message;

  @override
  String toString() => 'beak.yaml: $message';
}

/// [yamlSource] as a YAML document.
///
/// The scanner's exception carries a position but no idea which file it was
/// reading, and `beak prepare`, `eject` and `doctor` all end up here, so it is
/// translated once: 1-based, as an editor counts.
Object? loadBeakYaml(String yamlSource) {
  try {
    return loadYaml(yamlSource);
  } on YamlException catch (error) {
    throw BeakProjectConfigException(switch (error.span) {
      null => error.message,
      final span =>
        'line ${span.start.line + 1}, column ${span.start.column + 1}: '
            '${error.message}',
    });
  }
}

/// The value a YAML node holds, or [value] itself when it is not a node.
Object? _valueOf(Object? value) => value is YamlNode ? value.value : value;

/// [value] as a mapping, or a [BeakProjectConfigException] naming [context].
YamlMap requireYamlMap(Object? value, String context) {
  if (_valueOf(value) case final YamlMap map) {
    return map;
  }
  throw BeakProjectConfigException('$context must be a mapping.');
}

/// [value] as a mapping, or `null` when the key is not written.
YamlMap? optionalYamlMap(Object? value, String context) =>
    _valueOf(value) == null ? null : requireYamlMap(value, context);

/// Fails on every key of [map] that is not in [allowed], naming it with
/// [prefix] (`resources.products.`) in front.
void rejectUnknownYamlKeys(YamlMap map, Set<String> allowed, String prefix) {
  for (final key in map.keys) {
    final String name = '$key';
    if (!allowed.contains(name)) {
      throw BeakProjectConfigException(
        'unknown key "$prefix$name". Expected one of: '
        '${(allowed.toList()..sort()).join(', ')}.',
      );
    }
  }
}

/// A string value, or `null` when the key [key] is not written.
///
/// Refuses anything that is not a string, and a string of nothing but
/// spaces: no setting means "nothing", so an empty one is a mistake.
String? optionalYamlString(Object? value, String key) {
  final Object? raw = _valueOf(value);
  if (raw == null) {
    return null;
  }
  if (raw is! String) {
    throw BeakProjectConfigException('$key must be a string (got $raw).');
  }
  if (raw.trim().isEmpty) {
    throw BeakProjectConfigException('$key must not be empty.');
  }
  return raw;
}

/// A `true` or `false` value, or `null` when the key [key] is not written.
bool? optionalYamlBool(Object? value, String key) {
  final Object? raw = _valueOf(value);
  if (raw == null) {
    return null;
  }
  if (raw is bool) {
    return raw;
  }
  throw BeakProjectConfigException('$key must be true or false (got $raw).');
}

/// A relative path: no root, no backslash, no empty text. A trailing slash
/// is dropped.
String? optionalYamlPath(Object? value, String key) {
  final String? path = optionalYamlString(value, key);
  if (path == null) {
    return null;
  }
  if (path.startsWith('/') || path.contains(r'\')) {
    throw BeakProjectConfigException(
      '$key must be a relative path with forward slashes (got "$path").',
    );
  }
  return path.length > 1 && path.endsWith('/')
      ? path.substring(0, path.length - 1)
      : path;
}

/// A list of strings, or `null` when the key [key] is not written.
List<String>? optionalYamlStringList(Object? value, String key) {
  if (value == null) {
    return null;
  }
  if (value is! YamlList) {
    throw BeakProjectConfigException('$key must be a list of strings.');
  }
  return [
    for (final item in value)
      if (item is String && item.trim().isNotEmpty)
        item
      else
        throw BeakProjectConfigException(
          '$key must hold non-empty strings (got "$item").',
        ),
  ];
}

/// A list of relative paths, or `null` when the key [key] is not written.
List<String>? optionalYamlPathList(Object? value, String key) {
  final List<String>? paths = optionalYamlStringList(value, key);
  if (paths == null) {
    return null;
  }
  return [for (final path in paths) optionalYamlPath(path, key) ?? path];
}
