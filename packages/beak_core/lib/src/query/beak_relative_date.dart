import 'package:meta/meta.dart';

/// A moment defined relative to the clock and resolved whenever a filter is
/// read or serialized, so a "this week" filter built once stays correct for
/// as long as the panel is open.
///
/// ```dart
/// // Orders delivered this week.
/// OrderModel.deliveryDate.within(
///   const BeakRelativeDate.startOfWeek(),
///   const BeakRelativeDate.startOfWeek(weeks: 1),
/// );
/// ```
///
/// Day-based kinds ([BeakRelativeDate.today], [BeakRelativeDate.startOfWeek],
/// [BeakRelativeDate.startOfMonth]) name a calendar day, read on the local
/// clock and expressed as that day's UTC midnight, the form date-only columns
/// are stored in. [BeakRelativeDate.now] is a UTC instant. Equality compares
/// the definition, never the resolved value, so a spec holding a relative
/// date stays equal to itself as time passes.
@immutable
final class BeakRelativeDate {
  /// The current moment, [offset] later (earlier when negative), truncated to
  /// the minute so a value read twice within one minute is the same.
  const BeakRelativeDate.now({Duration offset = Duration.zero})
    : _kind = _Kind.now,
      _amount = 0,
      _offset = offset;

  /// The start of the calendar day [days] days from today.
  const BeakRelativeDate.today({int days = 0})
    : _kind = _Kind.today,
      _amount = days,
      _offset = Duration.zero;

  /// The Monday of the week [weeks] weeks from this one (ISO weeks).
  const BeakRelativeDate.startOfWeek({int weeks = 0})
    : _kind = _Kind.week,
      _amount = weeks,
      _offset = Duration.zero;

  /// The first day of the month [months] months from this one.
  const BeakRelativeDate.startOfMonth({int months = 0})
    : _kind = _Kind.month,
      _amount = months,
      _offset = Duration.zero;

  final _Kind _kind;
  final int _amount;
  final Duration _offset;

  /// The clock every relative date reads. Tests replace it.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// This date as a UTC [DateTime] at [at], by default the current moment.
  DateTime resolve([DateTime? at]) {
    final utc = (at ?? clock()).toUtc();
    final local = utc.toLocal();
    final day = DateTime.utc(local.year, local.month, local.day);
    return switch (_kind) {
      _Kind.now => DateTime.utc(
        utc.year,
        utc.month,
        utc.day,
        utc.hour,
        utc.minute,
      ).add(_offset),
      _Kind.today => DateTime.utc(day.year, day.month, day.day + _amount),
      _Kind.week => DateTime.utc(
        day.year,
        day.month,
        day.day - (day.weekday - DateTime.monday) + 7 * _amount,
      ),
      _Kind.month => DateTime.utc(day.year, day.month + _amount),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is BeakRelativeDate &&
      other._kind == _kind &&
      other._amount == _amount &&
      other._offset == _offset;

  @override
  int get hashCode => Object.hash(_kind, _amount, _offset);

  @override
  String toString() => 'BeakRelativeDate(${_kind.name}, $_amount, $_offset)';
}

enum _Kind { now, today, week, month }
