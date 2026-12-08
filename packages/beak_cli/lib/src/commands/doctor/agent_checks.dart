import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:pub_semver/pub_semver.dart';

import '../../agents/beak_agent_files.dart';
import '../../agents/beak_claude_md.dart';
import '../../agents/beak_docs_bundle.dart';
import '../../agents/beak_package_config.dart';
import '../../agents/beak_project_kind.dart';
import '../../agents/beak_skill_installer.dart';
import '../../agents/beak_workspace.dart';
import '../../project/beak_project_config.dart';
import '../../version.dart';
import 'beak_check.dart';

/// What a coding agent needs in the project, one check each.
///
/// The `agents` group: the managed block in `AGENTS.md` (present, current,
/// not damaged), the `CLAUDE.md` that makes Claude Code read it, the size
/// Codex will read of it, the docs bundle copied for the resolved Beak, the
/// skills installed, and whether this CLI is the one the project's Beak was
/// released with. All warnings: none of it stops the project from building.
/// Empty for a project that does not depend on Beak.
List<BeakCheck> agentChecks(
  Directory root, {
  required BeakProjectConfig config,
}) {
  final BeakProjectKind? kind = BeakProjectKind.detect(root, config: config);
  if (kind == null) {
    return const [];
  }
  final BeakAgentReport? report = syncAgentFiles(
    root,
    options: const BeakAgentOptions(check: true, installSkills: false),
  );
  if (report == null) {
    return const [];
  }
  final workspace = BeakWorkspace.locate(root);
  final BeakPackageConfig? packages = BeakPackageConfig.read(
    workspace.packageConfigFile,
  );
  final checks = <BeakCheck>[];

  if (config.agents.instructions == BeakAgentInstructions.none) {
    checks.add(
      _check(
        BeakCheckStatus.ok,
        'agent instructions are disabled in beak.yaml',
      ),
    );
  } else {
    for (final change in report.files.where((change) => !change.isClaude)) {
      checks.add(switch (change.action) {
        BeakFileAction.unchanged => _check(
          BeakCheckStatus.ok,
          '${change.label} has the Beak ${report.version} block',
        ),
        BeakFileAction.updated => _check(
          BeakCheckStatus.warn,
          '${change.label} has an out-of-date Beak block',
          remedy: 'beak prepare',
        ),
        _ => _check(
          BeakCheckStatus.warn,
          '${change.label} has no Beak block',
          remedy: 'beak agents',
        ),
      });
    }
    for (final problem in report.problems) {
      checks.add(
        _check(
          BeakCheckStatus.warn,
          problem,
          remedy: 'fix or delete the markers, then run `beak agents`',
        ),
      );
    }
  }

  final agentsMd = File(p.join(root.path, 'AGENTS.md'));
  if (agentsMd.existsSync()) {
    if (config.agents.instructions != BeakAgentInstructions.none) {
      checks.add(switch (BeakClaudeMd.pairing(root)) {
        BeakClaudePairing.paired => _check(
          BeakCheckStatus.ok,
          'CLAUDE.md reads AGENTS.md',
        ),
        BeakClaudePairing.unread => _check(
          BeakCheckStatus.warn,
          'AGENTS.md exists but no CLAUDE.md reads it, and Claude Code reads '
          'CLAUDE.md, not AGENTS.md',
          remedy: 'beak agents',
        ),
        BeakClaudePairing.brokenDotClaudeImport => _check(
          BeakCheckStatus.warn,
          '.claude/CLAUDE.md imports `@AGENTS.md`, which resolves next to '
          'that file',
          remedy: 'use `@../AGENTS.md`',
        ),
      });
    }
    final int kib = (agentsMd.lengthSync() / 1024).ceil();
    checks.add(
      kib <= 32
          ? _check(BeakCheckStatus.ok, 'AGENTS.md is $kib KiB')
          : _check(
              BeakCheckStatus.warn,
              'AGENTS.md is $kib KiB, and Codex reads only the first 32 KiB',
              remedy: 'move the detail into files AGENTS.md points to',
            ),
    );
  }

  checks
    ..add(_docsCheck(config, report, workspace))
    ..addAll(_skillChecks(installedSkills(workspace, packages)));

  final String? projectVersion =
      packages?.umbrella?.version ?? packages?.core?.version;
  if (projectVersion != null) {
    checks.add(_skewCheck(projectVersion));
  }
  return checks;
}

