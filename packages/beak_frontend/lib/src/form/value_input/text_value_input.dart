part of '../beak_value_input.dart';

/// Free text, and every semantic value typed as text (money, decimals,
/// percentages, times, durations, JSON, passwords). Incomplete text stays in
/// the field and is reported through the input's error callback.
class _TextValueInput extends HookWidget {
  const _TextValueInput({required this.input});

  final BeakValueInput input;

  @override
  Widget build(BuildContext context) {
    final column = input.column;
    final semantic = column.semantic;
    final kind = semantic.kind;
    final value = input.value;
    final title = input._title;
    final maxLines = input.maxLines;
    final formatting = BeakFormatting.of(context);
    final strings = BeakLocalizations.of(context);
    final initialText = BeakInputCodec.text(column, value, formatting);
    final controller = useTextEditingController(text: initialText);
    final accepted = useRef(value);
    useEffect(() {
      if (value != accepted.value) {
        controller.text = initialText;
        accepted.value = value;
      }
      return null;
    }, [value, formatting]);

    void textChanged(String text) {
      final parsed = BeakInputCodec.parse(
        column,
        text,
        formatting,
        strings: strings,
      );
      input.onError(parsed.error);
      if (parsed.error == null) {
        accepted.value = parsed.value;
        input.onChanged(parsed.value);
      }
    }

    if (kind == BeakSemanticKind.password) {
      return OiTextInput.password(
        controller: controller,
        label: title,
        hint: input.description,
        error: input.error,
        enabled: input.enabled,
        onChanged: textChanged,
      );
    }
    final multiline = maxLines != null
        ? maxLines > 1
        : column is BeakJsonColumn || column is BeakTextColumn;
    final suffix = switch (kind) {
      BeakSemanticKind.money =>
        semantic.currencyFor(input.record) ?? formatting.currencyCode,
      BeakSemanticKind.percentage => '%',
      BeakSemanticKind.quantity => semantic.unit,
      _ => null,
    };
    return OiTextInput(
      controller: controller,
      label: title,
      semanticLabel: title.isEmpty ? column.label : title,
      hint: input.description,
      error: input.error,
      enabled: input.enabled,
      maxLines: maxLines ?? (multiline ? 6 : 1),
      minLines: maxLines != null && maxLines > 1 ? maxLines : null,
      maxLength: column.rules.whereType<BeakMaxLength>().firstOrNull?.maxLength,
      showCounter: input.showCounter ?? (maxLines != null && maxLines > 1),
      trailing: suffix == null ? null : OiLabel.caption(suffix),
      placeholder:
          input.placeholder ??
          switch (kind) {
            BeakSemanticKind.time => 'HH:mm:ss',
            BeakSemanticKind.duration => '0:00:00',
            BeakSemanticKind.money || BeakSemanticKind.exactDecimal =>
              '0${formatting.decimalSeparator}${'0' * semantic.scale}',
            _ => null,
          },
      textInputAction: multiline ? TextInputAction.newline : null,
      keyboardType: switch (kind) {
        BeakSemanticKind.email => TextInputType.emailAddress,
        BeakSemanticKind.url => TextInputType.url,
        BeakSemanticKind.phone => TextInputType.phone,
        BeakSemanticKind.money ||
        BeakSemanticKind.exactDecimal ||
        BeakSemanticKind.percentage => const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        _ => multiline ? TextInputType.multiline : null,
      },
      onChanged: textChanged,
    );
  }
}
