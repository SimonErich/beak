/// `beak generate`: reads a Serverpod project and its definition classes and
/// writes the admin models and the server's handler base classes.
library;

export 'generate_sync.dart' show beakGeneratedHeader;
export 'generator_helpers.dart' show hasServerpodGenerate;
export 'generator_run.dart' show BeakGenerateResult, runServerpodGenerate;
