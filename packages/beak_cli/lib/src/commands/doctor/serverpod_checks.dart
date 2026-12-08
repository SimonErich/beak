import '../../cli_environment.dart';
import '../../serverpod/generate_issue.dart';
import '../../serverpod/generator.dart';
import 'beak_check.dart';

/// Whether the admin `beak generate` writes from the Serverpod project is
/// current, in the `serverpod` group; empty for a project that does not
/// configure `beak generate`.
///
/// A server model, migration or definition class `beak generate` cannot use
/// is a failure of the diagnosis, not of the command: the report names it
/// beside every other check, and `--json` stays one document.
List<BeakCheck> serverpodChecks(BeakCliEnvironment environment) {
  if (!hasServerpodGenerate(environment.rootDirectory)) {
    return const [];
  }
  try {
    final BeakGenerateResult generated = runServerpodGenerate(
      environment,
      check: true,
    );
    return [
      BeakCheck(
        status: generated.isSuccess ? BeakCheckStatus.ok : BeakCheckStatus.fail,
        label: generated.isSuccess
            ? 'the generated Serverpod schema is up to date'
            : 'the generated Serverpod schema is stale',
        remedy: generated.isSuccess ? null : 'run `beak generate`',
        group: BeakCheckGroup.serverpod,
      ),
    ];
  } on BeakGenerateException catch (error) {
    return [
      BeakCheck(
        status: BeakCheckStatus.fail,
        label: 'beak generate: ${error.issues.first}',
        remedy: 'fix the server models, migration or definition classes',
        group: BeakCheckGroup.serverpod,
      ),
    ];
  }
}
