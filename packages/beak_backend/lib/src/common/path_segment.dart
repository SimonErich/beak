/// [segment] percent-decoded, or `null` when it is not valid
/// percent-encoding.
///
/// shelf_router hands a path parameter over still encoded. Decoding it
/// throws an [ArgumentError] for a truncated escape (`%2`, `%zz`) and a
/// [FormatException] for escapes whose bytes are not UTF-8 (`%FF`); either
/// way the segment names nothing, which the caller answers with a 404.
String? decodePathSegment(String segment) {
  try {
    return Uri.decodeComponent(segment);
  } on ArgumentError {
    return null;
  } on FormatException {
    return null;
  }
}
