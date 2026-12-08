part of '../beak_configured_form.dart';

class _InlineRelationAdvanced extends HookWidget {
  const _InlineRelationAdvanced({
    required this.table,
    required this.row,
    required this.readOnly,
    this.expanded,
    this.onChanged,
    this.showHeading = true,
    this.topSpacingInPixels = 12,
    super.key,
  });
  final BeakRelationTable table;
  final BeakDraftRecord row;
  final bool readOnly;
  final bool? expanded;
  final ValueChanged<bool>? onChanged;
  final bool showHeading;
  final double topSpacingInPixels;

  @override
  Widget build(BuildContext context) {
    final local = useState(false);
    final layout = table.advancedForm;
    final open =
        (expanded ?? local.value) ||
        (layout != null && _errorsIn(layout, row) > 0);
    final opened = useState(open);
    useEffect(() {
      if (open) opened.value = true;
      return null;
    }, [open]);
    if (layout == null) return const SizedBox.shrink();
    final content = OiSurface(
      color: context.colors.surfaceSubtle,
      borderRadius: context.radius.md,
      child: Padding(
        padding: table.advancedContentPadding,
        child: _FormNodeView(node: layout, draft: row, readOnly: readOnly),
      ),
    );
    if (showHeading) {
      return OiDisclosure(
        title: BeakLocalizations.of(context).formOptions,
        expanded: open,
        onChanged: onChanged ?? (value) => local.value = value,
        child: opened.value ? content : const SizedBox.shrink(),
      );
    }
    return Offstage(
      offstage: !open,
      child: ExcludeFocus(
        excluding: !open,
        child: Padding(
          padding: EdgeInsets.only(top: topSpacingInPixels),
          child: opened.value ? content : const SizedBox.shrink(),
        ),
      ),
    );
  }
}

class _CompactRelationRows extends HookWidget {
  const _CompactRelationRows({
    required this.table,
    required this.draft,
    required this.locked,
  });
  final BeakRelationTable table;
  final BeakDraftRecord draft;
  final bool locked;

  String label(BeakFormNode node) => switch (node) {
    BeakInput<Object>(:final field, :final label) => label ?? field.label,
    BeakRelationInput(:final field, :final label) => label ?? field.label,
    BeakCalculated(:final label) => label ?? '',
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final strings = BeakLocalizations.of(context);
    final expanded = useState(<String>{});
    void toggle(BeakDraftRecord row) {
      expanded.value = expanded.value.contains(row.localId)
          ? ({...expanded.value}..remove(row.localId))
          : {...expanded.value, row.localId};
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final controlWidth =
            table.advancedPresentation == BeakAdvancedPresentation.inline
            ? 32.0
            : 72.0;
        final fixedWidths = table.columnWidths.whereType<double>();
        final minWidth = fixedWidths.isEmpty
            ? table.minRowWidthInPixels
            : math.max(
                table.minRowWidthInPixels,
                fixedWidths.fold<double>(120, (sum, width) => sum + width) +
                    table.children.length * 16 +
                    controlWidth,
              );
        final compact = constraints.maxWidth < minWidth;
        final rows = draft.rows(table.field);
        Widget cell(
          BeakFormNode node,
          BeakDraftRecord row, {
          bool identity = false,
        }) {
          if (identity || !compact) {
            if (node is BeakInput<Object>) {
              return _ErrorAnchor(
                draft: row,
                field: node.field,
                enabled: !locked && table.allowEdit && !node.readOnly,
                child: _ScalarInput(
                  input: node,
                  draft: row,
                  readOnly: locked || !table.allowEdit || node.readOnly,
                  showLabel: false,
                ),
              );
            }
            if (node is BeakRelationInput) {
              return _ErrorAnchor(
                draft: row,
                field: node.field,
                enabled: !locked && table.allowEdit,
                child: _RelationInput(
                  input: node,
                  draft: row,
                  readOnly: locked || !table.allowEdit,
                  showLabel: false,
                ),
              );
            }
            if (node is BeakCalculated) {
              final reader = BeakFormReader(row);
              final formatting = BeakFormatting.of(context);
              final subtitle =
                  node.subtitle?.call(reader, formatting) ??
                  node.description?.call(reader);
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OiLabel.body(
                    node.display?.call(node.value(reader), formatting) ??
                        formatting.format(node.value(reader), node.format),
                    style: node.valueStyle,
                    textAlign: node.textAlign,
                  ),
                  if (subtitle != null)
                    OiLabel.caption(
                      subtitle,
                      textAlign: node.textAlign,
                      color: context.colors.textMuted,
                    ),
                ],
              );
            }
          }
          return _FormNodeView(
            node: node,
            draft: row,
            readOnly: locked || !table.allowEdit,
          );
        }

