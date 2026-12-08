import 'dart:convert';

import 'package:beak_core/beak_core.dart';
import 'package:test/test.dart';

final class _Orders extends BeakModel {
  const _Orders();
  @override
  String get table => 'orders';
  @override
  String get displayColumnKey => 'status';
  @override
  List<BeakColumn> get columns => const [];
}

const _customer = BeakBelongsTo(
  key: 'customer',
  label: 'Customer',
  relatedTable: 'customers',
  displayColumnKey: 'name',
  foreignKey: 'customer_id',
);

void main() {
  const group = BeakStringColumn(key: 'status', label: 'Status');
  const amount = BeakIntColumn(key: 'cents', label: 'Amount');
  const orders = _Orders();
  const statusField = BeakScalarField<String>(model: orders, column: group);
  const amountField = BeakScalarField<int>(model: orders, column: amount);
  const paidCount = BeakSummaryMeasure.count(
    'count',
    filter: BeakFieldFilter.forKey(
      'status',
      BeakOperator.eq,
      BeakStringValue('paid'),
    ),
  );
  final grossSum = BeakSummaryMeasure.sum('gross', field: amountField);
  BeakSummarySpec spec() =>
      orders.summary(groupBy: statusField, measures: [paidCount, grossSum]);
  Map<String, Object?> overTheWire(Map<String, Object?> json) =>
      switch (jsonDecode(jsonEncode(json))) {
        final Map<String, Object?> decoded => decoded,
        final Object? other => fail('Expected a JSON object, got $other.'),
      };
  BeakSummaryResult pinnedResult() => BeakSummaryResult(
    rows: [
      BeakSummaryRow(
        group: const BeakStringValue('paid'),
        values: {'count': 3, 'gross': 1250.5},
      ),
      BeakSummaryRow(
        group: const BeakNullValue(),
        values: {'count': 0, 'gross': 0},
      ),
    ],
    truncated: true,
  );
  test('typed definition and result survive JSON transport', () {
    final original = spec();
    final decoded = BeakSummarySpec.fromJson(overTheWire(original.toJson()));
    expect(decoded.toJson(), original.toJson());
    final result = BeakSummaryResult(
      rows: [
        BeakSummaryRow(
          group: const BeakNullValue(),
          values: {'count': 0, 'gross': 0},
        ),
      ],
    );
    expect(
      BeakSummaryResult.fromJson(result.toJson()).toJson(),
      result.toJson(),
    );
    expect(() => decoded.measures.clear(), throwsUnsupportedError);
    expect(() => result.rows.clear(), throwsUnsupportedError);
    expect(() => result.rows.first.values.clear(), throwsUnsupportedError);
  });
  test('the wire format is pinned byte for byte', () {
    const specWire =
        '{"table":"orders","groupBy":"status","measures":[{"key":"count",'
        '"column":null,"filter":{"type":"field","column":"status",'
        '"operator":"eq","value":"paid"}},{"key":"gross","column":"cents"}],'
        '"filter":null,"search":null,"limit":100,"withTrashed":false}';
    const resultWire =
        '{"rows":[{"group":"paid","values":{"count":3,"gross":1250.5}},'
        '{"group":null,"values":{"count":0,"gross":0}}],"truncated":true}';
    expect(jsonEncode(spec().toJson()), specWire);
    expect(jsonEncode(pinnedResult().toJson()), resultWire);
    expect(
      jsonEncode(
        BeakSummarySpec.fromJson(overTheWire(spec().toJson())).toJson(),
      ),
      specWire,
    );
    expect(
      jsonEncode(
        BeakSummaryResult.fromJson(
          overTheWire(pinnedResult().toJson()),
        ).toJson(),
      ),
      resultWire,
    );
  });
  const money = BeakIntColumn(
    key: 'total',
    label: 'Total',
    semantic: BeakSemantic.money(scale: 3, currency: 'EUR'),
  );
  const totalField = BeakScalarField<BeakDecimal>(model: orders, column: money);
  final revenue = BeakSummaryMeasure.sumDecimal('revenue', field: totalField);

  test(
    'exact decimal measures sum the stored units and put the numeric wire form on the wire',
    () {
      expect(revenue.columnKey, 'total');
      expect(
        revenue.toJson(),
        BeakSummaryMeasure.sum(
          'revenue',
          field: const BeakScalarField<int>(model: orders, column: money),
        ).toJson(),
      );
      final decoded = BeakSummarySpec.fromJson(
        overTheWire(orders.summary(measures: [revenue]).toJson()),
      );
      expect(decoded.measures.single.columnKey, 'total');
      expect(decoded.measures.single.scale, isNull);
    },
  );

  test(
    'exact decimal measures: a row reads the sum back as an exact decimal',
    () {
      final row = BeakSummaryRow(
        group: const BeakStringValue('paid'),
        values: {'revenue': 12345, 'count': 3},
      );
      expect(row.decimalOf(revenue), BeakDecimal.parse('12.345', scale: 3));
      expect(
        BeakSummaryRow(
          group: const BeakNullValue(),
          values: const {},
        ).decimalOf(revenue),
        isNull,
      );
    },
  );

  test(
    'exact decimal measures: a fractional or out-of-range sum is refused, never rounded',
    () {
      for (final value in <num>[1.5, BeakDecimal.maxUnits + 1]) {
        expect(
          () => BeakSummaryRow(
            group: const BeakNullValue(),
            values: {'revenue': value},
          ).decimalOf(revenue),
          throwsA(isA<BeakConfigurationException>()),
          reason: '$value',
        );
      }
    },
  );

  test('exact decimal measures: only a decimal sum reads as a decimal', () {
    final row = BeakSummaryRow(
      group: const BeakNullValue(),
      values: {'count': 3, 'gross': 10},
    );
    expect(
      () => row.decimalOf(paidCount),
      throwsA(isA<BeakConfigurationException>()),
    );
    expect(
      () => row.decimalOf(grossSum),
      throwsA(isA<BeakConfigurationException>()),
    );
  });

  test(
    'exact decimal measures reject a field that is not an exact decimal or is not a root '
    'field',
    () {
      const label = BeakScalarField<BeakDecimal>(model: orders, column: group);
      const related = BeakScalarField<BeakDecimal>(
        model: orders,
        column: money,
        path: [_customer],
      );
      for (final field in [label, related]) {
        expect(
          () => BeakSummaryMeasure.sumDecimal('x', field: field),
          throwsA(isA<BeakConfigurationException>()),
        );
      }
    },
  );

  test('a model builds a summary from typed fields', () {
    final built = orders.summary(
      groupBy: statusField,
      measures: [paidCount, grossSum],
      filter: statusField.eq('paid'),
      search: const BeakSearch('ada', ['status']),
      limit: 12,
      withTrashed: true,
    );
    expect(built.table, 'orders');
    expect(built.groupByKey, 'status');
    expect(built.measures, [paidCount, grossSum]);
    expect(built.measures.last.columnKey, 'cents');
    expect(built.filter, statusField.eq('paid'));
    expect(built.search, const BeakSearch('ada', ['status']));
    expect(built.limit, 12);
    expect(built.withTrashed, isTrue);
    final total = orders.summary(measures: [paidCount]);
    expect(total.groupByKey, isNull);
    expect(total.limit, 100);
    expect(total.withTrashed, isFalse);
  });
  test('a summary cannot group by a field reached through a relationship', () {
    const customerName = BeakScalarField<String>(
      model: orders,
      column: BeakStringColumn(key: 'name', label: 'Name'),
      path: [_customer],
    );
    expect(
      () => orders.summary(groupBy: customerName, measures: [paidCount]),
      throwsA(isA<BeakConfigurationException>()),
    );
  });
  test('a measure keeps its own key while a row reads it by object', () {
    final row = BeakSummaryRow(
      group: const BeakStringValue('paid'),
      values: {'count': 3, 'gross': 1250.5},
    );
    expect(row.valueOf(paidCount), 3);
    expect(row.valueOf(grossSum), 1250.5);
    final other = BeakSummaryMeasure.sum('other', field: amountField);
    expect(row.valueOf(other), isNull);
  });
  test('absent and null optional keys decode to their defaults', () {
    final measure = BeakSummaryMeasure.fromJson({'key': 'count'});
    expect(measure.columnKey, isNull);
    expect(measure.filter, isNull);
    for (final optional in <Map<String, Object?>>[
      {},
      {'groupBy': null, 'limit': null},
    ]) {
      final decoded = BeakSummarySpec.fromJson({
        'table': 'orders',
        'measures': [
          {'key': 'count'},
        ],
        ...optional,
      });
      expect(decoded.groupByKey, isNull, reason: '$optional');
      expect(decoded.limit, 100, reason: '$optional');
    }
    final grouped = BeakSummarySpec.fromJson({
      'table': 'orders',
      'groupBy': 'status',
      'limit': 7,
      'measures': [
        {'key': 'gross', 'column': 'cents'},
      ],
    });
    expect(grouped.groupByKey, 'status');
    expect(grouped.limit, 7);
    expect(grouped.measures.single.columnKey, 'cents');
  });
  test('a result whose truncated flag is not a boolean is rejected', () {
    for (final json in <Map<String, Object?>>[
      {'rows': <Object?>[], 'truncated': 'yes'},
      {'rows': <Object?>[]},
    ]) {
      expect(
        () => BeakSummaryResult.fromJson(json),
        throwsA(isA<BeakConfigurationException>()),
        reason: '$json',
      );
    }
  });
  test('integer and fractional values decode unchanged', () {
    final row = BeakSummaryRow.fromJson({
      'group': 'paid',
      'values': {'count': 3, 'gross': 1250.5},
    });
    expect(row.group, const BeakStringValue('paid'));
    expect(row.values, {'count': 3, 'gross': 1250.5});
    expect(row.values['count'], isA<int>());
    expect(row.values['gross'], isA<double>());
  });
  test('population replacement retains measures and rejects another table', () {
    final original = spec();
    const query = BeakQuerySpec(
      table: 'orders',
      filter: BeakFieldFilter(
        column: group,
        operator: BeakOperator.eq,
        value: BeakStringValue('paid'),
      ),
      withTrashed: true,
    );
    final changed = original.withQuery(query);
    expect(changed.filter, query.filter);
    expect(changed.withTrashed, isTrue);
    expect(changed.groupByKey, 'status');
    expect(
      () => original.withQuery(const BeakQuerySpec(table: 'users')),
      throwsA(isA<BeakConfigurationException>()),
    );
  });
  test('specs, measures and rows compare by value', () {
    expect(spec(), spec());
    expect(spec().hashCode, spec().hashCode);
    expect(BeakSummarySpec.fromJson(spec().toJson()), spec());
    expect(spec(), isNot(orders.summary(measures: [paidCount, grossSum])));
    expect(spec(), isNot(spec().withQuery(orders.query(withTrashed: true))));
    expect(BeakSummaryMeasure.sum('gross', field: amountField), grossSum);
    expect(
      BeakSummaryMeasure.sum('gross', field: amountField).hashCode,
      grossSum.hashCode,
    );
    expect(grossSum, isNot(const BeakSummaryMeasure.count('gross')));
    final row = BeakSummaryRow(
      group: const BeakStringValue('paid'),
      values: {'count': 2, 'gross': 900},
    );
    final same = BeakSummaryRow(
      group: const BeakStringValue('paid'),
      values: {'gross': 900, 'count': 2},
    );
    expect(row, same);
    expect(row.hashCode, same.hashCode);
    expect(
      row,
      isNot(
        BeakSummaryRow(
          group: const BeakStringValue('open'),
          values: {'count': 2, 'gross': 900},
        ),
      ),
    );
    expect(
      row,
      isNot(
        BeakSummaryRow(
          group: const BeakStringValue('paid'),
          values: {'count': 3, 'gross': 900},
        ),
      ),
    );
  });

  test('each invalid summary names its own problem', () {
    for (final (problem, build) in <(String, BeakSummarySpec Function())>[
      (
        'needs a table',
        () => BeakSummarySpec.forKeys(
          table: '',
          measures: [const BeakSummaryMeasure.count('n')],
        ),
      ),
      (
        'group needs a field key',
        () => BeakSummarySpec.forKeys(
          table: 'orders',
          groupByKey: '',
          measures: [const BeakSummaryMeasure.count('n')],
        ),
      ),
      (
        'between 1 and 500 groups',
        () => BeakSummarySpec.forKeys(
          table: 'orders',
          limit: 501,
          measures: [const BeakSummaryMeasure.count('n')],
        ),
      ),
    ]) {
      expect(
        build,
        throwsA(
          isA<BeakConfigurationException>().having(
            (error) => error.message,
            'message',
            contains(problem),
          ),
        ),
        reason: problem,
      );
    }
    final base = spec().toJson();
    final cases = <String, Map<String, Object?>>{
      'at least one measure': {'measures': <Object?>[]},
      'at most 8 measures': {
        'measures': [
          for (var index = 0; index < 9; index++) {'key': 'm$index'},
        ],
      },
      'measure needs a key': {
        'measures': [
          {'key': ''},
        ],
      },
      'key has at most 80 characters': {
        'measures': [
          {'key': 'x' * 81},
        ],
      },
      '"x" needs a field key': {
        'measures': [
          {'key': 'x', 'column': ''},
        ],
      },
      '"x" is named twice': {
        'measures': [
          {'key': 'x'},
          {'key': 'x'},
        ],
      },
    };
    for (final MapEntry(key: problem, value: patch) in cases.entries) {
      expect(
        () => BeakSummarySpec.fromJson({...base, ...patch}),
        throwsA(
          isA<BeakConfigurationException>().having(
            (error) => error.message,
            'message',
            contains(problem),
          ),
        ),
        reason: problem,
      );
    }
  });

  test('malformed and unbounded requests fail at the wire boundary', () {
    final base = spec().toJson();
    for (final patch in <Map<String, Object?>>[
      {'table': ''},
      {'groupBy': ''},
      {'groupBy': 1},
      {'limit': 0},
      {'limit': 501},
      {'limit': 1.2},
      {
        'measures': [
          {'key': 'x', 'filter': 'invalid'},
        ],
      },
      {'measures': []},
      {
        'measures': List.filled(9, {'key': 'x'}),
      },
      {
        'measures': [
          {'key': ''},
        ],
      },
      {
        'measures': [
          {'key': 'x' * 81},
        ],
      },
      {
        'measures': [
          {'key': 'x', 'column': ''},
        ],
      },
      {
        'measures': [
          {'key': 'x', 'column': 42},
        ],
      },
      {
        'measures': [
          {'key': 'x'},
          {'key': 'x'},
        ],
      },
    ]) {
      expect(
        () => BeakSummarySpec.fromJson({...base, ...patch}),
        throwsA(isA<BeakConfigurationException>()),
        reason: '$patch',
      );
    }
    expect(
      () => BeakSummaryRow.fromJson({
        'group': null,
        'values': {'count': '3'},
      }),
      throwsA(isA<BeakConfigurationException>()),
    );
    expect(
      () => BeakSummaryRow(
        group: const BeakNullValue(),
        values: {'sum': double.nan},
      ),
      throwsA(isA<BeakConfigurationException>()),
    );
  });
}
