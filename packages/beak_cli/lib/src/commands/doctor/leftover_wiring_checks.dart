import 'dart:io';

import '../../project/beak_project_config.dart';
import '../prepare_command.dart';
import 'beak_check.dart';

/// A warning for panel wiring that an earlier generated entrypoint left behind.
///
/// Once the entrypoint is the project's own, `beak prepare` stops writing the
/// panel config and the app widget, and would delete the ones on disk. Until
/// it runs they are files nobody imports that still have to compile.
List<BeakCheck> leftoverWiringChecks(Directory root, BeakProjectConfig config) {
  if (beakPanelWiringIsUsed(root, config)) {
    return const [];
  }
  final List<String> leftover = beakLeftoverPanelWiring(root);
  if (leftover.isEmpty) {
    return const [];
  }
  return [
    BeakCheck(
      status: BeakCheckStatus.warn,
      label:
          '${leftover.join(', ')} ${leftover.length == 1 ? 'is' : 'are'} '
          'left over from a generated entrypoint, and nothing imports '
          '${leftover.length == 1 ? 'it' : 'them'}',
      remedy: 'beak prepare',
    ),
  ];
}
