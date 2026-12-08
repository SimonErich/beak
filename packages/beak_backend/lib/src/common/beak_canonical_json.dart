import 'dart:convert';

/// Encodes [value], a JSON-shaped value, with the keys of every map sorted.
///
/// Two values that differ only in the order their keys were added encode to
/// the same text, so the text can be hashed or compared: a graph commit
/// hashes a save plan this way to tell a replay from a reused save id, and
/// the outbox compares a payload with the one stored under the same key.
String beakCanonicalJson(Object? value) => jsonEncode(_sorted(value));

Object? _sorted(Object? value) => switch (value) {
  final Map<String, Object?> map => {
    for (final key in map.keys.toList()..sort()) key: _sorted(map[key]),
  },
  final List<Object?> list => [for (final item in list) _sorted(item)],
  _ => value,
};
