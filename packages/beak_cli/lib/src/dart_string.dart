/// A single-quoted Dart string literal holding exactly [value].
///
/// Every generated literal built from text a project wrote (a `beak.yaml`
/// title, a label, a Serverpod default) goes through this, so a value such
/// as `Owner's $ report` or one spanning two lines cannot end the literal
/// early, interpolate, or break the file.
///
/// ```dart
/// dartString("Owner's \$ report"); // r"'Owner\'s \$ report'"
/// ```
String dartString(String value) {
  final String escaped = value
      .replaceAll(r'\', r'\\')
      .replaceAll("'", r"\'")
      .replaceAll(r'$', r'\$')
      .replaceAll('\n', r'\n')
      .replaceAll('\r', r'\r');
  return "'$escaped'";
}
