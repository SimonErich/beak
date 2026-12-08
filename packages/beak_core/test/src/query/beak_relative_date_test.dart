import 'package:beak_core/beak_core.dart';
import 'package:test/test.dart';

final class _Orders extends BeakModel {
  const _Orders();
  @override
  String get table => 'orders';
  @override
  String get displayColumnKey => 'delivery_date';
  @override
  List<BeakColumn> get columns => const [];
}

void main() {
  const column = BeakDateTimeColumn(
    key: 'delivery_date',
    label: 'Delivery date',
    format: BeakDateFormat.dateOnly,
  );
  const field = BeakScalarField<DateTime>(model: _Orders(), column: column);

  // A Wednesday, on the local clock so the expected days do not depend on the
  // machine's time zone.
  var now = DateTime(2026, 11, 18, 10, 30, 45);
  final original = BeakRelativeDate.clock;
  setUp(() {
    now = DateTime(2026, 11, 18, 10, 30, 45);
    BeakRelativeDate.clock = () => now;
  });
  tearDown(() => BeakRelativeDate.clock = original);

  group('BeakRelativeDate', () {
    test('today is the UTC midnight of the local calendar day', () {
      expect(
        const BeakRelativeDate.today().resolve(),
        DateTime.utc(2026, 11, 18),
      );
      expect(
        const BeakRelativeDate.today(days: -14).resolve(),
        DateTime.utc(2026, 11, 4),
      );
      expect(
        const BeakRelativeDate.today(days: 15).resolve(),
        DateTime.utc(2026, 12, 3),
      );
    });

    test('the week starts on Monday and moves in whole weeks', () {
      expect(
        const BeakRelativeDate.startOfWeek().resolve(),
        DateTime.utc(2026, 11, 16),
      );
      expect(
        const BeakRelativeDate.startOfWeek(weeks: 1).resolve(),
        DateTime.utc(2026, 11, 23),
      );
      expect(
        const BeakRelativeDate.startOfWeek(weeks: -2).resolve(),
        DateTime.utc(2026, 11, 2),
      );
    });

    test('a week can start in the previous month', () {
      now = DateTime(2026, 12, 2, 9);

      expect(
        const BeakRelativeDate.startOfWeek().resolve(),
        DateTime.utc(2026, 11, 30),
      );
    });

    test('the month starts on its first day and moves across years', () {
      expect(
        const BeakRelativeDate.startOfMonth().resolve(),
        DateTime.utc(2026, 11),
      );
      expect(
        const BeakRelativeDate.startOfMonth(months: -1).resolve(),
        DateTime.utc(2026, 10),
      );
      expect(
        const BeakRelativeDate.startOfMonth(months: 2).resolve(),
        DateTime.utc(2027, 1),
      );
    });

    test('now is the current instant to the minute, plus its offset', () {
      final instant = DateTime(2026, 11, 18, 10, 30).toUtc();

      expect(const BeakRelativeDate.now().resolve(), instant);
      expect(
        const BeakRelativeDate.now(offset: Duration(days: -3)).resolve(),
        instant.subtract(const Duration(days: 3)),
      );
    });

    test('resolves against a given moment instead of the clock', () {
      final at = DateTime(2027, 3, 3, 8);

      expect(
        const BeakRelativeDate.startOfWeek().resolve(at),
        DateTime.utc(2027, 3, 1),
      );
    });

    test('equality compares the definition, not the resolved value', () {
      expect(
        const BeakRelativeDate.startOfWeek(),
        const BeakRelativeDate.startOfWeek(),
      );
      expect(
        const BeakRelativeDate.startOfWeek(),
        isNot(const BeakRelativeDate.startOfWeek(weeks: 1)),
      );
      expect(
        const BeakRelativeDate.today(),
        isNot(const BeakRelativeDate.startOfWeek()),
      );
      expect(
        const BeakRelativeDate.startOfWeek(weeks: 1).hashCode,
        const BeakRelativeDate.startOfWeek(weeks: 1).hashCode,
      );
      expect(
        const BeakRelativeDate.startOfWeek(weeks: 1).toString(),
        startsWith('BeakRelativeDate(week, 1'),
      );
    });
  });

  group('BeakFieldFilter.relative', () {
    final filter = field.onOrAfter(const BeakRelativeDate.startOfWeek());

    test('reads and serializes the operand as of now', () {
      final expected = beakValueForColumn(column, DateTime.utc(2026, 11, 16));
      expect((filter as BeakFieldFilter).value, expected);
      expect(filter.toJson()['value'], expected.toJson());

      now = DateTime(2026, 11, 25, 9);
      final later = beakValueForColumn(column, DateTime.utc(2026, 11, 23));

      expect(filter.value, later);
      expect(filter.toJson()['value'], later.toJson());
    });

    test('stays equal to itself as time passes', () {
      final same = field.onOrAfter(const BeakRelativeDate.startOfWeek());
      final before = filter.hashCode;
      now = DateTime(2026, 12, 25, 9);

      expect(filter, same);
      expect(filter.hashCode, before);
      expect(filter, isNot(field.onOrAfter(const BeakRelativeDate.today())));
    });

    test('differs from a fixed filter on the same column', () {
      final fixed = field.gte(DateTime.utc(2026, 11, 16));

      expect(filter, isNot(fixed));
    });

    test('survives a JSON round trip as its current value', () {
      final decoded = BeakFilter.fromJson(filter.toJson());

      expect(decoded, isA<BeakFieldFilter>());
      expect(
        (decoded as BeakFieldFilter).value,
        (filter as BeakFieldFilter).value,
      );
      expect(decoded.operator, BeakOperator.gte);
    });
  });

  group('relative date predicates', () {
    test('onOrAfter and before compare with gte and lt', () {
      final after =
          field.onOrAfter(const BeakRelativeDate.today()) as BeakFieldFilter;
      final before =
          field.before(const BeakRelativeDate.today()) as BeakFieldFilter;

      expect(after.operator, BeakOperator.gte);
      expect(before.operator, BeakOperator.lt);
      expect(after.columnKey, 'delivery_date');
    });

    test(
      'within spans from the first date up to, not including, the second',
      () {
        final range =
            field.within(
                  const BeakRelativeDate.startOfWeek(),
                  const BeakRelativeDate.startOfWeek(weeks: 1),
                )
                as BeakAndFilter;
        final [from, to] = range.filters.cast<BeakFieldFilter>();

        expect(from.operator, BeakOperator.gte);
        expect(to.operator, BeakOperator.lt);
        expect(
          from.value,
          beakValueForColumn(column, DateTime.utc(2026, 11, 16)),
        );
        expect(
          to.value,
          beakValueForColumn(column, DateTime.utc(2026, 11, 23)),
        );
      },
    );
  });
}