        final inlineAdvanced =
            table.advancedPresentation == BeakAdvancedPresentation.inline &&
            table.advancedForm != null;
        bool showAdvanced(BeakDraftRecord row) =>
            inlineAdvanced &&
            row.visible(table.advancedForm!) &&
            (!locked ||
                (table.advancedReadVisibleIf?.call(BeakFormReader(row)) ??
                    true));
        Widget identity(BeakDraftRecord row) {
          Widget? controls = table.identityChildren.isNotEmpty
              ? Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final node in table.identityChildren)
                      if (row.visible(node))
                        SizedBox(
                          width: table.identityControlWidthInPixels,
                          child: cell(node, row, identity: true),
                        ),
                  ],
                )
              : null;
          if (controls != null && table.identityControlHeightInPixels != null) {
            final theme = OiTheme.of(context);
            controls = OiTheme(
              data: theme.copyWith(
                components: theme.components.copyWith(
                  textInput:
                      (theme.components.textInput ??
                              const OiTextInputThemeData())
                          .copyWith(
                            height: table.identityControlHeightInPixels,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                            ),
                          ),
                ),
              ),
              child: controls,
            );
          }
          final options = showAdvanced(row)
              ? SizedBox.square(
                  dimension: 24,
                  child: OiButton.icon(
                    label: strings.formOptionsFor(
                      table.field.relation.displayLabelOf(row.snapshot),
                    ),
                    icon: expanded.value.contains(row.localId)
                        ? OiIcons.chevronUp
                        : OiIcons.chevronDown,
                    size: OiButtonSize.small,
                    onTap: () => toggle(row),
                  ),
                )
              : null;
          if (table.rowTemplate case final template?) {
            return BeakRecordTemplateView(
              template: template,
              draft: row,
              inlineSubtitle: controls == null && options == null ? null : true,
              metadataLeading: controls,
              metadataTrailing: options,
              titleTrailing:
                  !locked &&
                      row.id == null &&
                      draft.session.showChangeIndicators
                  ? _ChangeMarker(description: strings.formAddedUnsaved)
                  : null,
            );
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OiLabel.body(table.field.relation.displayLabelOf(row.snapshot)),
              ?controls,
              ?options,
            ],
          );
        }

        Widget column(int index, Widget child) {
          final aligned = index < table.columnAlignments.length
              ? Align(alignment: table.columnAlignments[index], child: child)
              : child;
          return index < table.columnWidths.length &&
                  table.columnWidths[index] != null
              ? SizedBox(width: table.columnWidths[index], child: aligned)
              : Expanded(child: aligned);
        }

        final controls =
            !locked &&
            (table.allowRemove ||
                table.allowEdit && table.advancedForm != null);
        return OiColumn(
          breakpoint: context.breakpoint,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!compact && (table.showColumnHeadings ?? table.showHeading))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: OiRow(
                  breakpoint: context.breakpoint,
                  gap: OiResponsive<double>(table.rowGapInPixels),
                  children: [
                    Expanded(
                      flex: table.identityFlex,
                      child: OiLabel.caption(table.field.label),
                    ),
                    for (var index = 0; index < table.children.length; index++)
                      column(
                        index,
                        OiLabel.caption(label(table.children[index])),
                      ),
                    if (controls || table.reserveActions)
                      SizedBox(width: controlWidth),
                  ],
                ),
              ),
            for (final row in rows)
              Container(
                key: ValueKey(row.localId),
                padding: table.rowPadding,
                constraints: BoxConstraints(
                  minHeight: table.rowMinHeightInPixels,
                ),
                decoration: BoxDecoration(
                  border: table.showRowDividers
                      ? Border(
                          top: BorderSide(color: context.colors.borderSubtle),
                        )
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    compact
                        ? OiColumn(
                            breakpoint: context.breakpoint,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            gap: const OiResponsive<double>(12),
                            children: [
                              identity(row),
                              if (table.children.isNotEmpty)
                                OiGrid(
                                  breakpoint: context.breakpoint,
                                  minColumnWidth: const OiResponsive<double>(
                                    120,
                                  ),
                                  gap: const OiResponsive<double>(12),
                                  children: [
                                    for (final node in table.children)
                                      cell(node, row),
                                  ],
                                ),
                              if (controls)
                                _RelationRowControls(
                                  table: table,
                                  draft: draft,
                                  row: row,
                                ),
                            ],
                          )
                        : OiRow(
                            breakpoint: context.breakpoint,
                            gap: OiResponsive<double>(table.rowGapInPixels),
                            children: [
                              Expanded(
                                flex: table.identityFlex,
                                child: identity(row),
                              ),
                              for (
                                var index = 0;
                                index < table.children.length;
                                index++
                              )
                                column(index, cell(table.children[index], row)),
                              if (controls || table.reserveActions)
                                SizedBox(
                                  width: controlWidth,
                                  child: controls
                                      ? _RelationRowControls(
                                          table: table,
                                          draft: draft,
                                          row: row,
                                        )
                                      : null,
                                ),
                            ],
                          ),
                    if (showAdvanced(row))
                      _InlineRelationAdvanced(
                        table: table,
                        row: row,
                        readOnly: locked || !table.allowEdit,
                        showHeading: false,
                        expanded: expanded.value.contains(row.localId),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Edit and Remove for one row of a relation table.
class _RelationRowControls extends StatelessWidget {
  const _RelationRowControls({
    required this.table,
    required this.draft,
    required this.row,
  });

  final BeakRelationTable table;

  /// The record that owns the rows.
  final BeakDraftRecord draft;
  final BeakDraftRecord row;

  @override
  Widget build(BuildContext context) {
    final strings = BeakLocalizations.of(context);
    final interactive = draft.isInteractive(table);
    final identity = table.field.relation.displayLabelOf(row.snapshot);
    return OiRow(
      breakpoint: context.breakpoint,
      children: [
        if (table.allowEdit &&
            table.advancedForm != null &&
            table.advancedPresentation == BeakAdvancedPresentation.dialog)
          OiButton.icon(
            label: strings.formEditNamed(identity),
            icon: OiIcons.pencil,
            size: OiButtonSize.small,
            onTap: interactive
                ? () async {
                    final checkpoint = row.checkpoint();
                    final accepted = await _editModal(
                      context,
                      row,
                      table.advancedForm!,
                      title: table.label ?? table.field.label,
                    );
                    if (accepted != true && context.mounted) {
                      row.restore(checkpoint);
                    }
                  }
                : null,
          ),
        if (table.allowRemove)
          OiButton.icon(
            label: strings.formRemoveNamed(identity),
            icon: OiIcons.trash2,
            size: OiButtonSize.small,
            onTap: interactive ? () => draft.removeRow(row) : null,
          ),
      ],
    );
  }
}

class _RelationTable extends HookWidget {
  const _RelationTable({
    required this.table,
    required this.draft,
    required this.readOnly,
  });
  final BeakRelationTable table;
  final BeakDraftRecord draft;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final strings = BeakLocalizations.of(context);
    final rows = draft.rows(table.field);
    final locked = readOnly || !draft.enabled(table);
    final interactive = draft.isInteractive(table);
    final label = table.label ?? table.field.label;
    final heading = table.showHeading ? label : '';
    final body = OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      gap: const OiResponsive<double>(12),
      children: [
        if (!locked && table.allowAdding && table.catalog != null)
          _CatalogPicker(table: table, draft: draft),
        if (table.presentation == BeakRelationTablePresentation.rows &&
            (locked || table.catalog == null))
          _CompactRelationRows(table: table, draft: draft, locked: locked)
        else if (locked ||
            (table.catalog?.presentation !=
                    BeakCatalogPresentation.checkboxes &&
                (table.catalog?.groupBy == null &&
                    table.catalog?.quantity == null)))
          for (final (index, row) in rows.indexed)
            OiCard(
              key: ValueKey(row.localId),
              child: OiColumn(
                breakpoint: context.breakpoint,
                children: [
                  if (table.rowTemplate case final BeakRecordTemplate template)
                    BeakRecordTemplateView(template: template, draft: row),
                  if (table.children.isNotEmpty ||
                      table.identityChildren.isNotEmpty)
                    OiGrid(
                      breakpoint: context.breakpoint,
                      minColumnWidth: const OiResponsive<double>(200),
                      gap: const OiResponsive<double>(12),
                      children: [
                        for (final node in [
                          ...table.identityChildren,
                          ...table.children,
                        ])
                          _FormNodeView(
                            node: node,
                            draft: row,
                            readOnly: locked || !table.allowEdit,
                          ),
                      ],
                    ),
                  if (!locked)
                    OiRow(
                      breakpoint: context.breakpoint,
                      children: [
                        if (table.advancedForm != null &&
                            table.allowEdit &&
                            table.advancedPresentation ==
                                BeakAdvancedPresentation.dialog)
                          OiButton.ghost(
                            label: strings.formAdvanced,
                            semanticLabel: strings.formAdvancedRow(
                              label,
                              index + 1,
                            ),
                            onTap: interactive
                                ? () async {
                                    final checkpoint = row.checkpoint();
                                    final accepted = await _editModal(
                                      context,
                                      row,
                                      table.advancedForm!,
                                      title: label,
                                    );
                                    if (accepted != true && context.mounted) {
                                      row.restore(checkpoint);
                                    }
                                  }
                                : null,
                          ),
                        if (table.allowRemove)
                          OiButton.ghost(
                            label: strings.formRemove,
                            semanticLabel: strings.formRemoveRow(
                              label,
                              index + 1,
                            ),
                            onTap: interactive
                                ? () => draft.removeRow(row)
                                : null,
                          ),
                      ],
                    ),
                  if (table.advancedPresentation ==
                          BeakAdvancedPresentation.inline &&
                      table.advancedForm != null)
                    _InlineRelationAdvanced(
                      table: table,
                      row: row,
                      readOnly: locked || !table.allowEdit,
                    ),
                ],
              ),
            ),
        if (draft.errors[table.field.key] case final List<String> errors)
          OiLabel.body(errors.join(' ')),
        if (table.summary != null)
          OiLabel.body(
            '${table.summaryLabel == null ? '' : '${table.summaryLabel}: '}${BeakFormatting.of(context).format(table.summary!([for (final row in rows) BeakFormReader(row)]), table.summaryFormat)}',
          ),
        if (!locked &&
            table.allowAdding &&
            table.showAddAction &&
            table.catalog == null)
          OiButton.secondary(
            label: strings.formAddRow(label),
            fullWidth: true,
            onTap: interactive
                ? () async {
                    final checkpoint = draft.checkpoint();
                    final row = draft.addRow(table.field);
                    if (table.advancedForm == null) return;
                    final accepted = await _editModal(
                      context,
                      row,
                      table.rowLayout,
                      title: strings.formAddRow(label),
                    );
                    if (accepted != true && context.mounted) {
                      draft.restore(checkpoint);
                    }
                  }
                : null,
          ),
      ],
    );
    return table.presentation == BeakRelationTablePresentation.rows
        ? OiColumn(
            breakpoint: context.breakpoint,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            gap: const OiResponsive<double>(12),
            children: [if (heading.isNotEmpty) OiLabel.h4(heading), body],
          )
        : OiCard(
            title: heading.isEmpty ? null : OiLabel.h4(heading),
            child: body,
          );
  }
}
