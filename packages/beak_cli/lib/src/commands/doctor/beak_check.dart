/// How a single check came out.
enum BeakCheckStatus {
  /// Everything is as it should be.
  ok,

  /// Worth knowing, but not blocking.
  warn,

  /// Broken; the project will not work until it is fixed.
  fail,
}

/// The family a [BeakCheck] belongs to; its [name] is the `group` that
/// `beak doctor --json` prints.
enum BeakCheckGroup {
  /// The managed agent files.
  agents,

  /// The generated Serverpod schema.
  serverpod,
}

/// One diagnostic, with the fix when there is one.
final class BeakCheck {
  /// Creates a check result.
  const BeakCheck({
    required this.status,
    required this.label,
    this.remedy,
    this.group,
  });

  /// Whether it passed.
  final BeakCheckStatus status;

  /// What was checked, and what was found.
  final String label;

  /// The command or edit that fixes it, when a fix exists.
  final String? remedy;

  /// The family of checks this belongs to, such as [BeakCheckGroup.agents], or `null` for
  /// the project checks.
  final BeakCheckGroup? group;

  /// This check as JSON, for `beak doctor --json`.
  Map<String, Object?> toJson() => {
    'status': status.name,
    'label': label,
    if (remedy case final String remedy) 'remedy': remedy,
    if (group case final BeakCheckGroup group) 'group': group.name,
  };
}
