import 'dart:async';

import 'package:args/command_runner.dart';

import '../cli_environment.dart';
import '../project/beak_dotenv.dart';
import '../project/beak_project_config.dart';
import 'prepare_command.dart';

/// Runs a Beak project's backend, after regenerating its wiring.
///
/// The panel is deliberately *not* spawned here. Proxying `flutter run`'s
/// interactive console — raw-mode stdin, interleaved ANSI, correct teardown on
/// Ctrl-C — is the fiddliest part of a dev server and the least testable, and
/// getting it subtly wrong costs more than it saves. `beak dev` regenerates,
/// serves the API, and prints the exact `flutter run` line to paste in a second
/// terminal, which is the part that actually needs automating.
///
/// In an app that embeds the panel, `beak.yaml`'s `panel.entrypoint` names
/// the file that boots it, and the printed line targets that file with `-t`.
///
/// ```console
/// $ beak dev
///   1 model · 0 resource classes · 0 screens · 0 overrides
///   generated  up to date (7 files)
///   panel      run this in another terminal:
///                flutter run -d chrome
///   api        starting…
/// ```
final class DevCommand extends Command<int> {
  /// Creates the command against [environment].
  ///
  /// [startupNoteDelay] is how long the server may take to listen before
  /// `beak dev` says that a first start compiles native code.
  DevCommand(
    this.environment, {
    this.startupNoteDelay = const Duration(seconds: 3),
  }) {
    argParser
      ..addOption(
        'device',
        abbr: 'd',
        help: 'Device the printed `flutter run` line targets.',
        defaultsTo: 'chrome',
      )
      ..addFlag(
        'serve',
        help: 'Start the API. Pass --no-serve to only regenerate.',
        defaultsTo: true,
      );
  }

  /// The injected seams (output sink, project directory, process runner).
  final BeakCliEnvironment environment;

  /// How long to wait for the server to listen before printing the note about
  /// the first start.
  final Duration startupNoteDelay;

  /// The port the server binds when nothing sets one.
  static const int _defaultPort = 8080;

  @override
  String get name => 'dev';

  @override
  String get description =>
      'Regenerate the wiring and serve the API for development.';

  @override
  Future<int> run() async {
    final BeakPrepareResult prepared = runPrepare(environment);
    if (!prepared.isSuccess) {
      return prepared.exitCode;
    }

    final String device = switch (argResults?['device']) {
      final String value => value,
      _ => 'chrome',
    };
    // An app that embeds the panel boots it from a file of its own, and
    // `flutter run` starts `lib/main.dart` unless told otherwise.
    final String? entrypoint = prepared.config.panel.entrypoint;
    environment.out
      ..writeln('  panel      run this in another terminal:')
      ..writeln(
        '               flutter run -d $device'
        '${entrypoint == null ? '' : ' -t $entrypoint'}',
      );

    if (argResults?['serve'] == false) {
      return 0;
    }

    environment.out.writeln('  api        starting…');
    var ended = false;
    final Timer note = Timer(startupNoteDelay, () async {
      final bool listening = await environment.probe(
        'localhost',
        _portOf(prepared.config),
      );
      if (!listening && !ended) {
        environment.out.writeln(
          '  api        still starting (the first run compiles native code, '
          '~30 s)',
        );
      }
    });
    final int exitCode = await environment.runInteractive('dart', const [
      'run',
      'bin/serve.dart',
    ], workingDirectory: environment.rootDirectory.path);
    ended = true;
    note.cancel();
    return exitCode;
  }

  /// The port the server will bind: `PORT` from the environment or `.env`,
  /// then `beak.yaml`, then Beak's default.
  int _portOf(BeakProjectConfig config) =>
      int.tryParse(
        BeakDotenv.resolve(
              environment.rootDirectory,
              processEnvironment: environment.processEnvironment,
            )['PORT'] ??
            '',
      ) ??
      config.server.port ??
      _defaultPort;
}
