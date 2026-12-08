/// Every URI [source] pulls in via `import`, `export` or `part`, in the
/// order the directives appear.
///
/// Line-based and directive-anchored, matching `tool/check_web_safe.dart`: a
/// URI inside a doc comment or a string constant is not an import, and the
/// quotes may be single or double.
List<String> referencedUrisIn(String source) {
  final uris = <String>[];
  for (final line in source.split('\n')) {
    final String trimmed = line.trim();
    final bool isDirective =
        trimmed.startsWith('import ') ||
        trimmed.startsWith('export ') ||
        trimmed.startsWith('part ');
    if (!isDirective || trimmed.startsWith('part of ')) {
      continue;
    }
    if (RegExp("""['"]([^'"]+)['"]""").firstMatch(trimmed) case final match?) {
      uris.add(match.group(1)!);
    }
  }
  return uris;
}

/// [uri] as a project-relative path, or `null` when it leaves the project.
///
/// [from] is the project-relative path of the file the directive is in. A
/// `package:` URI naming this project ([packageName]) resolves back into
/// `lib/`; a URI naming anything else is a dependency, and stops the walk:
/// what `package:beak` does internally is the framework's problem, checked
/// there by `melos run guard-web`.
String? resolveWithinProject(
  String uri, {
  required String from,
  required String packageName,
}) {
  if (uri.startsWith('dart:')) {
    return null;
  }
  if (uri.startsWith('package:')) {
    final String withoutScheme = uri.substring('package:'.length);
    final int slash = withoutScheme.indexOf('/');
    if (slash < 0 || withoutScheme.substring(0, slash) != packageName) {
      return null;
    }
    return 'lib/${withoutScheme.substring(slash + 1)}';
  }
  // Relative, so resolve against the importing file's directory.
  final List<String> segments = from.split('/')..removeLast();
  for (final part in uri.split('/')) {
    if (part == '.') {
      continue;
    }
    if (part == '..') {
      if (segments.isEmpty) {
        return null;
      }
      segments.removeLast();
    } else {
      segments.add(part);
    }
  }
  return segments.join('/');
}
