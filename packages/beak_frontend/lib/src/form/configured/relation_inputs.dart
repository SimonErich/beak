part of '../beak_configured_form.dart';

class _RelationInput extends HookWidget {
  const _RelationInput({
    required this.input,
    required this.draft,
    required this.readOnly,
    this.showLabel = true,
  });
  final BeakRelationInput input;
  final BeakDraftRecord draft;
  final bool readOnly;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final field = input.field;
    final refreshedItems = useMemoized(() => <BeakRecord>[], [
      draft.optionRevisionFor(field),
    ]);
    final label = showLabel ? input.label ?? field.label : '';
    final record = draft.read(field);
    if (readOnly) {
      if (input.template != null && record != null) {
        return _LabeledValue(
          label: label.isEmpty ? null : label,
          child: BeakRecordTemplateView(
            template: input.template!,
            record: record,
          ),
        );
      }
      return _LabeledValue(
        label: label.isEmpty ? null : label,
        child: OiLabel.body(
          record == null
              ? BeakFormatting.of(context).emptyValue
              : field.relation.displayLabelOf(record),
        ),
      );
    }
    if (input.presentation == BeakRelationPresentation.code) {
      return _RelationCodeInput(input: input, draft: draft);
    }
    if (input.presentation != BeakRelationPresentation.combobox) {
      return _RelationChoices(input: input, draft: draft);
    }
    return OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OiComboBox<BeakRecord>(
          items: refreshedItems,
          label: input.label ?? field.label,
          showLabel: showLabel,
          labelOf: (record) {
            final title = input.template?.title;
            return title == null
                ? field.relation.displayLabelOf(record)
                : BeakFormatting.of(context).format(
                    title.readFrom(record),
                    title.format ?? BeakValueFormat.text,
                  );
          },
          value: record,
          hint:
              input.descriptionBuilder?.call(BeakFormReader(draft)) ??
              input.description ??
              _prerequisiteHint(context, draft, input),
          enabled: draft.isInteractive(input),
          error:
              draft.errors[field.key]?.join(' ') ??
              draft.optionErrors[field.key]?.message,
          clearable:
              !field.isRequired &&
              !input.validate.any((rule) => rule is BeakRequired),
          search: (term) async => (await draft.search(input, term)).fold(
            onOk: (records) => records,
            onErr: (_) => const <BeakRecord>[],
          ),
          onSelect: (value) => draft.select(field, value),
          onCreate: input.exclusive
              ? null
              : (term) async {
                  await _createRelatedOption(context, input, draft, term);
                },
        ),
        if (draft.optionErrors.containsKey(field.key))
          OiButton.ghost(
            label: BeakLocalizations.of(context).formRetryOptions,
            onTap: () => draft.search(input, ''),
          ),
      ],
    );
  }
}

class _RelationCodeInput extends HookWidget {
  const _RelationCodeInput({required this.input, required this.draft});

  final BeakRelationInput input;
  final BeakDraftRecord draft;

