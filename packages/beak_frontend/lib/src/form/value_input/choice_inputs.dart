part of '../beak_value_input.dart';

/// Free or suggested string tags.
class _TagsInput extends StatelessWidget {
  const _TagsInput({required this.input, required this.options});

  final BeakValueInput input;

  /// Suggested tags; null allows any tag.
  final List<BeakInputOption<Object>>? options;

  @override
  Widget build(BuildContext context) => OiTagInput(
    label: input._title,
    hint: input.description,
    error: input.error,
    enabled: input.enabled,
    tags: switch (input.value) {
      final List<String> values => values,
      _ => const [],
    },
    maxTags: input.column.semantic.maxItems,
    suggestions: options
        ?.where((option) => option.enabled)
        .map((option) => option.value)
        .whereType<String>()
        .toList(),
    allowCustomTags: options == null || input.allowCustom,
    onChanged: input._commit,
  );
}

/// One value out of fixed options: a searchable select, a radio group or
/// radio cards, or several values as checkboxes.
class _ChoiceInput extends StatelessWidget {
  const _ChoiceInput({required this.input, required this.options});

  final BeakValueInput input;
  final List<BeakInputOption<Object>> options;

  @override
  Widget build(BuildContext context) => switch (input.presentation) {
    BeakInputPresentation.multiSelect || BeakInputPresentation.checkboxGroup =>
      _MultiChoiceInput(input: input, options: options),
    BeakInputPresentation.radioCards => _RadioCardChoices(
      input: input,
      options: options,
    ),
    BeakInputPresentation.radio => _ValueGroup(
      input: input,
      children: [
        OiRadio<Object>(
          value: input.value,
          enabled: input.enabled,
          options: [
            for (final option in options)
              OiRadioOption(
                value: option.value,
                label: option.label,
                enabled: option.enabled,
              ),
          ],
          onChanged: input._commit,
        ),
      ],
    ),
    _ => OiSelect<Object>(
      label: input._title,
      hint: input.description,
      error: input.error,
      value: input.value,
      enabled: input.enabled,
      searchable: true,
      options: [
        for (final option in options)
          OiSelectOption(
            value: option.value,
            label: option.label,
            enabled: option.enabled,
          ),
      ],
      onChanged: input._commit,
    ),
  };
}

/// Several values out of fixed options, as checkboxes behind an optional
/// search field.
class _MultiChoiceInput extends HookWidget {
  const _MultiChoiceInput({required this.input, required this.options});

  final BeakValueInput input;
  final List<BeakInputOption<Object>> options;

  @override
  Widget build(BuildContext context) {
    final query = useState('');
    final selected = switch (input.value) {
      final List<Object> items => items,
      _ => const <Object>[],
    };
    final needle = query.value.toLowerCase();
    return _ValueGroup(
      input: input,
      children: [
        if (input.presentation == BeakInputPresentation.multiSelect)
          OiTextInput.search(
            onChanged: (text) => query.value = text,
            enabled: input.enabled,
          ),
        for (final option in options.where(
          (option) => option.label.toLowerCase().contains(needle),
        ))
          OiCheckbox(
            label: option.label,
            enabled: input.enabled && option.enabled,
            value: selected.contains(option.value),
            onChanged: (checked) => input._commit(
              _typedList([
                for (final item in selected)
                  if (item != option.value) item,
                if (checked) option.value,
              ], input.column.semantic.listItemType),
            ),
          ),
      ],
    );
  }
}

/// One value out of fixed options as radio cards, stacked or wrapped into
/// columns of at least the configured width.
class _RadioCardChoices extends StatelessWidget {
  const _RadioCardChoices({required this.input, required this.options});

  final BeakValueInput input;
  final List<BeakInputOption<Object>> options;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) return _ValueGroup(input: input, children: const []);
    final minWidth = input.choiceMinWidthInPixels;
    final titleStyle = context.components.radioTile?.titleStyle;
    final cards = <Widget>[
      for (final option in options)
        OiRadioTile<Object>.card(
          title: option.label,
          titleWidget: minWidth == null
              ? Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OiLabel.variant(
                      option.label,
                      variant: OiLabelVariant.bodyStrong,
                      style: titleStyle,
                    ),
                    if (option.description case final description?)
                      OiLabel.caption(description),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OiLabel.variant(
                      option.label,
                      variant: OiLabelVariant.bodyStrong,
                      style: titleStyle,
                    ),
                    if (option.description case final description?)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: OiLabel.caption(description),
                      ),
                  ],
                ),
          leading: option.icon == null
              ? null
              : OiIcon.decorative(icon: option.icon, size: 16),
          value: option.value,
          groupValue: input.value,
          onChanged: input._commit,
          enabled: input.enabled && option.enabled,
          controlLeading: true,
          contentPadding: input.choiceCardPadding,
        ),
    ];
    return _ValueGroup(
      input: input,
      children: [
        if (minWidth == null)
          ...cards
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = ((constraints.maxWidth + 12) / (minWidth + 12))
                  .floor()
                  .clamp(1, cards.length);
              final width =
                  (constraints.maxWidth - (columns - 1) * 12) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final card in cards) SizedBox(width: width, child: card),
                ],
              );
            },
          ),
      ],
    );
  }
}
