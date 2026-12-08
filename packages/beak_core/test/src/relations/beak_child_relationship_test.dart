import 'package:beak_core/beak_core.dart';
import 'package:test/test.dart';

/// The foreign key a parent-side relationship resolves through, or `null`.
String? _childForeignKey(BeakRelationship relation) => switch (relation) {
  BeakChildRelationship(:final foreignKey) => foreignKey,
  BeakBelongsTo() || BeakBelongsToMany() => null,
};

void main() {
  const items = BeakHasMany(
    key: 'items',
    label: 'Items',
    relatedTable: 'order_items',
    displayColumnKey: 'label',
    foreignKey: 'order_id',
    owned: true,
  );
  const invoice = BeakHasOne(
    key: 'invoice',
    label: 'Invoice',
    relatedTable: 'invoices',
    displayColumnKey: 'number',
    foreignKey: 'order_id',
  );

  test('has-many and has-one are both child relationships', () {
    expect(items, isA<BeakChildRelationship>());
    expect(invoice, isA<BeakChildRelationship>());
    expect(_childForeignKey(items), 'order_id');
    expect(_childForeignKey(invoice), 'order_id');
  });

  test('the owning side is neither a child relationship nor has a key', () {
    const order = BeakBelongsTo(
      key: 'order',
      label: 'Order',
      relatedTable: 'orders',
      displayColumnKey: 'number',
      foreignKey: 'order_id',
    );
    expect(order, isNot(isA<BeakChildRelationship>()));
    expect(_childForeignKey(order), isNull);
  });

  test('ownership is opt-in and read through the shared type', () {
    expect(
      items,
      isA<BeakChildRelationship>().having((r) => r.owned, 'owned', isTrue),
    );
    expect(
      invoice,
      isA<BeakChildRelationship>().having((r) => r.owned, 'owned', isFalse),
    );
  });
}
