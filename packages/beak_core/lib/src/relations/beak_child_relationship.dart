part of 'beak_relationship.dart';

/// A parent-side relationship whose related rows hold [foreignKey] pointing
/// back at this model: a [BeakHasMany] or a [BeakHasOne].
///
/// Code that treats both the same way (resolving the child's foreign key,
/// asking whether the parent owns its children) matches this type instead of
/// the two leaves:
///
/// ```dart
/// if (relation case BeakChildRelationship(:final foreignKey, owned: true)) {
///   // an owned child row carries foreignKey
/// }
/// ```
sealed class BeakChildRelationship extends BeakRelationship {
  /// Creates a child relationship resolved via [foreignKey].
  const BeakChildRelationship({
    required super.key,
    required super.label,
    super.translations,
    required super.relatedTable,
    required super.displayColumnKey,
    required this.foreignKey,
    super.searchColumnKeys,
    super.displayTranslation,
    this.owned = false,
  });

  /// The column on the related table pointing back at this model's id.
  final String foreignKey;

  /// Whether the related rows belong exclusively to this parent, so an
  /// explicitly configured relationship editor may delete them.
  final bool owned;
}
