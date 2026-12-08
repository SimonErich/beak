part of '../beak_configured_form.dart';

/// The dot beside an item that changed since the record loaded.
class _ChangeMarker extends StatelessWidget {
  const _ChangeMarker({required this.description});

  /// What the dot means, for screen readers.
  final String description;

  @override
  Widget build(BuildContext context) => Semantics(
    label: description,
    child: SizedBox.square(
      dimension: 6,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.colors.primary.base,
          shape: BoxShape.circle,
        ),
      ),
    ),
  );
}

/// An editor whose label carries the change marker once its field differs
/// from the loaded record, registered as the field's error anchor.
class _MarkedField extends StatelessWidget {
  const _MarkedField({
    required this.draft,
    required this.field,
    required this.readOnly,
    required this.child,
  });

  final BeakDraftRecord draft;
  final BeakFieldRef<Object> field;
  final bool readOnly;

  /// The field's editor.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (readOnly || !draft.session.showChangeIndicators) {
      return _ErrorAnchor(
        draft: draft,
        field: field,
        enabled: !readOnly,
        child: child,
      );
    }
    final theme = OiTheme.of(context);
    return _ErrorAnchor(
      draft: draft,
      field: field,
      enabled: true,
      child: OiTheme(
        data: draft.fieldChanged(field)
            ? theme.copyWith(
                components: theme.components.copyWith(
                  textInput:
                      (theme.components.textInput ??
                              const OiTextInputThemeData())
                          .copyWith(
                            labelMarkerColor: context.colors.primary.base,
                            labelMarkerDescription: BeakLocalizations.of(
                              context,
                            ).formModified,
                          ),
                ),
              )
            : theme,
        child: child,
      ),
    );
  }
}

/// One scalar input: its read view, or the editor [beakInputEditorFor] picks.
class _ScalarInput extends StatelessWidget {
  const _ScalarInput({
    required this.input,
    required this.draft,
    required this.readOnly,
    this.showLabel = true,
  });
  final bool showLabel;
  final BeakInput<Object> input;
  final BeakDraftRecord draft;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final definition = input.attributeDefinition?.call(BeakFormReader(draft));
    final label =
        input.labelBuilder?.call(BeakFormReader(draft)) ??
        input.label ??
        definition?.label ??
        input.field.label;
    if (readOnly) {
      return _LabeledValue(
        label: showLabel ? label : null,
        child: _ScalarValue(input: input, draft: draft, label: label),
      );
    }
    final enabled =
        !input.readOnly && input.derive == null && draft.isInteractive(input);
    final error = draft.errors[input.field.key]?.join(' ');
    return switch (beakInputEditorFor(input, draft.model)) {
      BeakInputEditor.attribute => _AttributeEditor(
        input: input,
        draft: draft,
        definition: definition,
        label: label,
        enabled: enabled,
        error: error,
      ),
      BeakInputEditor.value => _ValueEditor(
        input: input,
        draft: draft,
        label: showLabel ? label : '',
        enabled: enabled,
        error: error,
      ),
      BeakInputEditor.currency => BeakCurrencyField(
        input: input,
        draft: draft,
        enabled: enabled,
      ),
      BeakInputEditor.field => _FieldEditor(
        input: input,
        draft: draft,
        label: label,
        enabled: enabled,
        error: error,
      ),
    };
  }
}

/// The read view of a scalar input's value.
class _ScalarValue extends StatelessWidget {
  const _ScalarValue({
    required this.input,
    required this.draft,
    required this.label,
  });
  final BeakInput<Object> input;
  final BeakDraftRecord draft;

  /// The input's label, the alternative text of a stored image.
  final String label;

  @override
  Widget build(BuildContext context) {
    final column = input.field.column;
    final formatting = BeakFormatting.of(context);
    final choices = input.choices?.call(BeakFormReader(draft));
    if (choices != null) {
      final value = draft.read(input.field);
      String choiceLabel(Object? item) =>
          choices.where((option) => option.value == item).firstOrNull?.label ??
          formatting.format(item, BeakValueFormat.text);
      return OiLabel.body(
        value is Iterable<Object>
            ? value.map(choiceLabel).join(', ')
            : choiceLabel(value),
      );
    }
    if ((
          column.semantic.objectSchema,
          column.semantic.tryDecode(draft.snapshot[column.key]),
        )
        case (final BeakObjectSchema schema, final BeakJsonObject object)) {
      return BeakObjectView(schema: schema, value: object);
    }
    if ((column, draft.snapshot[column.key]?.raw) case (
      BeakImageColumn(),
      final String key,
    )) {
      return BeakStoredImage(
        column: column,
        storageKey: key,
        alt: label,
        table: draft.model.table,
        client: draft.session.uploader,
      );
    }
    if (input.currency) {
      return OiLabel.body(switch (draft.snapshot[column.key]?.raw) {
        final num amount => formatting.currency(
          input.minorUnits
              ? amount / math.pow(10, input.currencyScale)
              : amount,
        ),
        _ => formatting.emptyValue,
      });
    }
    // Start-aligned, so an enum badge or a boolean hugs its content instead
    // of stretching across the card.
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: renderBeakField(
        context,
        field: input.field,
        record: draft.snapshot,
        renderContext: BeakContext.detail,
      ),
    );
  }
}

