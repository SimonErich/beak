import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';

import '../support/beak_cli_internals.dart';

void main() {
  group('dartString', () {
    test('escapes a quote, a backslash, a dollar sign and line breaks', () {
      expect(
        dartString("it's C:\\temp \$HOME\nnext\rline"),
        r"'it\'s C:\\temp \$HOME\nnext\rline'",
      );
    });

    test('writes a literal that reads back as exactly the value', () {
      const value = "Owner's \\ \${report}\n\$x '' \r";
      final unit = parseString(
        content: 'const value = ${dartString(value)};',
      ).unit;
      final declaration = unit.declarations.single;
      final Expression? initializer = switch (declaration) {
        TopLevelVariableDeclaration(:final variables) =>
          variables.variables.single.initializer,
        _ => null,
      };
      expect(initializer, isA<SimpleStringLiteral>());
      expect(switch (initializer) {
        SimpleStringLiteral(:final value) => value,
        _ => null,
      }, value);
    });
  });
}
