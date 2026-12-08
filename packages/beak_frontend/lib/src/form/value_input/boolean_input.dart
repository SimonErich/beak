part of '../beak_value_input.dart';

enum _BooleanValue { unset, yes, no }

/// A boolean as one checkbox, or a three-state yes/no/unset radio group.
class _BooleanInput extends StatelessWidget {
  const _BooleanInput({required this.input, required this.tristate});

  final BeakValueInput input;

  /// Whether the field may stay unset, which needs an explicit empty choice.
  final bool tristate;

  @override
  Widget build(BuildContext context) {
    if (!tristate) {
      return _ValueGroup(
        input: input,
        showLabel: false,
        children: [
          OiCheckbox(
            label: input._title,
            enabled: input.enabled,
            value: input.value == true,
            onChanged: input._commit,
          ),
        ],
      );
    }
    final strings = BeakLocalizations.of(context);
    final (trueLabel, falseLabel) = switch (input.column) {
      BeakBoolColumn(:final trueLabel, :final falseLabel) => (
        trueLabel,
        falseLabel,
      ),
      _ => (null, null),
    };
    return _ValueGroup(
      input: input,
      children: [
        OiRadio<_BooleanValue>(
          enabled: input.enabled,
          value: switch (input.value) {
            true => _BooleanValue.yes,
            false => _BooleanValue.no,
            _ => _BooleanValue.unset,
          },
          options: [
            OiRadioOption(
              value: _BooleanValue.unset,
              label: strings.formNotSet,
            ),
            OiRadioOption(
              value: _BooleanValue.yes,
              label: trueLabel ?? strings.yes,
            ),
            OiRadioOption(
              value: _BooleanValue.no,
              label: falseLabel ?? strings.no,
            ),
          ],
          onChanged: (next) => input._commit(switch (next) {
            _BooleanValue.yes => true,
            _BooleanValue.no => false,
            _BooleanValue.unset => null,
          }),
        ),
      ],
    );
  }
}
