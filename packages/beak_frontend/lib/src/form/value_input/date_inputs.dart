part of '../beak_value_input.dart';

/// A calendar date, with suggested dates as presets, a segmented control or
/// toggle buttons beside the picker.
class _CalendarDateInput extends StatelessWidget {
  const _CalendarDateInput({required this.input});

  final BeakValueInput input;

  void _pick(DateTime? date) => input._commit(
    date == null ? null : BeakDate(date.year, date.month, date.day),
  );

  @override
  Widget build(BuildContext context) {
    final formatting = BeakFormatting.of(context);
    final shortcuts = input.dateShortcuts;
    final title = input._title;
    final selected = switch (input.value) {
      final BeakDate date => date,
      _ => null,
    };
    if (shortcuts.isNotEmpty && shortcuts.length <= 4) {
      return _ValueGroup(
        input: input,
        children: [
          OiDateInput(
            semanticLabel: title.isEmpty ? input.column.label : title,
            enabled: input.enabled,
            dateFormat: formatting.dateInputPattern,
            locale: formatting.locale,
            value: selected?.toDateTime(),
            presets: [
              for (final shortcut in shortcuts)
                OiDatePreset(
                  date: shortcut.value.toDateTime(),
                  label: shortcut.label,
                  enabled: shortcut.enabled,
                ),
            ],
            onChanged: _pick,
          ),
        ],
      );
    }
    final picker = OiDateInput(
      label: shortcuts.isEmpty ? title : null,
      hint: shortcuts.isEmpty ? input.description : null,
      error: shortcuts.isEmpty ? input.error : null,
      enabled: input.enabled,
      dateFormat: formatting.dateInputPattern,
      locale: formatting.locale,
      value: selected?.toDateTime(),
      onChanged: _pick,
    );
    if (shortcuts.isEmpty) return picker;
    final strings = BeakLocalizations.of(context);
    return _ValueGroup(
      input: input,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (shortcuts.length <= 5)
              OiSegmentedControl<BeakDate?>(
                semanticLabel: strings.formDateShortcuts(title),
                segments: [
                  for (final shortcut in shortcuts)
                    OiSegment(
                      value: shortcut.value,
                      label: shortcut.label,
                      enabled: shortcut.enabled,
                    ),
                ],
                selected: selected,
                enabled: input.enabled,
                onChanged: input._commit,
              )
            else
              for (final shortcut in shortcuts)
                OiToggleButton(
                  label: shortcut.label,
                  semanticLabel: shortcut.label,
                  selected: input.value == shortcut.value,
                  enabled: input.enabled && shortcut.enabled,
                  onChanged: (_) => input._commit(shortcut.value),
                ),
            Semantics(
              label: strings.formPickDate,
              child: SizedBox(width: 180, child: picker),
            ),
          ],
        ),
      ],
    );
  }
}

/// An instant, edited in the panel's time zone.
class _DateTimeInput extends StatelessWidget {
  const _DateTimeInput({required this.input});

  final BeakValueInput input;

  @override
  Widget build(BuildContext context) {
    final formatting = BeakFormatting.of(context);
    return OiDateTimeInput(
      label: input._title,
      hint: input.description,
      error: input.error,
      enabled: input.enabled,
      dateFormat: formatting.dateInputPattern,
      locale: formatting.locale,
      value: switch (input.value) {
        final DateTime instant => formatting.toEditorDateTime(instant),
        _ => null,
      },
      onChanged: (edited) => input._commit(
        edited == null ? null : formatting.fromEditorDateTime(edited),
      ),
    );
  }
}