/// A check in the `agents` group.
BeakCheck _check(BeakCheckStatus status, String label, {String? remedy}) =>
    BeakCheck(
      status: status,
      label: label,
      remedy: remedy,
      group: BeakCheckGroup.agents,
    );

/// Whether the docs bundle in the workspace is the one the project resolved.
BeakCheck _docsCheck(
  BeakProjectConfig config,
  BeakAgentReport report,
  BeakWorkspace workspace,
) {
  if (!config.agents.docs) {
    return _check(BeakCheckStatus.ok, 'docs bundle is disabled in beak.yaml');
  }
  return switch (report.docs) {
    BeakDocsReady(:final status, :final version) => switch (status) {
      BeakDocsStatus.pending => _staleDocs(workspace, version),
      _ => _check(
        BeakCheckStatus.ok,
        'docs bundle for Beak $version is in ${BeakWorkspace.docsPath}',
      ),
    },
    BeakDocsUnavailable(:final reason) => _check(
      BeakCheckStatus.warn,
      'docs bundle unavailable: $reason',
      remedy: 'flutter pub get',
    ),
    null => _check(BeakCheckStatus.ok, 'docs bundle not checked'),
  };
}

/// The check for a docs copy that is missing or of another version.
BeakCheck _staleDocs(BeakWorkspace workspace, String resolvedVersion) {
  final manifest = File(p.join(workspace.docsDirectory.path, 'manifest.json'));
  String? copied;
  if (manifest.existsSync()) {
    try {
      if (jsonDecode(manifest.readAsStringSync()) case {
        'beak': final String version,
      }) {
        copied = version;
      }
    } on FormatException {
      copied = null;
    }
  }
  return copied == null
      ? _check(
          BeakCheckStatus.warn,
          'docs bundle not materialized in ${BeakWorkspace.docsPath}',
          remedy: 'beak docs',
        )
      : copied == resolvedVersion
      ? _check(
          BeakCheckStatus.warn,
          'docs bundle for Beak $copied is out of date: beak_core ships other '
          'pages under the same version',
          remedy: 'beak prepare',
        )
      : _check(
          BeakCheckStatus.warn,
          'docs bundle is Beak $copied but the project resolved Beak '
          '$resolvedVersion',
          remedy: 'beak prepare',
        );
}

/// Whether the installed [skills] are current, and which were edited locally.
List<BeakCheck> _skillChecks(List<BeakInstalledSkill> skills) {
  final outdated = <String>{
    for (final skill in skills)
      if (skill.status == BeakInstalledSkillStatus.outdated ||
          skill.status == BeakInstalledSkillStatus.orphaned)
        skill.name,
  };
  final edited = <String>{
    for (final skill in skills)
      if (skill.status == BeakInstalledSkillStatus.modified) skill.name,
  };
  final int count = {for (final skill in skills) skill.name}.length;
  return [
    if (outdated.isNotEmpty)
      _check(
        BeakCheckStatus.warn,
        'Beak skills out of date: ${(outdated.toList()..sort()).join(', ')}',
        remedy: 'beak agents',
      )
    else if (skills.isEmpty)
      _check(
        BeakCheckStatus.ok,
        'no Beak skills installed',
        remedy: 'optional: `beak agents` installs them',
      )
    else
      _check(
        BeakCheckStatus.ok,
        '$count Beak skill${count == 1 ? '' : 's'} installed, all current',
      ),
    if (edited.isNotEmpty)
      _check(
        BeakCheckStatus.ok,
        'Beak skills edited locally, kept as they are: '
        '${(edited.toList()..sort()).join(', ')}',
      ),
  ];
}

/// Whether this CLI shares a minor version with the project's Beak.
BeakCheck _skewCheck(String projectVersion) {
  final Version? project = _parse(projectVersion);
  final Version? cli = _parse(beakCliVersion);
  if (project == null ||
      cli == null ||
      (project.major == cli.major && project.minor == cli.minor)) {
    return _check(
      BeakCheckStatus.ok,
      'CLI $beakCliVersion matches project Beak $projectVersion',
    );
  }
  return _check(
    BeakCheckStatus.warn,
    'CLI $beakCliVersion, project Beak $projectVersion',
    remedy:
        'reactivate the CLI with `dart pub global activate --source git '
        'https://github.com/SimonErich/beak.git --git-path packages/beak_cli '
        '--git-ref v$projectVersion`',
  );
}

/// [version] as a semantic version, or `null` when it is not one.
Version? _parse(String version) {
  try {
    return Version.parse(version);
  } on FormatException {
    return null;
  }
}
