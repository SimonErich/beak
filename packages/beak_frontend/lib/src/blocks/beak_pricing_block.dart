part of 'beak_block.dart';

/// A data-bound pricing table: a plans model rendered on `OiPricingTable`,
/// with each plan's per-plan feature list drawn from a relation.
///
/// [nameField] and [priceField] head each plan card, [featuredField] flags
/// the recommended plan, and [descriptionField]/[ctaField] fill it in.
/// [yearlyPriceField] feeds the annual price (`OiPricingTable` models the
/// billing period itself, so there is no per-plan "period" field). When
/// [featuresRelation] and [featureLabelField] are bound, each plan's
/// eager-loaded feature records become its feature bullet list.
///
/// ```dart
/// BeakPricingBlock(
///   model: const PlanModel(),
///   nameField: PlanModel.name,
///   priceField: PlanModel.monthlyPrice,
///   featuredField: PlanModel.recommended,
///   featuresRelation: PlanModel.features.relation,
///   featureLabelField: FeatureModel.label,
/// );
/// ```
final class BeakPricingBlock extends BeakBlock {
  /// Creates a pricing block over the plans [model].
  const BeakPricingBlock({
    required this.model,
    required this.nameField,
    required this.priceField,
    this.yearlyPriceField,
    this.featuredField,
    this.descriptionField,
    this.ctaField,
    this.featuresRelation,
    this.featureLabelField,
    this.sortField,
    this.label = 'Pricing',
    this.currencySymbol = r'$',
    this.filter,
    super.span,
  });

  /// The plans model whose records become pricing cards.
  final BeakModel model;

  /// Field supplying each plan's name.
  final BeakScalarField<Object> nameField;

  /// Field supplying each plan's monthly price.
  final BeakScalarField<Object> priceField;

  /// Field supplying each plan's annual price, when bound.
  final BeakScalarField<Object>? yearlyPriceField;

  /// Boolean field flagging the recommended plan, when bound.
  final BeakScalarField<bool>? featuredField;

  /// Field supplying each plan's description, when bound.
  final BeakScalarField<Object>? descriptionField;

  /// Field supplying each plan's call-to-action label, when bound.
  final BeakScalarField<Object>? ctaField;

  /// The relation whose eager-loaded records list each plan's features.
  final BeakRelationship? featuresRelation;

  /// Field read for each feature record's bullet label.
  final BeakScalarField<Object>? featureLabelField;

  /// Field ordering the plans left-to-right, when bound.
  final BeakScalarField<Object>? sortField;

  /// Accessibility label for the table.
  final String label;

  /// Narrows the rows the block lists. A block reads one page of at most
  /// [BeakPagination.maxPerPage] rows, and says so beneath itself when the
  /// query matches more.
  final BeakFilter? filter;

  /// Currency prefix shown on prices.
  final String currencySymbol;
}
