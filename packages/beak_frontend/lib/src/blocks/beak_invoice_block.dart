part of 'beak_block.dart';

/// A composed invoice document: a header (logo + from/to blocks), a
/// line-items table, and a totals column.
///
/// obers_ui has no invoice widget, so this block composes existing pieces —
/// `OiImage`, `OiKeyValue`, and a reused [BeakTableBlock] — rather than
/// wrapping one. The invoice record ([model] + [recordId]) supplies the
/// header and total fields; [lineItemsModel] supplies the itemized rows,
/// scoped to this invoice through [lineItemsForeignKey].
///
/// ```dart
/// BeakInvoiceBlock(
///   model: const InvoiceModel(),
///   recordId: 'inv-1001',
///   logoField: InvoiceModel.logoUrl,
///   fromFields: [
///     InvoiceModel.fromName,
///     InvoiceModel.fromAddress,
///   ],
///   toFields: [InvoiceModel.toName, InvoiceModel.toAddress],
///   lineItemsModel: const InvoiceLineModel(),
///   lineItemsForeignKey: InvoiceLineModel.invoiceId,
///   subtotalField: InvoiceModel.subtotal,
///   taxField: InvoiceModel.tax,
///   totalField: InvoiceModel.total,
/// );
/// ```
final class BeakInvoiceBlock extends BeakBlock {
  /// Creates an invoice block for [recordId] of [model].
  const BeakInvoiceBlock({
    required this.model,
    required this.recordId,
    required this.lineItemsModel,
    required this.totalField,
    this.logoField,
    this.fromFields = const [],
    this.toFields = const [],
    this.metaFields = const [],
    this.toRelation,
    this.toPartyFields = const [],
    this.lineItemsForeignKey,
    this.subtotalField,
    this.discountField,
    this.shippingField,
    this.taxField,
    this.title = 'Invoice',
    super.span,
  });

  /// The invoice header/totals model.
  final BeakModel model;

  /// Primary key of the invoice record.
  final Object recordId;

  /// The line-items model listed in the itemized table.
  final BeakModel lineItemsModel;

  /// Field supplying the grand total.
  final BeakScalarField<Object> totalField;

  /// Field supplying the header logo URL, when bound.
  final BeakScalarField<String>? logoField;

  /// Columns rendered in the "from" (issuer) block, in order.
  final List<BeakScalarField<Object>> fromFields;

  /// Columns rendered in the "to" (recipient) block, in order.
  final List<BeakScalarField<Object>> toFields;

  /// Invoice columns rendered in a "Details" block (number, status, dates)
  /// — distinct from the recipient, which [toFields]/[toPartyFields] name.
  final List<BeakScalarField<Object>> metaFields;

  /// The belongs-to relation to the billed party; when bound (with
  /// [toPartyFields]) the "To" block renders the related record's fields.
  final BeakBelongsTo? toRelation;

  /// The related party model's columns rendered in the "To" block.
  final List<BeakScalarField<Object>> toPartyFields;

  /// The line-items foreign key scoping the itemized table to this invoice,
  /// when bound.
  final BeakScalarField<Object>? lineItemsForeignKey;

  /// Field supplying the pre-adjustment subtotal, when bound.
  final BeakScalarField<Object>? subtotalField;

  /// Field supplying the discount total, when bound.
  final BeakScalarField<Object>? discountField;

  /// Field supplying the shipping total, when bound.
  final BeakScalarField<Object>? shippingField;

  /// Field supplying the tax total, when bound.
  final BeakScalarField<Object>? taxField;

  /// The document heading.
  final String title;
}
