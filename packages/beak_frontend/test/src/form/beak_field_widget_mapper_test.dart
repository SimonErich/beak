import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/beak_frontend.dart';
import 'package:beak_frontend/src/form/beak_field_widget_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

BeakScalarField<T> _field<T extends Object>(BeakColumn column) =>
    BeakScalarField<T>(model: const _Order(), column: column);

BeakInputEditor _editorOf(BeakInput<Object> input) =>
    beakInputEditorFor(input, const _Order());

/// One decision picks the editor family of every scalar input.
void main() {
  test('a plain column gets its plain field', () {
    expect(
      _editorOf(_field<String>(_Order.title).input()),
      BeakInputEditor.field,
    );
    expect(_editorOf(_field<bool>(_Order.paid).input()), BeakInputEditor.field);
  });

  test('columns a plain field cannot edit get the value input', () {
    for (final column in [
      _Order.notes,
      _Order.placedAt,
      _Order.customerId,
      _Order.confirmed,
    ]) {
      expect(
        _editorOf(_field<Object>(column).input()),
        BeakInputEditor.value,
        reason: column.key,
      );
    }
  });

  test('a placement asking for choices gets the value input', () {
    expect(
      _editorOf(
        BeakInput<String>(
          field: _field<String>(_Order.title),
          choices: (_) => const [BeakInputOption('a', 'A')],
        ),
      ),
      BeakInputEditor.value,
    );
    expect(
      _editorOf(_field<String>(_Order.title).inputText(maxLines: 3)),
      BeakInputEditor.value,
    );
  });

  test('an amount gets the currency field', () {
    expect(
      _editorOf(_field<num>(_Order.total).inputCurrency()),
      BeakInputEditor.currency,
    );
  });

  test('an attribute wins over every other reason', () {
    expect(
      _editorOf(
        _field<String>(
          _Order.title,
        ).inputAttribute(type: (_) => BeakAttributeType.number),
      ),
      BeakInputEditor.attribute,
    );
  });
}

final class _Order extends BeakModel {
  const _Order();

  static const title = BeakStringColumn(key: 'title', label: 'Title');
  static const paid = BeakBoolColumn(key: 'paid', label: 'Paid');
  static const confirmed = BeakBoolColumn(
    key: 'confirmed',
    label: 'Confirmed',
    tristate: true,
  );
  static const notes = BeakJsonColumn(key: 'notes', label: 'Notes');
  static const placedAt = BeakDateTimeColumn(key: 'placed_at', label: 'Placed');
  static const customerId = BeakStringColumn(
    key: 'customer_id',
    label: 'Customer',
  );
  static const total = BeakDecimalColumn(key: 'total', label: 'Total');

  static const customer = BeakBelongsTo(
    key: 'customer',
    label: 'Customer',
    relatedTable: 'customers',
    displayColumnKey: 'name',
    foreignKey: 'customer_id',
  );

  @override
  String get table => 'orders';

  @override
  String get displayColumnKey => 'title';

  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'ID'),
    title,
    paid,
    confirmed,
    notes,
    placedAt,
    customerId,
    total,
  ];

  @override
  List<BeakRelationship> get relationships => const [customer];
}
