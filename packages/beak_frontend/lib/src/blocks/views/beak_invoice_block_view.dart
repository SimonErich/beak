part of '../beak_block_host.dart';

/// Fetches a [BeakInvoiceBlock]'s record and composes an invoice document —
/// a logo/from/to header, a reused [BeakTableBlock] of line items, and a
/// totals column — from existing obers_ui and Beak pieces.
class _BeakInvoiceBlockView extends HookWidget {
  const _BeakInvoiceBlockView({required this.block});

  final BeakInvoiceBlock block;

  @override
  Widget build(BuildContext context) {
    final dataSource = beakDependencies(context)<BeakDataSource>();
    final repository = BeakResourceRepository(dataSource);
    final BeakBelongsTo? billedParty = block.toRelation;
    // Keyed on the record's identity, not the block: a screen that builds its
    // block tree in `build` hands over a new block on every rebuild.
    final read = useBeakRead<BeakRecord?>(
      () async {
        if (billedParty == null) {
          return repository.getOne(block.model.table, block.recordId);
        }
        // With a billed-party relation bound, fetch through a primary-key
        // query so the relation arrives eager-loaded; getOne cannot load
        // relations.
        final result = await repository.query(
          BeakQuerySpec(
            table: block.model.table,
            filter: BeakFieldFilter(
              column: block.model.primaryKey,
              operator: BeakOperator.eq,
              value: BeakValue.of(block.recordId),
            ),
            relationLoads: [BeakRelationLoad(billedParty.key)],
            pagination: const BeakPagination(perPage: 1),
          ),
        );
        return result.map((page) => page.items.firstOrNull);
      },
      initial: null,
      keys: [dataSource, block.model.table, block.recordId, billedParty?.key],
      source: dataSource,
      table: block.model.table,
    );

    final BeakRecord? invoice = read.data;
    return SingleChildScrollView(
      child: OiColumn(
        breakpoint: context.breakpoint,
        gap: const OiResponsive<double>(16),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OiLabel.h2(block.title),
          if (invoice == null)
            if (read.failure == null)
              OiLabel.body(BeakLocalizations.of(context).loading)
            else
              _withReadFailure(context, read, const SizedBox.shrink())
          else ...[
            _header(context, invoice),
            const OiDivider(spacing: 8),
            _lineItems(context),
            _totals(context, invoice),
          ],
        ],
      ),
    );
  }

  Widget _header(BuildContext context, BeakRecord invoice) => OiRow(
    breakpoint: context.breakpoint,
    gap: const OiResponsive<double>(24),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (block.logoField?.column case final BeakColumn column)
        if (_readString(invoice, column) case final String url)
          OiImage(src: url, alt: '${block.title} logo', height: 48),
      if (block.metaFields.isNotEmpty)
        _party(context, BeakLocalizations.of(context).details, invoice, [
          for (final field in block.metaFields) field.column,
        ]),
      if (block.fromFields.isNotEmpty)
        _party(context, BeakLocalizations.of(context).invoiceFrom, invoice, [
          for (final field in block.fromFields) field.column,
        ]),
      if (block.toFields.isNotEmpty)
        _party(context, BeakLocalizations.of(context).invoiceTo, invoice, [
          for (final field in block.toFields) field.column,
        ]),
      if (_billedParty(invoice) case final BeakRecord party)
        if (block.toPartyFields.isNotEmpty)
          _party(context, BeakLocalizations.of(context).invoiceTo, party, [
            for (final field in block.toPartyFields) field.column,
          ]),
    ],
  );

  /// The eager-loaded billed-party record, when [BeakInvoiceBlock.toRelation]
  /// is bound and arrived with the invoice.
  BeakRecord? _billedParty(BeakRecord invoice) {
    final BeakBelongsTo? relation = block.toRelation;
    if (relation == null) {
      return null;
    }
    final related = invoice.relations[relation.key] ?? const <BeakRecord>[];
    return related.isEmpty ? null : related.first;
  }

  Widget _party(
    BuildContext context,
    String title,
    BeakRecord invoice,
    List<BeakColumn> fields,
  ) => SizedBox(
    width: 280,
    child: OiKeyValue.group(
      title: title,
      children: [
        for (final column in fields)
          OiKeyValue(
            label: column.label,
            value: beakCellText(
              column,
              invoice[column.key]?.raw,
              formatting: BeakFormatting.maybeOf(context),
            ),
          ),
      ],
    ),
  );

  Widget _lineItems(BuildContext context) {
    final BeakColumn? foreignKey = block.lineItemsForeignKey?.column;
    return BeakBlockHost(
      block: BeakTableBlock(
        title: BeakLocalizations.of(context).invoiceLineItems,
        model: block.lineItemsModel,
        // An invoice's lines are part of the document: this block reads them,
        // it does not edit the invoice by deleting one.
        enableDelete: false,
        baseFilter: foreignKey == null
            ? null
            : BeakFieldFilter(
                column: foreignKey,
                operator: BeakOperator.eq,
                value: BeakValue.of(block.recordId),
              ),
      ),
    );
  }

  Widget _totals(BuildContext context, BeakRecord invoice) {
    // Through the shared cell formatter so decimal columns keep their
    // configured currency prefix and precision — Postgres numerics arrive
    // over the wire as strings.
    OiKeyValue row(BeakColumn column) => OiKeyValue(
      label: column.label,
      value: beakCellText(
        column,
        invoice[column.key]?.raw,
        formatting: BeakFormatting.maybeOf(context),
      ),
    );
    final rows = <OiKeyValue>[
      if (block.subtotalField?.column case final BeakColumn column) row(column),
      if (block.discountField?.column case final BeakColumn column) row(column),
      if (block.shippingField?.column case final BeakColumn column) row(column),
      if (block.taxField?.column case final BeakColumn column) row(column),
      row(block.totalField.column),
    ];
    return OiKeyValue.group(
      title: BeakLocalizations.of(context).invoiceTotals,
      children: rows,
    );
  }
}
