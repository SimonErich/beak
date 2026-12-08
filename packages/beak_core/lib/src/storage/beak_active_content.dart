/// Which content types a browser renders as a document or runs as script.
library;

/// The content types a browser renders as a document or runs as script, so a
/// file stored and served under one of them could act in the origin that
/// serves it.
///
/// Storage drivers and upload routes use [isActive] to serve such a file as a
/// download instead of inline.
abstract final class BeakActiveContent {
  /// The lower-case media types, without parameters, that count as active.
  static const Set<String> types = {
    'text/html',
    'application/xhtml+xml',
    'image/svg+xml',
    'text/xml',
    'application/xml',
    'text/javascript',
    'application/javascript',
    'application/ecmascript',
    'text/ecmascript',
  };

  /// Whether [mimeType] names one of the [types], ignoring case, surrounding
  /// blanks and parameters such as `; charset=utf-8`.
  static bool isActive(String mimeType) =>
      types.contains(mimeType.split(';').first.trim().toLowerCase());
}