  @override
  Widget build(BuildContext context) {
    final controller = useTextEditingController();
    useListenable(controller);
    final pending = useState(false);
    final issue = useState<String?>(null);
    final record = draft.read(input.field);
    final enabled =
        draft.isInteractive(input) && draft.missingPrerequisites(input).isEmpty;

    Future<void> apply() async {
      if (!enabled ||
          pending.value ||
          record != null ||
          controller.text.trim().isEmpty) {
        return;
      }
      pending.value = true;
      issue.value = null;
      final result = await draft.search(input, controller.text);
      if (!context.mounted) return;
      pending.value = false;
      final strings = BeakLocalizations.of(context);
      final List<BeakRecord> records;
      switch (result) {
        case BeakOk(:final value):
          records = value;
        case BeakErr(:final error):
          issue.value = error.message;
          return;
      }
      if (records.length != 1) {
        issue.value = records.isEmpty
            ? strings.formCodeNoMatch
            : strings.formCodeAmbiguous;
        return;
      }
      final reason = input.disabledReason?.call(
        records.single,
        BeakFormReader(draft),
      );
      if (reason != null) {
        issue.value = reason;
        return;
      }
      draft.select(input.field, records.single);
      controller.clear();
    }

    return OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      gap: const OiResponsive<double>(8),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: OiTextInput(
                semanticLabel: input.label ?? input.field.label,
                controller: controller,
                placeholder: input.placeholder,
                enabled: enabled && !pending.value && record == null,
                error: issue.value ?? draft.errors[input.field.key]?.join(' '),
                onChanged: (_) => issue.value = null,
                onSubmitted: (_) => apply(),
              ),
            ),
            const SizedBox(width: 8),
            OiButton.outline(
              label: BeakLocalizations.of(context).apply,
              loading: pending.value,
              enabled:
                  enabled &&
                  record == null &&
                  controller.text.trim().isNotEmpty,
              onTap: apply,
            ),
          ],
        ),
        if (record != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: OiSurface(
              color: context.colors.surfaceSubtle,
              borderRadius: context.radius.md,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    OiIcon.raw(
                      OiIcons.circleCheck,
                      color: context.colors.success.base,
                      size: 18,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: input.template == null
                          ? OiLabel.body(
                              input.field.relation.displayLabelOf(record),
                            )
                          : BeakRecordTemplateView(
                              template: input.template!,
                              record: record,
                            ),
                    ),
                    if (input.selectionSummary case final summary?) ...[
                      const SizedBox(width: 12),
                      IntrinsicWidth(
                        child: _FormNodeView(
                          node: summary,
                          draft: draft,
                          readOnly: true,
                        ),
                      ),
                    ],
                    OiButton.ghost(
                      size: OiButtonSize.small,
                      label: BeakLocalizations.of(context).formRemove,
                      enabled: enabled && !pending.value,
                      onTap: () {
                        draft.select(input.field, null);
                        issue.value = null;
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (input.descriptionBuilder?.call(BeakFormReader(draft)) ??
                input.description
            case final description?)
          OiLabel.caption(description, color: context.colors.textMuted),
      ],
    );
  }
}

/// Names the fields a picker waits for, or null once they are chosen.
String? _prerequisiteHint(
  BuildContext context,
  BeakDraftRecord draft,
  BeakRelationInput input,
) => switch (draft.missingPrerequisites(input)) {
  [] => null,
  final missing => BeakLocalizations.of(
    context,
  ).formSelectFirst(missing.map((field) => field.label).join(', ')),
};

Future<void> _createRelatedOption(
  BuildContext context,
  BeakRelationInput input,
  BeakDraftRecord draft,
  String term,
) async {
  final checkpoint = draft.checkpoint();
  final child = draft.createSelection(input);
  final displayColumn = child.model.columnByKey(child.model.displayColumnKey);
  if (displayColumn != null && child.controller.hasFieldFor(displayColumn)) {
    child.controller.setValue<Object>(displayColumn, term);
  }
  final accepted = await _editModal(
    context,
    child,
    child.layout,
    title:
        input.createLabel ??
        BeakLocalizations.of(context).formCreateRecord(input.field.label),
  );
  if (accepted != true && context.mounted) {
    draft.restore(checkpoint);
  }
}

class _RelationChoices extends StatelessWidget {
  const _RelationChoices({required this.input, required this.draft});
  final BeakRelationInput input;
  final BeakDraftRecord draft;

