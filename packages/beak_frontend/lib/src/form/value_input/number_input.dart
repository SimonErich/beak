part of '../beak_value_input.dart';

/// A plain integer or decimal, as a number field or, for an integer shown as
/// a quantity, a stepper bounded by the column's limits and rules.
class _NumberInput extends StatelessWidget {
  const _NumberInput({required this.input});

  final BeakValueInput input;

  @override
  Widget build(BuildContext context) {
    final column = input.column;
    final semantic = column.semantic;
    final title = input._title;
    if (column case final BeakIntColumn integer
        when input.presentation == BeakInputPresentation.quantity) {
      final minimum =
          [
            if (integer.min != null) integer.min!,
            for (final rule in column.rules.whereType<BeakMin>())
              rule.min.ceil(),
          ].fold<int?>(
            null,
            (bound, next) => bound == null || next > bound ? next : bound,
          ) ??
          0;
      final maximum =
          [
            if (integer.max != null) integer.max!,
            for (final rule in column.rules.whereType<BeakMax>())
              rule.max.floor(),
          ].fold<int?>(
            null,
            (bound, next) => bound == null || next < bound ? next : bound,
          ) ??
          0x7fffffff;
      return _ValueGroup(
        input: input,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OiQuantitySelector(
              width: input.controlWidthInPixels,
              value: switch (input.value) {
                final int count => count,
                _ => 0,
              },
              label: title.isEmpty ? column.label : title,
              min: minimum,
              max: maximum,
              compact: true,
              disabled: !input.enabled,
              onChange: (next) => input._commit(next.clamp(minimum, maximum)),
            ),
          ),
        ],
      );
    }
    return OiNumberInput(
      label: title,
      hint:
          input.description ??
          (semantic.kind == BeakSemanticKind.fileSize
              ? BeakLocalizations.of(context).formBytes
              : semantic.unit),
      error: input.error,
      value: switch (input.value) {
        final num number => number.toDouble(),
        _ => null,
      },
      enabled: input.enabled,
      decimalPlaces: switch (column) {
        BeakIntColumn() => 0,
        BeakDecimalColumn(:final precision) => precision,
        _ => null,
      },
      onChanged: (next) =>
          input._commit(column is BeakIntColumn ? next?.toInt() : next),
    );
  }
}
