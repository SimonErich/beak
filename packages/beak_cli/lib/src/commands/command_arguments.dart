import 'package:args/args.dart';
import 'package:args/command_runner.dart';

/// An `UpperCamelCase` Dart type name: `Product`, `AddStatusToProducts`.
final RegExp _upperCamel = RegExp(r'^[A-Z][A-Za-z0-9]*$');

/// The single `UpperCamelCase` name a `make:*` command takes as its
/// argument, such as the `Product` of `beak make:resource Product`.
///
/// Throws a [UsageException] carrying [usage] when there is not exactly one
/// argument, or it is not `UpperCamelCase`; [what] names it in the message
/// (`resource`, `migration`, `model`).
///
/// ```dart
/// final String name = upperCamelArgument(
///   argResults,
///   what: 'resource',
///   usage: usage,
/// );
/// ```
String upperCamelArgument(
  ArgResults? results, {
  required String what,
  required String usage,
}) {
  final List<String> rest = results?.rest ?? const [];
  if (rest case [final String name] when _upperCamel.hasMatch(name)) {
    return name;
  }
  throw UsageException(
    'Expected exactly one UpperCamelCase $what name.',
    usage,
  );
}
