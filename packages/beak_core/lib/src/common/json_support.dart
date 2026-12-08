/// Internal strict-decoding helpers shared by `fromJson` constructors across
/// the package. Not exported by the barrel.
///
/// Every helper throws a [BeakConfigurationException] naming the decoding
/// `context` (the Beak type being decoded) so malformed wire input fails
/// loudly and precisely.
library;

import 'beak_exception.dart';

/// Returns the value stored under [key] in [json], throwing when the key is
/// absent.
Object? requireJsonKey(Map<String, Object?> json, String key, String context) {
  if (!json.containsKey(key)) {
    throw BeakConfigurationException(
      '$context JSON is missing the "$key" key.',
    );
  }
  return json[key];
}

/// Returns the string stored under [key] in [json], throwing when the key is
/// absent or not a string.
String requireJsonString(
  Map<String, Object?> json,
  String key,
  String context,
) => switch (requireJsonKey(json, key, context)) {
  final String value => value,
  final Object? other => throw BeakConfigurationException(
    '$context JSON key "$key" must be a string, got $other.',
  ),
};

/// Returns the boolean stored under [key] in [json], throwing when the key
/// is absent or not a boolean.
bool requireJsonBool(Map<String, Object?> json, String key, String context) =>
    switch (requireJsonKey(json, key, context)) {
      final bool value => value,
      final Object? other => throw BeakConfigurationException(
        '$context JSON key "$key" must be a boolean, got $other.',
      ),
    };

/// Returns the integer stored under [key] in [json], throwing when the key
/// is absent or not an integer.
int requireJsonInt(Map<String, Object?> json, String key, String context) =>
    switch (requireJsonKey(json, key, context)) {
      final int value => value,
      final Object? other => throw BeakConfigurationException(
        '$context JSON key "$key" must be an integer, got $other.',
      ),
    };

/// Returns the integer stored under [key] in [json], throwing when the key
/// is absent or holds neither an integer nor `null`.
int? requireJsonIntOrNull(
  Map<String, Object?> json,
  String key,
  String context,
) => switch (requireJsonKey(json, key, context)) {
  null => null,
  final int value => value,
  final Object other => throw BeakConfigurationException(
    '$context JSON key "$key" must be an integer or null, got $other.',
  ),
};

/// Returns the JSON object stored under [key] in [json], throwing when the
/// key is absent or not a JSON object.
Map<String, Object?> requireJsonMap(
  Map<String, Object?> json,
  String key,
  String context,
) => switch (requireJsonKey(json, key, context)) {
  final Map<String, Object?> value => value,
  final Object? other => throw BeakConfigurationException(
    '$context JSON key "$key" must be a JSON object, got $other.',
  ),
};

/// Returns the JSON object stored under [key] in [json], or `null` when the
/// key is absent or holds `null`. Throws when it holds anything else.
///
/// For keys where "absent" and "null" mean the same thing. Encoders still
/// write every key, so the wire format is unchanged; decoders merely stop
/// demanding that a hand-written request spell out the parts it does not
/// care about.
Map<String, Object?>? optionalJsonMap(
  Map<String, Object?> json,
  String key,
  String context,
) => switch (json[key]) {
  null => null,
  final Map<String, Object?> value => value,
  final Object other => throw BeakConfigurationException(
    '$context JSON key "$key" must be a JSON object or null, got $other.',
  ),
};

/// Returns the boolean stored under [key] in [json], or [orElse] when the key
/// is absent or holds `null`. Throws when it holds anything else.
bool optionalJsonBool(
  Map<String, Object?> json,
  String key,
  String context, {
  required bool orElse,
}) => switch (json[key]) {
  null => orElse,
  final bool value => value,
  final Object other => throw BeakConfigurationException(
    '$context JSON key "$key" must be a boolean, got $other.',
  ),
};

/// Returns the integer stored under [key] in [json], or [orElse] when the key
/// is absent or holds `null`. Throws when it holds anything else.
int optionalJsonInt(
  Map<String, Object?> json,
  String key,
  String context, {
  required int orElse,
}) => switch (json[key]) {
  null => orElse,
  final int value => value,
  final Object other => throw BeakConfigurationException(
    '$context JSON key "$key" must be an integer, got $other.',
  ),
};

/// Returns the list of JSON objects stored under [key] in [json], or an empty
/// list when the key is absent or holds `null`.
List<Map<String, Object?>> optionalJsonMapList(
  Map<String, Object?> json,
  String key,
  String context,
) => switch (json[key]) {
  null => const [],
  final Object value => requireJsonMapList(value, key, context),
};

/// Validates that [value] (stored under [key] in a [context] JSON object) is
/// a list of JSON objects and returns it typed.
List<Map<String, Object?>> requireJsonMapList(
  Object? value,
  String key,
  String context,
) {
  if (value is! List<Object?>) {
    throw BeakConfigurationException(
      '$context JSON key "$key" must be a list, got $value.',
    );
  }
  final maps = <Map<String, Object?>>[];
  for (final element in value) {
    if (element is! Map<String, Object?>) {
      throw BeakConfigurationException(
        '$context JSON key "$key" must contain only JSON objects, '
        'got $element.',
      );
    }
    maps.add(element);
  }
  return maps;
}

/// Returns the string stored under [key] in [json], or `null` when the key is
/// absent or holds `null`. Throws when it holds anything else.
String? optionalJsonString(
  Map<String, Object?> json,
  String key,
  String context,
) => switch (json[key]) {
  null => null,
  final String value => value,
  final Object other => throw BeakConfigurationException(
    '$context JSON key "$key" must be a string or null, got $other.',
  ),
};

/// Returns the list of strings stored under [key] in [json], throwing when
/// the key is absent, not a list, or holds anything but strings.
List<String> requireJsonStringList(
  Map<String, Object?> json,
  String key,
  String context,
) => _stringList(requireJsonKey(json, key, context), key, context);

/// Returns the list of strings stored under [key] in [json], or `null` when
/// the key is absent or holds `null`. Throws when it holds anything but a
/// list of strings.
List<String>? optionalJsonStringList(
  Map<String, Object?> json,
  String key,
  String context,
) => switch (json[key]) {
  null => null,
  final Object value => _stringList(value, key, context),
};

List<String> _stringList(Object? value, String key, String context) {
  if (value is! List<Object?>) {
    throw BeakConfigurationException(
      '$context JSON key "$key" must be a list, got $value.',
    );
  }
  return List.unmodifiable([
    for (final element in value)
      if (element is String)
        element
      else
        throw BeakConfigurationException(
          '$context JSON key "$key" must contain only strings, got $element.',
        ),
  ]);
}

/// Returns the field errors stored under [key] in [json]: a JSON object
/// mapping each field key to its list of messages. Throws when the key is
/// absent or the value has another shape.
Map<String, List<String>> requireJsonFieldErrors(
  Map<String, Object?> json,
  String key,
  String context,
) => _fieldErrors(requireJsonMap(json, key, context), key, context);

/// Returns the field errors stored under [key] in [json], or an empty map
/// when the key is absent or holds `null`. Throws when the value has another
/// shape than a JSON object of string lists.
Map<String, List<String>> optionalJsonFieldErrors(
  Map<String, Object?> json,
  String key,
  String context,
) => switch (optionalJsonMap(json, key, context)) {
  null => const {},
  final Map<String, Object?> errors => _fieldErrors(errors, key, context),
};

Map<String, List<String>> _fieldErrors(
  Map<String, Object?> errors,
  String key,
  String context,
) => Map.unmodifiable({
  for (final field in errors.keys)
    field: requireJsonStringList(errors, field, '$context "$key"'),
});