  @override
  Widget build(BuildContext context) {
    final field = input.field;
    final selected = draft.read(field);
    final enabled = draft.isInteractive(input);
    return _RecordOptions(
      queryKey: (input, draft.optionRevisionFor(field)),
      pinnedItems:
          selected != null && field.target.primaryKeyOf(selected) == null
          ? [selected]
          : const [],
      load: (term) => draft.search(input, term),
      label: input.label ?? field.label,
      description:
          input.descriptionBuilder?.call(BeakFormReader(draft)) ??
          input.description,
      descriptionInline: input.descriptionInline,
      divider: input.divider,
      search: input.presentation == BeakRelationPresentation.search,
      compactResults: input.presentation == BeakRelationPresentation.search,
      grid: input.presentation == BeakRelationPresentation.cards,
      minCardWidthInPixels: input.minCardWidthInPixels,
      enabled: enabled,
      onCreate: input.exclusive
          ? null
          : (term) => _createRelatedOption(context, input, draft, term),
      createLabel:
          input.createLabelBuilder?.call(BeakFormReader(draft)) ??
          input.createLabel ??
          BeakLocalizations.of(context).formCreateRecord(field.label),
      createDescription: input.createDescription,
      createIcon: input.createIcon,
      blockedMessage: _prerequisiteHint(context, draft, input),
      error:
          draft.errors[field.key]?.join(' ') ??
          draft.optionErrors[field.key]?.message,
      itemBuilder: (record, query) {
        final reason = input.disabledReason?.call(
          record,
          BeakFormReader(draft),
        );
        final name = field.relation.displayLabelOf(record);
        final recommended =
            reason == null &&
            (input.defaultOptionMatch?.call(record, BeakFormReader(draft)) ??
                (input.defaultOption != null &&
                    field.target.primaryKeyOf(record) ==
                        field.target.primaryKeyOf(
                          draft.read(input.defaultOption!) ??
                              const BeakRecord(values: {}),
                        )));
        final separateBody =
            input.presentation == BeakRelationPresentation.cards &&
            !input.compact &&
            input.template != null &&
            (input.template!.details.isNotEmpty ||
                input.template!.footnote != null);
        return OiRadioTile<Object>.card(
          key: ValueKey(
            '${field.key}:${field.target.primaryKeyOf(record) ?? 'local'}',
          ),
          title: name,
          controlLeading:
              input.presentation == BeakRelationPresentation.cards &&
              !input.compact,
          bordered: input.presentation == BeakRelationPresentation.cards,
          indicator: input.compact
              ? OiRadioTileIndicator.none
              : input.presentation == BeakRelationPresentation.search
              ? OiRadioTileIndicator.check
              : OiRadioTileIndicator.radio,
          dense:
              input.presentation == BeakRelationPresentation.search ||
              input.compact,
          contentPadding:
              input.cardPadding ??
              (input.presentation == BeakRelationPresentation.search
                  ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
                  : input.compact
                  ? const EdgeInsets.all(12)
                  : const EdgeInsets.all(16)),
          titleWidget: input.template == null
              ? null
              : BeakRecordTemplateView(
                  template: input.template!,
                  record: record,
                  highlightQuery:
                      input.presentation == BeakRelationPresentation.search
                      ? query
                      : null,
                  titleTrailing: recommended && !input.compact
                      ? OiBadge.soft(
                          label:
                              input.defaultOptionLabel ??
                              BeakLocalizations.of(context).formDefaultOption,
                          color: OiBadgeColor.info,
                        )
                      : null,
                  avatarTone:
                      input.presentation == BeakRelationPresentation.search &&
                          selected != null &&
                          field.target.primaryKeyOf(selected) ==
                              field.target.primaryKeyOf(record)
                      ? BeakAvatarTone(
                          background: context.colors.surface,
                          foreground: context.colors.primary.base,
                        )
                      : null,
                  detailsLeading:
                      input.compact &&
                          selected != null &&
                          field.target.primaryKeyOf(selected) ==
                              field.target.primaryKeyOf(record)
                      ? OiIcon.raw(
                          OiIcons.check,
                          size: 12,
                          color: context.colors.primary.base,
                        )
                      : null,
                  part: separateBody
                      ? BeakRecordTemplatePart.identity
                      : BeakRecordTemplatePart.all,
                  inlineSubtitle:
                      input.presentation == BeakRelationPresentation.search
                      ? true
                      : null,
                ),
          bodyWidget: separateBody
              ? BeakRecordTemplateView(
                  template: input.template!,
                  record: record,
                  part: BeakRecordTemplatePart.details,
                )
              : null,
          value: field.target.primaryKeyOf(record) ?? field,
          groupValue: selected == null
              ? null
              : field.target.primaryKeyOf(selected) ?? field,
          subtitle: reason,
          enabled: enabled && reason == null,
          onChanged: (_) {
            if (field.target.primaryKeyOf(record) != null) {
              draft.select(field, record);
            }
          },
        );
      },
    );
  }
}

