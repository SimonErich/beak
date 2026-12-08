import 'dart:io';

import 'package:path/path.dart' as p;

import 'project/beak_emitters.dart';

/// A TCP reachability probe over a host and port.
///
/// Returns `true` when a connection to `host:port` succeeds within the
/// probe's timeout. Injected into [BeakCliEnvironment] so `beak doctor` can
/// be tested without touching the network — production uses
/// [BeakCliEnvironment.production], which probes with a real socket.
typedef BeakPortProbe = Future<bool> Function(String host, int port);

/// Runs an external command, returning its exit code.
///
/// Injected so commands that shell out — `beak create` calling
/// `flutter create` for the web scaffold, `beak dev` starting the server —
/// stay unit-testable without spawning real processes.
typedef BeakProcessRunner =
    Future<int> Function(
      String executable,
      List<String> arguments, {
      String? workingDirectory,
    });

/// The injectable seams every command runs against — the output sinks, the
/// target directory, the clock behind migration timestamps, and the network
/// probe behind `beak doctor`.
///
/// Injecting these keeps commands deterministic and side-effect-free under
/// test; production wiring lives in [BeakCliEnvironment.production].
///
/// ```dart
/// final env = BeakCliEnvironment(
///   out: StringBuffer(),
///   rootDirectory: Directory.systemTemp.createTempSync('beak'),
///   now: () => DateTime.utc(2026, 7, 3, 12),
///   probe: (host, port) async => false,
/// );
/// await createBeakRunner(env).run(['make:resource', 'Product']);
/// ```
final class BeakCliEnvironment {
  /// Creates an environment from explicit seams.
  ///
  /// [err] defaults to [out], so a test that records one sink sees every
  /// line. Prefer [BeakCliEnvironment.production] outside tests.
  BeakCliEnvironment({
    required this.out,
    StringSink? err,
    required this.rootDirectory,
    required this.now,
    required this.probe,
    BeakProcessRunner? runProcess,
    BeakProcessRunner? runInteractive,
    this.processEnvironment = const {},
  }) : err = err ?? out,
       runProcess = runProcess ?? _neverRunsProcesses,
       runInteractive = runInteractive ?? runProcess ?? _neverRunsProcesses;

  /// The sink command progress, generated-file logs and machine-readable
  /// output (`--json`, `--path`) are written to.
  final StringSink out;

  /// The sink errors and warnings are written to, so they never mix into
  /// output another program reads from [out].
  final StringSink err;

  /// The project directory generated files are written under, and the root
  /// `beak doctor` inspects.
  final Directory rootDirectory;

  /// The clock read once per command to build the migration timestamp
  /// prefix, so scaffolded migration names are reproducible under test.
  final DateTime Function() now;

  /// The reachability probe `beak doctor` uses to check Postgres and MinIO.
  final BeakPortProbe probe;

  /// Spawns external commands. Defaults to a runner that refuses to spawn
  /// anything, so a test that does not opt in cannot start a real process by
  /// accident.
  final BeakProcessRunner runProcess;

  /// Spawns an external command that talks to the person at the terminal.
  ///
  /// Its output goes straight to the terminal, as does its input, so the
  /// migrations report what they applied, the dev server logs its requests and
  /// `flutter pub get` shows its progress. [runProcess] is for commands whose
  /// output is noise. Falls back to [runProcess] when not given, so a test
  /// that records one runner sees every command.
  final BeakProcessRunner runInteractive;

  /// The variables the process was started with.
  ///
  /// Empty unless given, so a test never reads the machine's own environment;
  /// [BeakCliEnvironment.production] passes the real one. Settings are read
  /// through `BeakDotenv`, the way the server reads them: the project's `.env`
  /// under these, which win.
  final Map<String, String> processEnvironment;

  /// The exit code of a command that failed: [fail] returns it.
  static const int failureExitCode = 1;

  /// The default runner: reports the command it declined to run.
  static Future<int> _neverRunsProcesses(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
  }) async => 127;

  /// Creates the default environment: writes output to `stdout` and errors
  /// to `stderr`, generates under the current directory, reads the wall
  /// clock, and probes ports with a real 2-second TCP connect.
  ///
  /// ```dart
  /// final runner = createBeakRunner(BeakCliEnvironment.production());
  /// await runner.run(args);
  /// ```
  factory BeakCliEnvironment.production() => BeakCliEnvironment(
    out: stdout,
    err: stderr,
    rootDirectory: Directory.current,
    now: DateTime.now,
    processEnvironment: Platform.environment,
    runProcess: (executable, arguments, {workingDirectory}) async {
      final result = await Process.run(
        executable,
        arguments,
        workingDirectory: workingDirectory,
        runInShell: true,
      );
      return result.exitCode;
    },
    runInteractive: (executable, arguments, {workingDirectory}) async {
      final process = await Process.start(
        executable,
        arguments,
        workingDirectory: workingDirectory,
        runInShell: true,
        mode: ProcessStartMode.inheritStdio,
      );
      return process.exitCode;
    },
    probe: (host, port) async {
      try {
        final socket = await Socket.connect(
          host,
          port,
          timeout: const Duration(seconds: 2),
        );
        await socket.close();
        return true;
      } on Object {
        return false;
      }
    },
  );

  /// Reports why a command stopped, on [err], and returns
  /// [failureExitCode] so `return environment.fail(...)` ends the command.
  ///
  /// Writes `error: <message>`, then [hint] (what to do about it) indented
  /// on the next line, so every command's failures read the same way.
  ///
  /// ```dart
  /// if (!pubspec.existsSync()) {
  ///   return environment.fail(
  ///     'no pubspec.yaml here',
  ///     hint: 'run `beak create <name>` to start a project',
  ///   );
  /// }
  /// ```
  int fail(String message, {String? hint}) {
    err.writeln('error: $message');
    if (hint != null) {
      err.writeln('  $hint');
    }
    return failureExitCode;
  }

  /// The file at [path]: a relative [path] resolves under [rootDirectory].
  File fileAt(String path) =>
      File(p.isAbsolute(path) ? path : p.join(rootDirectory.path, path));

  /// Writes [content] to [path] under [rootDirectory], creating any missing
  /// parent directories, and logs a `created` line naming the path to [out].
  /// Overwrites an existing file at that path.
  void writeFile(String path, String content) {
    final File file = fileAt(path);
    file.parent.createSync(recursive: true);
    // Dart output goes through the same formatter the emitters use, so
    // `dart format --set-exit-if-changed` on a scaffolded project is a no-op
    // rather than a diff the user did not write.
    file.writeAsStringSync(
      path.endsWith('.dart') ? BeakEmitters.format(content) : content,
    );
    out.writeln('  created $path');
  }

  // --8<-- [start:prepareWriteIfChanged]
  /// Writes [contents] to [path] unless the file already holds exactly that,
  /// and says whether it wrote. A relative [path] resolves under
  /// [rootDirectory].
  ///
  /// Not touching a current file is what keeps `beak dev` from thrashing
  /// Flutter's file watcher.
  bool writeIfChanged(String path, String contents) {
    final File file = fileAt(path);
    if (file.existsSync() && file.readAsStringSync() == contents) {
      return false;
    }
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(contents);
    return true;
  }
  // --8<-- [end:prepareWriteIfChanged]
}
