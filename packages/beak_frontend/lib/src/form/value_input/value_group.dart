part of '../beak_value_input.dart';

/// Stacks a field heading, a family's controls, and the input's description
/// and error, styled like the radio group or text field it stands in for.
class _ValueGroup extends StatelessWidget {
  const _ValueGroup({
    required this.input,
    required this.children,
    this.showLabel = true,
  });

  final BeakValueInput input;
  final List<Widget> children;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final radio =
        input.presentation == BeakInputPresentation.radio ||
        input.presentation == BeakInputPresentation.radioCards;
    final headingGap = radio
        ? input.groupLabelAsField
              ? (context.components.textInput?.labelGap ?? 8)
              : (context.components.radio?.groupLabelSpacing ?? 8)
        : 8.0;
    final headingStyle = radio
        ? input.groupLabelAsField
              ? context.components.textInput?.labelStyle ??
                    context.textTheme.body
              : context.components.radio?.groupLabelStyle ??
                    context.textTheme.body
        : context.textTheme.body;
    final title = input._title;
    return OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      gap: OiResponsive<double>(headingGap),
      children: [
        if (showLabel && title.isNotEmpty)
          OiFieldLabel(
            title,
            excludeLabelSemantics: false,
            style: headingStyle,
          ),
        OiColumn(
          breakpoint: context.breakpoint,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          gap: const OiResponsive<double>(8),
          children: [
            ...children,
            if (input.description case final description?)
              OiLabel.caption(description),
            if (input.error case final error?)
              OiLabel.caption(error, color: context.colors.error.base),
          ],
        ),
      ],
    );
  }
}

Object _typedList(List<Object> items, BeakPrimitiveType? type) =>
    switch (type) {
      BeakPrimitiveType.string when items.every((item) => item is String) =>
        items.whereType<String>().toList(),
      BeakPrimitiveType.integer when items.every((item) => item is int) =>
        items.whereType<int>().toList(),
      BeakPrimitiveType.decimal when items.every((item) => item is num) =>
        items.whereType<num>().map((value) => value.toDouble()).toList(),
      BeakPrimitiveType.boolean when items.every((item) => item is bool) =>
        items.whereType<bool>().toList(),
      null => items,
      _ => throw const BeakConfigurationException(
        'Choice values must match the declared primitive list type.',
      ),
    };