/// Shared asynchronous option surface; it owns only transient search text.
class _RecordOptions extends HookWidget {
  const _RecordOptions({
    required this.queryKey,
    required this.load,
    required this.label,
    required this.itemBuilder,
    this.itemsBuilder,
    required this.enabled,
    required this.search,
    this.grid = false,
    this.minCardWidthInPixels = 260,
    this.compactResults = false,
    this.searchPlaceholder = false,
    this.recordFilter,
    this.description,
    this.descriptionInline = false,
    this.divider = false,
    this.error,
    this.blockedMessage,
    this.onCreate,
    this.createLabel,
    this.createDescription,
    this.createIcon,
    this.toolbar,
    this.searchTrailing,
    this.pinnedItems = const [],
  });
  final Future<void> Function(String term)? onCreate;
  final String? createLabel;
  final String? createDescription;
  final IconData? createIcon;
  final Widget? toolbar;
  final Widget? searchTrailing;
  final List<BeakRecord> pinnedItems;
  final Object queryKey;
  final Future<BeakResult<List<BeakRecord>>> Function(String) load;
  final String label;
  final Widget Function(BeakRecord, String) itemBuilder;
  final Widget Function(List<BeakRecord>)? itemsBuilder;
  final bool enabled, search, grid, compactResults;
  final double minCardWidthInPixels;
  final bool searchPlaceholder;
  final bool descriptionInline, divider;
  final bool Function(BeakRecord record)? recordFilter;
  final String? description, error, blockedMessage;