/// A string-backed attribute whose editor follows its live definition.
class _AttributeEditor extends StatelessWidget {
  const _AttributeEditor({
    required this.input,
    required this.draft,
    required this.definition,
    required this.label,
    required this.enabled,
    required this.error,
  });
  final BeakInput<Object> input;
  final BeakDraftRecord draft;
  final BeakAttributeDefinition? definition;
  final String label;
  final bool enabled;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final column = input.field.column;
    final controller = draft.controller;
    return BeakAttributeInput(
      type:
          definition?.type ??
          input.attributeType?.call(BeakFormReader(draft)) ??
          BeakAttributeType.text,
      value: controller.valueOf<String>(column),
      label: label,
      description: input.description ?? definition?.description ?? column.hint,
      options: switch (definition) {
        final definition? => [
          for (final choice in definition.choices)
            BeakInputOption(choice, choice),
        ],
        null => input.choices?.call(BeakFormReader(draft)) ?? const [],
      },
      enabled: enabled,
      error: controller.inputErrors[column.key] ?? error,
      onChanged: (value) => controller.setValue(column, value),
      onError: (message) => controller.setInputError(column, message),
    );
  }
}

/// Beak's value input with the presentation the placement asks for.
class _ValueEditor extends StatelessWidget {
  const _ValueEditor({
    required this.input,
    required this.draft,
    required this.label,
    required this.enabled,
    required this.error,
  });
  final BeakInput<Object> input;
  final BeakDraftRecord draft;
  final String label;
  final bool enabled;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final column = input.field.column;
    final editor = BeakBoundValueInput(
      controller: draft.controller,
      column: column,
      label: label,
      description: input.description ?? column.hint,
      enabled: enabled,
      error: error,
      presentation: input.presentation,
      choices: input.choices?.call(BeakFormReader(draft)),
      choiceMinWidthInPixels: input.choiceMinWidthInPixels,
      controlWidthInPixels: input.controlWidthInPixels,
      choiceCardPadding: input.choiceCardPadding,
      groupLabelAsField: input.groupLabelAsField,
      allowCustom: input.allowCustom,
      maxLines: input.maxLines,
      placeholder: input.placeholder,
      showCounter: input.showCounter,
      dateShortcuts:
          input.dateShortcuts?.call(BeakFormReader(draft)) ?? const [],
    );
    if (input.controlHeightInPixels == null &&
        input.multilineContentPadding == null) {
      return editor;
    }
    final theme = OiTheme.of(context);
    return OiTheme(
      data: theme.copyWith(
        components: theme.components.copyWith(
          textInput:
              (theme.components.textInput ?? const OiTextInputThemeData())
                  .copyWith(
                    height: input.controlHeightInPixels,
                    multilineContentPadding: input.multilineContentPadding
                        ?.resolve(Directionality.of(context)),
                  ),
        ),
      ),
      child: editor,
    );
  }
}

/// The plain `OiAf*` field for the column, with any error the field itself
/// does not already show.
class _FieldEditor extends StatelessWidget {
  const _FieldEditor({
    required this.input,
    required this.draft,
    required this.label,
    required this.enabled,
    required this.error,
  });
  final BeakInput<Object> input;
  final BeakDraftRecord draft;
  final String label;
  final bool enabled;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final column = input.field.column;
    final controller = draft.controller;
    final error = this.error;
    return OiAfScope(
      rawController: controller,
      messageResolver: const OiAfDefaultMessageResolver(),
      child: OiColumn(
        breakpoint: context.breakpoint,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          beakFormFieldFor(
                controller: controller,
                column: column,
                label: label,
                description: input.description ?? column.hint,
                enabled: enabled,
                obscureText: input.obscureText,
                uploader: draft.session.uploader,
                filePicker: draft.session.filePicker,
              ) ??
              const SizedBox.shrink(),
          if (error != null &&
              controller.getError(controller.slotOf(column)) != error)
            OiLabel.caption(error, color: context.colors.error.base),
        ],
      ),
    );
  }
}
