import 'package:path/path.dart' as p;

import '../naming.dart';

/// The generated part path under the definitions package's `lib/`.
String definitionPartPath({required String area, required String name}) =>
    'src/generated/models/$area/${snakeCaseOf(name)}.beak.dart';

/// The `part` URI from a class library to its generated part.
String definitionPartUri({
  required String area,
  required String name,
  required String library,
}) => p.posix.relative(
  definitionPartPath(area: area, name: name),
  from: p.posix.dirname(library),
);
