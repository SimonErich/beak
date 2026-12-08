part of '../beak_value_input.dart';

/// An embedded object edited field by field through its declared schema.
class _ObjectInput extends HookWidget {
  const _ObjectInput({required this.input, required this.schema});

  final BeakValueInput input;
  final BeakObjectSchema schema;

  @override
  Widget build(BuildContext context) {
    final childErrors = useRef(<String, String>{});
    final object = switch (input.value) {
      final BeakJsonObject item => item,
      _ => const BeakJsonObject({}),
    };
    return _ValueGroup(
      input: input,
      children: [
        for (final child in schema.columns)
          BeakValueInput(
            key: ValueKey(child.key),
            column: child,
            value: schema.readValue<Object>(child, object),
            record: schema.toRecord(object),
            enabled: input.enabled,
            onChanged: (next) =>
                input.onChanged(schema.write(child, object, next)),
            onError: (message) {
              if (message == null) {
                childErrors.value.remove(child.key);
              } else {
                childErrors.value[child.key] = '${child.label}: $message';
              }
              input.onError(
                childErrors.value.isEmpty
                    ? null
                    : childErrors.value.values.join(' '),
              );
            },
          ),
      ],
    );
  }
}

/// A list of plain values, each edited by the editor of its item type.
class _ListInput extends StatelessWidget {
  const _ListInput({required this.input});

  final BeakValueInput input;

  @override
  Widget build(BuildContext context) {
    final semantic = input.column.semantic;
    final itemLabel = BeakLocalizations.of(context).formListValue;
    final itemColumn = _primitiveColumn(semantic.listItemType, itemLabel);
    return OiArrayInput<Object>(
      label: input._title,
      error: input.error,
      items: switch (input.value) {
        final List<Object> items => items,
        _ => const <Object>[],
      },
      minItems: semantic.minItems,
      maxItems: semantic.maxItems,
      addable: input.enabled,
      removable: input.enabled,
      reorderable: input.enabled,
      createEmpty: () => switch (semantic.listItemType) {
        BeakPrimitiveType.integer => 0,
        BeakPrimitiveType.decimal => 0.0,
        BeakPrimitiveType.boolean => false,
        _ => '',
      },
      onChanged: (next) =>
          input._commit(_typedList(next, semantic.listItemType)),
      itemBuilder: (context, index, item, update) => BeakValueInput(
        column: itemColumn,
        value: item,
        label: itemLabel,
        enabled: input.enabled,
        onChanged: (next) {
          if (next != null) update(next);
        },
        onError: input.onError,
      ),
    );
  }
}

/// The column one list item is edited as, labelled [label].
BeakColumn _primitiveColumn(BeakPrimitiveType? type, String label) =>
    switch (type) {
      BeakPrimitiveType.integer => BeakIntColumn(key: 'value', label: label),
      BeakPrimitiveType.decimal => BeakDecimalColumn(
        key: 'value',
        label: label,
      ),
      BeakPrimitiveType.boolean => BeakBoolColumn(key: 'value', label: label),
      _ => BeakStringColumn(key: 'value', label: label),
    };