  @override
  Widget build(BuildContext context) {
    final term = useState('');
    final requestedTerm = useState('');
    final retry = useState(0);
    final controller = useTextEditingController();
    useEffect(() {
      final timer = Timer(
        const Duration(milliseconds: 200),
        () => requestedTerm.value = term.value,
      );
      return timer.cancel;
    }, [term.value]);
    final request = useMemoized(
      () => blockedMessage == null
          ? load(requestedTerm.value)
          : Future.value(const BeakOk(<BeakRecord>[])),
      [queryKey, requestedTerm.value, retry.value, blockedMessage],
    );
    final snapshot = useFuture(request, preserveState: false);
    final loaded = snapshot.connectionState == ConnectionState.done
        ? snapshot.data
        : null;
    final failure = switch (loaded) {
      BeakErr(:final error) => error,
      _ => null,
    };
    final records = [
      ...pinnedItems,
      if (loaded case BeakOk(:final value)) ...value,
    ].where((record) => recordFilter?.call(record) ?? true).toList();
    final strings = BeakLocalizations.of(context);
    final create = createLabel ?? strings.formCreateNew;
    Widget createButton() => grid
        ? MergeSemantics(
            child: OiTappable(
              semanticLabel: create,
              onTap: enabled && blockedMessage == null
                  ? () => onCreate!(term.value)
                  : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 24),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OiIcon.raw(
                      createIcon ?? OiIcons.plus,
                      size: 14,
                      color: context.colors.primary.base,
                    ),
                    const SizedBox(width: 8),
                    OiLabel.body(create, color: context.colors.primary.base),
                  ],
                ),
              ),
            ),
          )
        : OiButton.ghost(
            label: create,
            size: OiButtonSize.small,
            icon: createIcon ?? OiIcons.plus,
            onTap: enabled && blockedMessage == null
                ? () => onCreate!(term.value)
                : null,
          );
    Widget createRow() => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        OiDivider(color: context.colors.borderSubtle),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: MergeSemantics(
            child: OiTappable(
              semanticLabel: create,
              onTap: enabled && blockedMessage == null
                  ? () => onCreate!(term.value)
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: context.colors.surfaceSubtle,
                          borderRadius: context.radius.md,
                        ),
                        child: OiIcon.raw(
                          createIcon ?? OiIcons.plus,
                          size: 16,
                          color: context.colors.primary.base,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            OiLabel.body(
                              create,
                              color: context.colors.primary.base,
                            ),
                            if (createDescription != null)
                              OiLabel.caption(
                                createDescription!,
                                color: context.colors.textMuted,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    final content = OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      gap: OiResponsive<double>(descriptionInline ? 8 : 12),
      children: [
        if ((!search || compactResults) &&
            (label.isNotEmpty || description != null))
          OiColumn(
            breakpoint: context.breakpoint,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            gap: const OiResponsive<double>(2),
            children: [
              if (descriptionInline)
                Row(
                  children: [
                    Expanded(child: OiLabel.h4(label)),
                    if (description != null)
                      Flexible(
                        child: OiLabel.caption(
                          description!,
                          color: context.colors.textMuted,
                          textAlign: TextAlign.end,
                        ),
                      ),
                  ],
                )
              else if (label.isNotEmpty)
                if (grid && onCreate != null)
                  OiRow(
                    breakpoint: context.breakpoint,
                    children: [
                      Expanded(child: OiLabel.h4(label)),
                      createButton(),
                    ],
                  )
                else
                  OiLabel.h4(label),
              if (description != null && !descriptionInline)
                OiLabel.body(description!, color: context.colors.textMuted),
            ],
          ),
        if (search)
          LayoutBuilder(
            builder: (context, constraints) {
              final input = Semantics(
                label: label,
                child: OiTextInput(
                  controller: controller,
                  label: compactResults || searchPlaceholder ? null : label,
                  placeholder: searchPlaceholder ? label : null,
                  leading: const OiIcon.decorative(icon: OiIcons.search),
                  enabled: enabled,
                  onChanged: (value) => term.value = value,
                ),
              );
              if (searchTrailing == null) return input;
              return constraints.maxWidth >= 600
                  ? Row(
                      children: [
                        Expanded(child: input),
                        const SizedBox(width: 12),
                        searchTrailing!,
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        input,
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: searchTrailing,
                        ),
                      ],
                    );
            },
          ),
        ?toolbar,

        if (blockedMessage != null)
          OiLabel.caption(blockedMessage!)
        else if (term.value != requestedTerm.value || loaded == null)
          OiProgress.linear(
            indeterminate: true,
            label: strings.formLoadingOptions,
          )
        else if (failure != null) ...[
          OiBanner.error(message: failure.message, dismissible: false),
          OiButton.ghost(
            label: strings.formRetryOptions,
            onTap: () => retry.value++,
          ),
        ] else if (records.isEmpty)
          OiLabel.caption(strings.formNoMatchingOptions)
        else if (itemsBuilder != null)
          itemsBuilder!(records)
        else if (grid)
          OiGrid(
            breakpoint: context.breakpoint,
            minColumnWidth: OiResponsive<double>(minCardWidthInPixels),
            gap: const OiResponsive<double>(12),
            stretchRows: true,
            children: records
                .map((record) => itemBuilder(record, term.value))
                .toList(),
          )
        else if (compactResults)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: SingleChildScrollView(
                  child: OiColumn(
                    breakpoint: context.breakpoint,
                    mainAxisSize: MainAxisSize.min,
                    gap: const OiResponsive<double>(4),
                    children: records
                        .map((record) => itemBuilder(record, term.value))
                        .toList(),
                  ),
                ),
              ),
              if (onCreate != null) ...[const SizedBox(height: 4), createRow()],
            ],
          )
        else
          ...records.map((record) => itemBuilder(record, term.value)),
        if (onCreate != null && !grid && (!compactResults || records.isEmpty))
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: createButton(),
          ),
        if (error != null) ...[
          OiLabel.caption(error!),
          OiButton.ghost(
            label: strings.formRetryOptions,
            onTap: () => retry.value++,
          ),
        ],
      ],
    );
    return !divider
        ? content
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              OiDivider(color: context.colors.borderSubtle),
              const SizedBox(height: 24),
              content,
            ],
          );
  }
}
