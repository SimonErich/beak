import 'package:meta/meta.dart';

import '../columns/beak_render_config.dart';
import '../localization/beak_labels.dart';
import '../context/beak_context.dart';
import '../context/beak_render_intent.dart';
import '../model/beak_display_label.dart';
import '../model/beak_translation_display.dart';
import '../query/beak_record.dart';
import 'beak_on_delete.dart';

part 'beak_belongs_to.dart';
part 'beak_belongs_to_many.dart';
part 'beak_child_relationship.dart';
part 'beak_has_many.dart';
part 'beak_has_one.dart';

/// How many related records a relationship resolves to.
enum BeakRelationCardinality {
  /// At most one related record (belongs-to, has-one).
  one,

  /// A list of related records (has-many, belongs-to-many).
  many,
}

/// A typed, ORM-neutral description of a relationship between two models.
///
/// Declared once on a `BeakModel` and consumed everywhere: the backend
/// eager-loads it by [key] (matching the worm relation name), pickers show
/// the related model's [displayColumnKey] and search its [searchColumnKeys],
/// and the frontend switches exhaustively over this sealed family to choose
/// the widget per surface.
@immutable
sealed class BeakRelationship {
  /// Creates a relationship named [key] pointing at [relatedTable].
  const BeakRelationship({
    required this.key,
    required String label,
    this.translations = const {},
    required this.relatedTable,
    required this.displayColumnKey,
    this.searchColumnKeys = const [],
    this.displayTranslation,
  }) : _label = label;

  /// Relation name; matches the relation name on the backing ORM model.
  final String key;

  final String _label;

  /// Human-readable label shown in tables, forms, and detail views, in the
  /// panel's [BeakLabels.language] when [translations] has it.
  String get label => BeakLabels.pick(translations, _label);

  /// The label by language code, written from the project's label files.
  final Map<String, String> translations;

  /// Physical table/collection name of the related model.
  final String relatedTable;

  /// Key of the related-model column that represents a record in pickers
  /// and links.
  final String displayColumnKey;

  /// Keys of related-model columns searched when picking a record.
  final List<String> searchColumnKeys;

  /// Where the related record's display text comes from, when it is a
  /// translation row rather than a column on the related model.
  final BeakTranslationDisplay? displayTranslation;

  /// The keys pickers actually search: [searchColumnKeys], falling back to
  /// the display column when none are declared.
  List<String> get effectiveSearchColumnKeys =>
      searchColumnKeys.isEmpty ? [displayColumnKey] : searchColumnKeys;

  /// The display label of a related [record] (its display column's value,
  /// empty when absent).
  String displayLabelOf(BeakRecord record) => readDisplayLabel(
    record,
    displayColumnKey: displayColumnKey,
    translation: displayTranslation,
  );

  /// The per-context render configuration of this relationship.
  BeakRenderConfig get renderConfig;

  /// The rendering hint for a given [context]. The frontend refines it per
  /// concrete relationship type (e.g. a form-context
  /// [BeakRenderIntent.relationLink] becomes a searchable single-select).
  BeakRenderIntent intentFor(BeakContext context) =>
      renderConfig.intentFor(context);

  /// Whether this relationship resolves to one record or many.
  BeakRelationCardinality get cardinality;
}
