part of 'beak_filter_bar.dart';

double? _doubleOf(Object? raw) => switch (raw) {
  final num number => number.toDouble(),
  _ => null,
};

class _NumberRangeControl extends HookWidget {
  const _NumberRangeControl({
    required this.def,
    required this.onChanged,
    this.initial,
  });
  final BeakFilter? initial;
  final BeakNumberRangeFilter def;
  final void Function(double? minimum, double? maximum) onChanged;
  @override
  Widget build(BuildContext context) {
    final bounds = beakFilterRange(initial);
    final formatted = switch (def.field) {
      final BeakFormattedField<num> field => field,
      _ => null,
    };
    final currency = formatted?.format == BeakValueFormat.currency;
    final scale = formatted?.minorUnits == true
        ? math.pow(10, formatted!.scale).toDouble()
        : 1.0;
    final minimum = useState<double?>(_doubleOf(bounds.$1?.raw));
    final maximum = useState<double?>(_doubleOf(bounds.$2?.raw));
    final digits = currency
        ? formatted?.scale ?? 2
        : def.column is BeakIntColumn
        ? 0
        : null;
    Widget input({required bool lower}) => OiNumberInput(
      label: lower
          ? def.minimumLabel ?? '${def.label} ≥'
          : def.maximumLabel ?? '${def.label} ≤',
      value: (lower ? minimum.value : maximum.value) == null
          ? null
          : (lower ? minimum.value! : maximum.value!) / scale,
      decimalPlaces: digits,
      showSteppers: !currency,
      placeholder: def.placeholder,
      suffix: currency
          ? OiLabel.body(
              BeakFormatting.of(context).currencySymbol,
              color: context.colors.textMuted,
            )
          : null,
      onChanged: (value) {
        final stored = value == null
            ? null
            : formatted?.minorUnits == true
            ? (value * scale).roundToDouble()
            : value;
        if (lower) {
          minimum.value = stored;
        } else {
          maximum.value = stored;
        }
        onChanged(minimum.value, maximum.value);
      },
    );
    if (!def.showMinimum) return input(lower: false);
    if (!def.showMaximum) return input(lower: true);
    return Wrap(
      spacing: 12,
      children: [
        SizedBox(width: 140, child: input(lower: true)),
        SizedBox(width: 140, child: input(lower: false)),
      ],
    );
  }
}

class _RelationFilterControl extends HookWidget {
  const _RelationFilterControl({
    required this.def,
    required this.dataSource,
    required this.onChanged,
    this.initial,
  });
  final BeakFilter? initial;
  final BeakRelationSelectFilter def;
  final BeakDataSource? dataSource;
  final ValueChanged<BeakRecord?> onChanged;
  @override
  Widget build(BuildContext context) {
    final container = beakDependencies(context);
    final source = dataSource ?? container.maybeGet<BeakDataSource>();
    final initialId = _relationIdentity(initial);
    final selected = useState<BeakRecord?>(
      initialId == null
          ? null
          : BeakRecord(
              values: {def.relationField.target.primaryKey.key: initialId},
            ),
    );
    final error = useState<BeakException?>(null);
    final requests = useRef(0);
    final latest = useRef<Future<List<BeakRecord>>?>(null);
    final reads = useMemoized(
      () => source == null ? null : BeakFilterReads(source),
      [source],
    );
    if (source == null || reads == null) {
      return OiLabel.caption(BeakLocalizations.of(context).unavailable);
    }
    return _RelatedChoices(
      source: source,
      reads: reads,
      def: def,
      selected: selected.value,
      error: error.value,
      search: (term) async {
        Future<List<BeakRecord>> run() async {
          final request = ++requests.value;
          final result = await reads.searchOptions(def, term);
          if (!context.mounted || request != requests.value) return const [];
          return switch (result) {
            BeakOk(:final value) => () {
              error.value = null;
              return value;
            }(),
            BeakErr(error: final failure) => () {
              error.value = failure;
              return <BeakRecord>[];
            }(),
          };
        }

        var pending = run();
        latest.value = pending;
        while (context.mounted) {
          final records = await pending;
          if (identical(pending, latest.value)) return records;
          pending = latest.value!;
        }
        return const [];
      },
      onSelect: (record) {
        selected.value = record;
        onChanged(record);
      },
      onResolved: (record) => selected.value = record,
      onFailure: (failure) => error.value = failure,
    );
  }
}

class _RelatedChoices extends HookWidget {
  const _RelatedChoices({
    required this.source,
    required this.reads,
    required this.def,
    required this.selected,
    required this.error,
    required this.search,
    required this.onSelect,
    required this.onResolved,
    required this.onFailure,
  });
  final BeakDataSource source;
  final BeakFilterReads reads;
  final BeakRelationSelectFilter def;
  final BeakRecord? selected;
  final BeakException? error;
  final Future<List<BeakRecord>> Function(String) search;
  final ValueChanged<BeakRecord?> onSelect;
  final ValueChanged<BeakRecord> onResolved;
  final ValueChanged<BeakException?> onFailure;
  @override
  Widget build(BuildContext context) {
    final revision = useBeakDataRevision(
      source,
      table: def.relationField.target.table,
    );
    final retry = useState(0);
    final selectedId = selected == null
        ? null
        : def.relationField.target.primaryKeyOf(selected!);
    useEffect(() {
      if (selectedId == null) return null;
      var active = true;
      Future<void> resolve() async {
        final result = await reads.option(def, selectedId);
        if (!active) return;
        switch (result) {
          case BeakOk(:final value):
            onResolved(value);
          case BeakErr(:final error):
            onFailure(error);
        }
      }

      resolve();
      return () => active = false;
    }, [reads, selectedId, revision]);
    final items = useMemoized(() => <BeakRecord>[], [revision, retry.value]);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OiComboBox<BeakRecord>(
          label: def.label,
          items: items,
          labelOf: def.relationField.relation.displayLabelOf,
          value: selected,
          error: error?.message,
          search: search,
          onSelect: onSelect,
        ),
        if (error != null)
          OiButton.ghost(
            label: BeakLocalizations.of(context).retry,
            onTap: () => retry.value++,
          ),
      ],
    );
  }
}

