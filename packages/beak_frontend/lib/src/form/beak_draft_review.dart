import 'package:beak_core/beak_core.dart';

/// One proposed change in a draft's record graph, suitable for review screens.
final class BeakDraftChange {
  /// Describes a scalar change or a relationship membership change.
  const BeakDraftChange({
    required this.path,
    required this.label,
    required this.kind,
    this.before,
    this.after,
    this.column,
  });

  /// Stable graph path including local row identities.
  final String path;

  /// Human-readable model field or relationship label.
  final String label;

  /// Nature of the proposed change.
  final BeakDraftChangeKind kind;

  /// Metadata used for the panel's normal value formatting.
  final BeakColumn? column;

  /// Persisted value, redacted for password fields.
  final BeakValue? before;

  /// Proposed value, redacted for password fields.
  final BeakValue? after;
}

/// Change categories displayed in a review.
enum BeakDraftChangeKind {
  /// A field changed.
  update,

  /// A new related record will be created.
  create,

  /// An existing relationship will be detached.
  detach,

  /// An owned related record will be deleted.
  delete,
}

/// A server value and local value both changed since a draft's saved baseline.
final class BeakDraftConflict {
  /// Creates a conflict which must be resolved before submitting the form.
  const BeakDraftConflict({
    required this.path,
    required this.label,
    required this.original,
    required this.local,
    required this.remote,
    this.column,
  });

  /// Stable path used by the session to resolve this conflict.
  final String path;

  /// Field or record label shown by the conflict review.
  final String label;

  /// Metadata used for consistent currency, date and semantic formatting.
  final BeakColumn? column;

  /// Value when editing began.
  final BeakValue? original;

  /// User's proposed value.
  final BeakValue? local;

  /// Most recently fetched server value.
  final BeakValue? remote;
}

/// Where a field's current value comes from, as the form inspector shows it.
enum BeakFieldOrigin {
  /// A model value rule supplies it; see [BeakFieldExplanation.lifecycle].
  modelValue,

  /// A calculation over tracked fields derives it.
  derived,

  /// It still equals the persisted record.
  persisted,

  /// It was changed in this draft.
  draft,
}

/// Development diagnostics for a configured input. Values are intentionally
/// excluded so opening the inspector does not expose passwords or file bytes.
final class BeakFieldExplanation {
  /// Creates an inspection entry from compiled configuration and current state.
  const BeakFieldExplanation({
    required this.path,
    required this.label,
    required this.visible,
    required this.enabled,
    required this.origin,
    required this.dependencies,
    required this.validation,
    this.lifecycle,
    this.manuallyOverridden = false,
  });

  /// Stable field path in the draft graph.
  final String path;

  /// Input's effective label.
  final String label;

  /// Whether all enclosing visibility conditions permit display.
  final bool visible;

  /// Whether all editability and prerequisite conditions permit editing.
  final bool enabled;

  /// How the current value is supplied.
  final BeakFieldOrigin origin;

  /// The model value rule's lifecycle when [origin] is
  /// [BeakFieldOrigin.modelValue].
  final BeakValueLifecycle? lifecycle;

  /// Whether the user replaced the value the model value rule supplied.
  final bool manuallyOverridden;

  /// Tracked calculation and eligibility dependencies.
  final List<String> dependencies;

  /// Active validation rule descriptions and current errors.
  final List<String> validation;
}
