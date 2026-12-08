part of 'beak_relationship.dart';

/// A parent-side to-one relationship: one record in [relatedTable] holds
/// [foreignKey] pointing back at this model.
///
/// Renders as a link to the related record; in forms the frontend maps the
/// intent to a searchable single-select.
///
/// ```dart
/// // A user's one profile row, which carries `profiles.user_id`.
/// static const profile = BeakHasOne(
///   key: 'profile',
///   label: 'Profile',
///   relatedTable: 'profiles',
///   displayColumnKey: 'headline',
///   foreignKey: 'user_id',
/// );
/// ```
///
/// It declares no `onDelete`: the foreign-key constraint lives on the related
/// table, so the related model's [BeakBelongsTo.onDelete] decides what
/// happens to the related row when this record is deleted.
final class BeakHasOne extends BeakChildRelationship {
  /// Creates a has-one relationship resolved via [foreignKey].
  const BeakHasOne({
    required super.key,
    required super.label,
    super.translations,
    required super.relatedTable,
    required super.displayColumnKey,
    required super.foreignKey,
    super.searchColumnKeys,
    super.displayTranslation,
    super.owned,
  });

  @override
  BeakRenderConfig get renderConfig =>
      const BeakRenderConfig.uniform(BeakRenderIntent.relationLink);

  @override
  BeakRelationCardinality get cardinality => BeakRelationCardinality.one;
}