BeakValue? _relationIdentity(BeakFilter? filter) => switch (filter) {
  BeakRelationFilter(:final filter) => _relationIdentity(filter),
  BeakFieldFilter(operator: BeakOperator.eq, :final value) => value,
  _ => null,
};

class _TextFilterControl extends HookWidget {
  const _TextFilterControl({
    required this.label,
    required this.initial,
    required this.onChanged,
  });
  final String label;
  final String initial;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final text = useTextEditingController(text: initial);
    return OiTextInput(label: label, controller: text, onChanged: onChanged);
  }
}

class _ChoiceFilterControl extends HookWidget {
  const _ChoiceFilterControl({
    required this.def,
    required this.selected,
    required this.onChanged,
    this.source,
    this.countQuery,
  });
  final BeakChoiceFilter def;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final BeakDataSource? source;
  final BeakQuerySpec? countQuery;
  void _change(String key, bool value) {
    final next = {...selected};
    if (value) {
      next.add(key);
    } else {
      next.remove(key);
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final query = countQuery ?? def.field.model.query();
    final data = source;
    final reads = useMemoized(
      () => data == null ? null : BeakFilterReads(data),
      [data],
    );
    final counts = useBeakRead<Map<String, num>>(
      () async => BeakOk(
        def.showCounts && reads != null
            ? await reads.choiceCounts(def, query)
            : const <String, num>{},
      ),
      initial: const {},
      keys: [
        reads,
        query,
        def.showCounts,
        for (final choice in def.options) (choice.key, choice.filter),
      ],
      source: source,
      table: query.table,
    ).data;
    String labelOf(BeakFilterChoice option) => switch (counts[option.key]) {
      final num count when def.showCounts =>
        '${option.label} (${count.round()})',
      _ => option.label,
    };
    if (def.presentation == BeakChoiceFilterPresentation.select) {
      return OiSelect<String>(
        label: def.showLabel ? def.label : null,
        value: selected.firstOrNull ?? '',
        options: [
          OiSelectOption(
            value: '',
            label: def.allLabel ?? BeakLocalizations.of(context).all,
          ),
          for (final option in def.options)
            OiSelectOption(value: option.key, label: labelOf(option)),
        ],
        onChanged: (value) =>
            onChanged(value == null || value.isEmpty ? {} : {value}),
      );
    }
    if (def.presentation == BeakChoiceFilterPresentation.combobox) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          OiLabel.bodyStrong(def.label),
          const SizedBox(height: 8),
          OiComboBox<BeakFilterChoice>(
            label: def.label,
            showLabel: false,
            addItemLabel: def.addItemLabel,
            placeholder: def.addItemLabel,
            labelOf: labelOf,
            items: def.options,
            multiSelect: true,
            selectedValues: [
              for (final option in def.options)
                if (selected.contains(option.key)) option,
            ],
            onMultiSelect: (choices) =>
                onChanged({for (final choice in choices) choice.key}),
          ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (def.showLabel) ...[
          OiLabel.bodyStrong(def.label),
          const SizedBox(height: 8),
        ],
        switch (def.presentation) {
          BeakChoiceFilterPresentation.radio => OiRadio<String>(
            direction: Axis.horizontal,
            value: selected.firstOrNull ?? '',
            options: [
              OiRadioOption(
                value: '',
                label: def.allLabel ?? BeakLocalizations.of(context).all,
              ),
              for (final option in def.options)
                OiRadioOption(value: option.key, label: labelOf(option)),
            ],
            onChanged: (value) => onChanged(value.isEmpty ? {} : {value}),
          ),
          BeakChoiceFilterPresentation.chips => Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in def.options)
                OiFilterChip(
                  label: labelOf(option),
                  semanticLabel: labelOf(option),
                  selected: selected.contains(option.key),
                  dashed: false,
                  showAddIcon: false,
                  onTap: () =>
                      _change(option.key, !selected.contains(option.key)),
                ),
            ],
          ),
          _ => LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth < 360 ? 1 : def.columns;
              final width =
                  (constraints.maxWidth - 24 * (columns - 1)) / columns;
              return Wrap(
                spacing: 24,
                runSpacing: 8,
                children: [
                  for (final option in def.options)
                    SizedBox(
                      width: width,
                      child: Row(
                        children: [
                          Expanded(
                            child: OiCheckbox(
                              label: option.label,
                              value: selected.contains(option.key),
                              onChanged: (value) => _change(option.key, value),
                            ),
                          ),
                          if (def.showCounts)
                            OiLabel.body(
                              counts[option.key]?.toString() ?? '—',
                              color: context.colors.textMuted,
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        },
      ],
    );
  }
}
