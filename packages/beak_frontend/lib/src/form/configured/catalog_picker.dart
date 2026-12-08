part of '../beak_configured_form.dart';

class _CatalogPicker extends HookWidget {
  const _CatalogPicker({required this.table, required this.draft});
  final BeakRelationTable table;
  final BeakDraftRecord draft;

  @override
  Widget build(BuildContext context) {
    final strings = BeakLocalizations.of(context);
    final catalog = table.catalog!;
    final addLabel = catalog.addLabel ?? strings.formCatalogAdd;
    final selectedTab = useState(0);
    final selectedFilters = useState(<int>{});
    final selectedVariants = useState(<Object?, Object?>{});
    final expandedRows = useState(<String>{});
    final page = useState(0);
    final dataRevision = useBeakDataRevision(
      draft.session.repository.dataSource,
      table: catalog.selection.target.table,
    );
    final rows = catalog.presentation == BeakCatalogPresentation.rows;
    final checkboxes =
        catalog.presentation == BeakCatalogPresentation.checkboxes;
    final facets = [
      if (catalog.tabs.isNotEmpty)
        catalog.tabs[selectedTab.value.clamp(0, catalog.tabs.length - 1)],
      for (final index in selectedFilters.value) catalog.filters[index],
    ];
    final active = [
      for (final facet in facets) ...[
        ?facet.filter,
        ?facet.filterBuilder?.call(BeakFormReader(draft)),
      ],
    ];
    final filter = active.isEmpty ? null : BeakAndFilter(active);
    final base = draft.catalogQuery(table, '', filter: filter);
    useEffect(() {
      page.value = 0;
      return null;
    }, [base, selectedTab.value, selectedFilters.value]);

    final enabled = draft.isInteractive(table);
    return _RecordOptions(
      queryKey: (base, dataRevision),
      pinnedItems: checkboxes
          ? [
              for (final row in draft.rows(table.field))
                ?row.read(catalog.selection),
            ]
          : const [],
      label: checkboxes ? '' : catalog.searchLabel ?? strings.formSearchCatalog,
      searchPlaceholder: rows,
      recordFilter: (record) =>
          facets.every((facet) => facet.matches?.call(record) ?? true),
      search: !checkboxes,
      enabled: enabled,
      searchTrailing:
          catalog.compactToolbar &&
              catalog.tabs.isNotEmpty &&
              catalog.tabs.length <= 5
          ? OiSegmentedControl<int>(
              semanticLabel: BeakLocalizations.of(
                context,
              ).formCatalogCategories,
              segments: [
                for (var index = 0; index < catalog.tabs.length; index++)
                  OiSegment(value: index, label: catalog.tabs[index].label),
              ],
              selected: selectedTab.value,
              onChanged: (index) => selectedTab.value = index,
              enabled: enabled,
              size: OiSegmentedControlSize.medium,
            )
          : null,
      toolbar:
          catalog.tabs.isEmpty &&
              catalog.filters.isEmpty &&
              catalog.notice == null
          ? null
          : OiColumn(
              breakpoint: context.breakpoint,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              gap: const OiResponsive<double>(12),
              children: [
                if (catalog.tabs.isNotEmpty &&
                    (!catalog.compactToolbar || catalog.tabs.length > 5))
                  OiTabs(
                    tabs: [
                      for (final tab in catalog.tabs)
                        OiTabItem(label: tab.label),
                    ],
                    selectedIndex: selectedTab.value,
                    onSelected: enabled
                        ? (index) => selectedTab.value = index
                        : (_) {},
                    scrollable: true,
                  ),
                if (catalog.filters.isNotEmpty)
                  Wrap(
                    spacing: catalog.compactToolbar ? 8 : 16,
                    runSpacing: 8,
                    children: [
                      for (
                        var index = 0;
                        index < catalog.filters.length;
                        index++
                      )
                        if (catalog.compactToolbar)
                          OiFilterChip(
                            label: catalog.filters[index].label,
                            selected: selectedFilters.value.contains(index),
                            onTap: enabled
                                ? () => selectedFilters.value =
                                      selectedFilters.value.contains(index)
                                      ? ({...selectedFilters.value}
                                          ..remove(index))
                                      : {...selectedFilters.value, index}
                                : null,
                          )
                        else
                          OiCheckbox(
                            label: catalog.filters[index].label,
                            value: selectedFilters.value.contains(index),
                            onChanged: enabled
                                ? (value) {
                                    selectedFilters.value = value == true
                                        ? {...selectedFilters.value, index}
                                        : ({...selectedFilters.value}
                                            ..remove(index));
                                  }
                                : null,
                          ),
                    ],
                  ),
                if (catalog.notice case final notice?
                    when draft.visible(notice))
                  _FormNoticeView(
                    notice: notice,
                    reader: BeakFormReader(draft),
                  ),
              ],
            ),
      load: (term) {
        page.value = 0;
        return draft.catalogOptions(table, term, filter: filter);
      },
      itemsBuilder: checkboxes
          ? (records) => Wrap(
              spacing: 20,
              runSpacing: 12,
              children: [
                for (final record in {
                  for (final selected
                      in draft
                          .rows(table.field)
                          .map((row) => row.read(catalog.selection))
                          .whereType<BeakRecord>())
                    catalog.selection.target.primaryKeyOf(selected): selected,
                  for (final record in records)
                    catalog.selection.target.primaryKeyOf(record): record,
                }.values)
                  _CatalogCheckbox(
                    table: table,
                    draft: draft,
                    record: record,
                    enabled: enabled,
                  ),
              ],
            )
          : !rows && catalog.groupBy == null && catalog.quantity == null
          ? null
          : (records) {
              final groups = <Object?, List<BeakRecord>>{};
              for (final record in records) {
                final group =
                    catalog.groupBy?.readFrom(record) ??
                    catalog.selection.target.primaryKeyOf(record);
                groups.putIfAbsent(group, () => []).add(record);
              }
              final entries = groups.entries.toList();
              final preferred =
                  catalog.groupOrder?.call(BeakFormReader(draft)) ??
                  const <Object>[];
              if (preferred.isNotEmpty) {
                final original = {
                  for (var i = 0; i < entries.length; i++) entries[i].key: i,
                };
                int rank(Object? key) {
                  final index = preferred.indexOf(key!);
                  return index < 0 ? preferred.length + original[key]! : index;
                }

                entries.sort((a, b) => rank(a.key).compareTo(rank(b.key)));
              }
              final perPage = catalog.pageSize ?? math.max(entries.length, 1);
              final current = page.value
                  .clamp(0, math.max(0, (entries.length - 1) ~/ perPage))
                  .toInt();
              return OiColumn(
                breakpoint: context.breakpoint,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                gap: OiResponsive<double>(rows ? 0 : 12),
                children: [
                  if (rows)
                    if (catalog.columnLabels case final labels?)
                      LayoutBuilder(
                        builder: (context, constraints) =>
                            constraints.maxWidth < 600
                            ? const SizedBox.shrink()
                            : Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 18,
                                      bottom: 13,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: OiLabel.caption(
                                            labels.item,
                                            color: context.colors.textMuted,
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        SizedBox(
                                          width: 160,
                                          child: OiLabel.caption(
                                            labels.variant,
                                            color: context.colors.textMuted,
                                          ),
                                        ),
                                        const SizedBox(width: 22),
                                        SizedBox(
                                          width: 92,
                                          child: OiLabel.caption(
                                            labels.quantity,
                                            textAlign: TextAlign.end,
                                            color: context.colors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  OiDivider(color: context.colors.border),
                                ],
                              ),
                      ),
                  for (final group
                      in entries.skip(current * perPage).take(perPage))
                    _CatalogGroup(
                      key: ValueKey(group.key),
                      table: table,
                      draft: draft,
                      records: group.value,
                      enabled: enabled,
                      selectedId: selectedVariants.value[group.key],
                      onVariantChanged: (value) => selectedVariants.value = {
                        ...selectedVariants.value,
                        group.key: value,
                      },
                      expandedRows: expandedRows,
                    ),
                  if (catalog.pageSize != null && entries.length > perPage)
                    OiPagination(
                      totalItems: entries.length,
                      currentPage: current,
                      label: strings.formCatalogGroups,
                      labels: _paginationLabels(strings),
                      perPage: perPage,
                      showPerPage: false,
                      onPageChange: enabled
                          ? (value) => page.value = value
                          : null,
                    ),
                  if (catalog.footer != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: OiLabel.caption(
                        catalog.footer!,
                        color: context.colors.textMuted,
                      ),
                    ),
                ],
              );
            },
      itemBuilder: (record, query) {
        final reason = catalog.disabledReason?.call(
          record,
          BeakFormReader(draft),
        );
        return OiCard(
          child: OiRow(
            breakpoint: context.breakpoint,
            gap: const OiResponsive<double>(12),
            children: [
              Expanded(
                child: BeakRecordTemplateView(
                  template: catalog.template,
                  record: record,
                ),
              ),
              if (reason != null) Flexible(child: OiLabel.caption(reason)),
              OiButton.secondary(
                label: addLabel,
                semanticLabel:
                    '$addLabel ${catalog.selection.relation.displayLabelOf(record)}',
                onTap: enabled && reason == null
                    ? () => draft.addCatalogRow(table, record)
                    : null,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CatalogCheckbox extends StatelessWidget {
  const _CatalogCheckbox({
    required this.table,
    required this.draft,
    required this.record,
    required this.enabled,
  });
  final BeakRelationTable table;
  final BeakDraftRecord draft;
  final BeakRecord record;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final catalog = table.catalog!;
    final target = catalog.selection.target;
    final id = target.primaryKeyOf(record);
    final rows = draft.rows(table.field).where((row) {
      final selected = row.read(catalog.selection);
      return selected != null && target.primaryKeyOf(selected) == id;
    }).toList();
    final reason = catalog.disabledReason?.call(record, BeakFormReader(draft));
    final selected = rows.isNotEmpty;
    return OiCheckbox(
      value: selected,
      semanticLabel: catalog.selection.relation.displayLabelOf(record),
      labelWidget: BeakRecordTemplateView(
        template: catalog.template,
        record: record,
      ),
      enabled:
          enabled &&
          (selected ? table.allowRemove : table.allowAdding && reason == null),
      onChanged: (value) {
        if (value) {
          draft.addCatalogRow(table, record);
        } else {
          for (final row in rows) {
            draft.removeRow(row);
          }
        }
      },
    );
  }
}

class _CatalogGroup extends StatelessWidget {
  const _CatalogGroup({
    required this.table,
    required this.draft,
    required this.records,
    required this.enabled,
    required this.selectedId,
    required this.onVariantChanged,
    required this.expandedRows,
    super.key,
  });
  final BeakRelationTable table;
  final BeakDraftRecord draft;
  final List<BeakRecord> records;
  final bool enabled;
  final Object? selectedId;
  final ValueChanged<Object?> onVariantChanged;
  final ValueNotifier<Set<String>> expandedRows;

  @override
  Widget build(BuildContext context) {
    final strings = BeakLocalizations.of(context);
    final catalog = table.catalog!;
    final addLabel = catalog.addLabel ?? strings.formCatalogAdd;
    final expanded = expandedRows;
    final target = catalog.selection.target;
    final record =
        records
            .where((record) => target.primaryKeyOf(record) == selectedId)
            .firstOrNull ??
        records.first;
    final id = target.primaryKeyOf(record)!;
    final title = BeakFormatting.of(context).format(
      catalog.template.title.readFrom(record),
      catalog.template.title.format ?? BeakValueFormat.text,
    );
    final variantName = catalog.variantLabel?.readFrom(record);
    final identityLabel = variantName == null || variantName == title
        ? title
        : '$title, $variantName';
    final matching = draft.rows(table.field).where((row) {
      final selected = row.read(catalog.selection);
      return selected != null && target.primaryKeyOf(selected) == id;
    }).toList();
    final quantity = catalog.quantity;
    final count = quantity == null
        ? matching.length
        : matching.fold<int>(
            0,
            (total, row) => total + (row.read(quantity) ?? 0),
          );
    final reason = catalog.disabledReason?.call(record, BeakFormReader(draft));
    bool canChange(BeakDraftRecord row) =>
        table.allowEdit &&
        (quantity == null ||
            (row.capabilities.canWrite(quantity.key) &&
                row.model.behavior.canEdit(
                  quantity.key,
                  row.initialRecord,
                  isCreate: row.id == null,
                )));
    void increment() {
      if (quantity != null && matching.isNotEmpty) {
        final row = matching.first;
        row.set(quantity, (row.read(quantity) ?? 0) + 1);
      } else {
        final row = draft.addCatalogRow(table, record);
        if (quantity != null && (row.read(quantity) ?? 0) < 1) {
          row.set(quantity, 1);
        }
      }
    }

    void decrement() {
      final row = matching.last;
      final amount = quantity == null ? 1 : row.read(quantity) ?? 0;
      if (quantity != null && amount > 1) {
        row.set(quantity, amount - 1);
      } else {
        draft.removeRow(row);
      }
    }

    final canIncrease =
        enabled &&
        reason == null &&
        (matching.isEmpty || quantity == null
            ? table.allowAdding
            : canChange(matching.first));
    final canDecrease =
        enabled &&
        matching.isNotEmpty &&
        (quantity != null && (matching.last.read(quantity) ?? 0) > 1
            ? canChange(matching.last)
            : table.allowRemove);
    Future<void> editOptions(int index) async {
      final row = matching[index];
      if (table.advancedPresentation == BeakAdvancedPresentation.inline) {
        expanded.value = expanded.value.contains(row.localId)
            ? ({...expanded.value}..remove(row.localId))
            : {...expanded.value, row.localId};
        return;
      }
      final checkpoint = row.checkpoint();
      final accepted = await _editModal(
        context,
        row,
        table.advancedForm!,
        title: catalog.selection.relation.displayLabelOf(record),
      );
      if (accepted != true && context.mounted) {
        row.restore(checkpoint);
      }
    }

    if (catalog.presentation == BeakCatalogPresentation.rows) {
      final showVariant =
          records.length > 1 ||
          catalog.variantLabel != null ||
          catalog.price != null;
      String optionText(BeakRecord option) => [
        catalog.variantLabel?.readFrom(option) ??
            catalog.selection.relation.displayLabelOf(option),
        if (catalog.price case final price?)
          formatBeakField(context, field: price, record: option),
      ].join(' · ');
      Widget variant = SizedBox(
        width: 160,
        child: records.length > 1
            ? Semantics(
                label: strings.formVariantFor(title),
                child: OiSelect<Object>(
                  value: id,
                  options: [
                    for (final option in records)
                      OiSelectOption(
                        value: target.primaryKeyOf(option)!,
                        label: optionText(option),
                      ),
                  ],
                  onChanged: enabled ? onVariantChanged : null,
                ),
              )
            : OiLabel.body(optionText(record), maxLines: 2),
      );
      if (catalog.controlHeightInPixels != null) {
        final theme = OiTheme.of(context);
        variant = OiTheme(
          data: theme.copyWith(
            components: theme.components.copyWith(
              textInput:
                  (theme.components.textInput ?? const OiTextInputThemeData())
                      .copyWith(
                        height: catalog.controlHeightInPixels,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                        ),
                      ),
            ),
          ),
          child: variant,
        );
      }
      final controls = Wrap(
        alignment: WrapAlignment.end,
        spacing: 4,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (quantity != null && count > 0)
            SizedBox(
              width: 90,
              child: OiQuantitySelector(
                value: count,
                label: identityLabel,
                decreaseLabel: strings.formDecrease(identityLabel),
                increaseLabel: strings.formIncrease(identityLabel),
                compact: true,
                min: canDecrease ? 0 : count,
                max: canIncrease ? math.max(count + 1, 0x7fffffff) : count,
                onChange: (value) => value > count ? increment() : decrement(),
                disabled: !enabled,
              ),
            )
          else
            SizedBox(
              width: 90,
              child: OiButton.secondary(
                label: addLabel,
                icon: OiIcons.plus,
                size: OiButtonSize.small,
                semanticLabel: quantity == null
                    ? '$addLabel $identityLabel'
                    : strings.formIncrease(identityLabel),
                onTap: canIncrease ? increment : null,
              ),
            ),
        ],
      );
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final identity = BeakRecordTemplateView(
                  template: catalog.template,
                  record: record,
                  inlineSubtitle: true,
                  metadataTrailing:
                      table.advancedForm != null &&
                          table.allowEdit &&
                          matching.isNotEmpty &&
                          (catalog.advancedLabel?.visibleFrom(record) ?? true)
                      ? Wrap(
                          children: [
                            for (var i = 0; i < matching.length; i++)
                              if (catalog.advancedLabel != null)
                                MergeSemantics(
                                  child: OiTappable(
                                    semanticLabel: matching.length == 1
                                        ? strings.formOptionsFor(identityLabel)
                                        : strings.formOptionsForItem(
                                            i + 1,
                                            name: identityLabel,
                                          ),
                                    onTap: enabled
                                        ? () => editOptions(i)
                                        : null,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 2,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          OiLabel.caption(
                                            catalog.advancedLabel!.readFrom(
                                                  record,
                                                ) ??
                                                strings.formOptions,
                                            color: context.colors.primary.base,
                                          ),
                                          const SizedBox(width: 6),
                                          OiIcon.raw(
                                            expanded.value.contains(
                                                  matching[i].localId,
                                                )
                                                ? OiIcons.chevronUp
                                                : OiIcons.chevronDown,
                                            size: 12,
                                            color: context.colors.primary.base,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                              else
                                OiButton.icon(
                                  label: matching.length == 1
                                      ? strings.formOptions
                                      : strings.formOptionsForItem(i + 1),
                                  icon: OiIcons.chevronDown,
                                  size: OiButtonSize.small,
                                  onTap: enabled ? () => editOptions(i) : null,
                                ),
                          ],
                        )
                      : null,
                );
                final actions = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showVariant) ...[variant, const SizedBox(width: 22)],
                    SizedBox(width: 92, child: controls),
                  ],
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (constraints.maxWidth >= 600)
                      Row(
                        children: [
                          Expanded(child: identity),
                          const SizedBox(width: 16),
                          actions,
                        ],
                      )
                    else ...[
                      identity,
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [if (showVariant) variant, controls],
                      ),
                    ],
                    if (reason != null) OiLabel.caption(reason),
                    if (table.advancedPresentation ==
                        BeakAdvancedPresentation.inline)
                      for (final row in matching)
                        Padding(
                          padding: EdgeInsetsDirectional.only(
                            start:
                                constraints.maxWidth >= 600 &&
                                    catalog.template.icon != null
                                ? catalog.template.iconSizeInPixels +
                                      catalog.template.identityGapInPixels
                                : 0,
                          ),
                          child: _InlineRelationAdvanced(
                            key: ValueKey('advanced:${row.localId}'),
                            topSpacingInPixels: 15,
                            table: table,
                            row: row,
                            readOnly: !enabled || !table.allowEdit,
                            expanded: expanded.value.contains(row.localId),
                            onChanged: (value) {
                              expanded.value = value
                                  ? {...expanded.value, row.localId}
                                  : ({...expanded.value}..remove(row.localId));
                            },
                            showHeading: false,
                          ),
                        ),
                  ],
                );
              },
            ),
          ),
          OiDivider(color: context.colors.borderSubtle),
        ],
      );
    }
    return OiCard(
      child: OiColumn(
        breakpoint: context.breakpoint,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        gap: const OiResponsive<double>(12),
        children: [
          BeakRecordTemplateView(template: catalog.template, record: record),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (records.length > 1)
                SizedBox(
                  width: 200,
                  child: OiSelect<Object>(
                    label: strings.formVariant,
                    value: id,
                    options: [
                      for (final option in records)
                        OiSelectOption<Object>(
                          value: target.primaryKeyOf(option)!,
                          label:
                              catalog.variantLabel?.readFrom(option) ??
                              catalog.selection.relation.displayLabelOf(option),
                        ),
                    ],
                    onChanged: enabled ? onVariantChanged : null,
                  ),
                ),
              if (catalog.price case final BeakScalarField<Object> price)
                renderBeakField(context, field: price, record: record),
              if (quantity != null)
                OiRow(
                  breakpoint: context.breakpoint,
                  mainAxisSize: MainAxisSize.min,
                  gap: const OiResponsive<double>(8),
                  children: [
                    OiButton.ghost(
                      label: '−',
                      semanticLabel: strings.formDecrease(
                        catalog.selection.relation.displayLabelOf(record),
                      ),
                      onTap: canDecrease ? decrement : null,
                    ),
                    OiLabel.bodyStrong('$count'),
                    OiButton.ghost(
                      label: '+',
                      semanticLabel: strings.formIncrease(
                        catalog.selection.relation.displayLabelOf(record),
                      ),
                      onTap: canIncrease ? increment : null,
                    ),
                  ],
                )
              else
                OiButton.secondary(
                  label: addLabel,
                  onTap: canIncrease ? increment : null,
                ),
            ],
          ),
          if (reason != null) OiLabel.caption(reason),
          if (table.advancedForm != null && table.allowEdit)
            for (var i = 0; i < matching.length; i++)
              OiButton.ghost(
                label: matching.length == 1
                    ? strings.formOptions
                    : strings.formOptionsForItem(i + 1),
                onTap: !enabled ? null : () => editOptions(i),
              ),
          if (table.advancedPresentation == BeakAdvancedPresentation.inline)
            for (final row in matching)
              _InlineRelationAdvanced(
                key: ValueKey('advanced:${row.localId}'),
                table: table,
                row: row,
                readOnly: !enabled || !table.allowEdit,
                expanded: expanded.value.contains(row.localId),
                onChanged: (value) {
                  expanded.value = value
                      ? {...expanded.value, row.localId}
                      : ({...expanded.value}..remove(row.localId));
                },
                showHeading: false,
              ),
        ],
      ),
    );
  }
}

/// The catalog's group pagination, labelled like the record tables.
OiPaginationLabels _paginationLabels(BeakLocalizations strings) =>
    OiPaginationLabels(
      perPage: strings.tablePerPage,
      navigation: strings.tablePagination,
      firstPage: strings.tableFirstPage,
      previousPage: strings.tablePreviousPage,
      nextPage: strings.tableNextPage,
      lastPage: strings.tableLastPage,
      page: strings.tablePage,
      total: (start, end, total, _) =>
          strings.tablePageTotal(start, end, total),
    );
