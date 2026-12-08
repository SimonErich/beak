import 'dart:math';

import 'package:beak_core/beak_core.dart';

/// Builds records that satisfy a model's own column metadata and rules.
///
/// Hand-written fixtures drift from the model the moment a rule changes: a
/// `BeakMaxLength(60)` added today makes yesterday's 200-character fixture a
/// lie that no test catches until the API rejects it. Deriving the fixture
/// from the same metadata the validator reads keeps them in step by
/// construction.
///
/// Deterministic under a fixed [seed], so a failing test reproduces.
///
/// ```dart
/// final factory = BeakRecordFactory(seed: 7);
/// final record = factory.build(const ProductModel());
/// final overridden = factory.build(
///   const ProductModel(),
///   overrides: [ProductModel.name.to('Espresso')],
///   links: [ProductModel.category.linkTo(BeakRecordRef.of(categories, 'c1'))],
/// );
/// ```
final class BeakRecordFactory {
  /// Creates a factory whose values are reproducible under [seed].
  BeakRecordFactory({int seed = 20260726}) : _random = Random(seed);

  final Random _random;
  int _sequence = 0;

  /// A record for [model] with a plausible value per column.
  ///
  /// Each of [overrides] replaces the generated value of its field, and each
  /// of [links] points a belongs-to field at a stored record. Columns the
  /// model marks detail-only, such as timestamps, are still populated — a
  /// fixture that omits them cannot exercise a detail view.
  ///
  /// Throws a [BeakConfigurationException] for a field that is not a root
  /// field of [model], or a link to a draft record.
  BeakRecord build(
    BeakModel model, {
    List<BeakFieldValue> overrides = const [],
    List<BeakFieldLink> links = const [],
  }) {
    _sequence += 1;
    final fixed = {
      ...model.record(overrides).values,
      for (final link in links)
        link.foreignKeyOn(model): BeakValue.of(
          link.target.id ??
              (throw BeakConfigurationException(
                'A fixture links to stored records; the draft '
                '"${link.target.draftId}" is not one.',
              )),
        ),
    };
    return BeakRecord(
      values: {
        for (final column in model.columns)
          if (!_isDeletedAt(model, column))
            column.key: fixed[column.key] ?? _valueFor(model, column),
        ...fixed,
      },
    );
  }

  /// Whether [column] is the soft-delete timestamp of a soft-deleting model.
  ///
  /// Left unset unless explicitly overridden: a generated fixture that
  /// arrives already deleted is invisible to every query, which makes for
  /// baffling test failures.
  bool _isDeletedAt(BeakModel model, BeakColumn column) =>
      model.softDeletes && column.key == model.deletedAtColumnKey;

  /// [count] records for [model], each with distinct generated values.
  List<BeakRecord> buildMany(
    BeakModel model,
    int count, {
    List<BeakFieldValue> overrides = const [],
    List<BeakFieldLink> links = const [],
  }) => [
    for (var index = 0; index < count; index++)
      build(model, overrides: overrides, links: links),
  ];

  /// A value satisfying [column]'s semantic, its type and its declared rules.
  BeakValue _valueFor(BeakModel model, BeakColumn column) {
    if (model.softDeletes && column.key == model.isDeletedColumnKey) {
      // The flag says "not deleted", for the reason [_isDeletedAt] gives.
      return const BeakBoolValue(false);
    }
    final bool isKey = column.key == model.primaryKey.key;
    return _semanticValueFor(column) ??
        switch (column) {
          BeakIntColumn() when isKey => BeakValue.of(_sequence),
          _ when isKey => BeakValue.of('${model.table}-$_sequence'),
          BeakStringColumn() => BeakValue.of(
            _text(column, '${column.label} $_sequence'),
          ),
          BeakTextColumn() || BeakRichTextColumn() => BeakValue.of(
            _text(column, '${column.label} body $_sequence.'),
          ),
          BeakJsonColumn() => BeakValue.of('{"n":$_sequence}'),
          BeakColorColumn() => BeakValue.of(
            '#${_random.nextInt(0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
          ),
          BeakUploadColumn(:final storagePath) => BeakValue.of(
            '$storagePath/file-$_sequence.bin',
          ),
          BeakIntColumn() => BeakValue.of(_integer(column)),
          BeakDecimalColumn() => BeakValue.of(_decimal(column)),
          BeakBoolColumn() => BeakValue.of(_sequence.isEven),
          BeakDateTimeColumn() => BeakValue.of(
            DateTime.utc(2026, 1, 1).add(Duration(hours: _sequence)),
          ),
          BeakEnumColumn(:final values, :final defaultValue) => BeakValue.of(
            (defaultValue ?? values[_sequence % values.length]).name,
          ),
          BeakCustomColumn() => BeakValue.of('custom-$_sequence'),
        };
  }

  /// A value in the shape [column]'s semantic requires, or `null` when the
  /// semantic leaves the shape to the column type.
  BeakValue? _semanticValueFor(BeakColumn column) {
    final BeakSemantic semantic = column.semantic;
    return switch (semantic.kind) {
      BeakSemanticKind.email => BeakValue.of('user$_sequence@example.com'),
      BeakSemanticKind.url => BeakValue.of('https://example.com/$_sequence'),
      BeakSemanticKind.phone => BeakValue.of(
        '+43 1 ${'$_sequence'.padLeft(6, '0')}',
      ),
      BeakSemanticKind.slug => BeakValue.of('item-$_sequence'),
      BeakSemanticKind.uuid => BeakValue.of(_uuid()),
      BeakSemanticKind.password => BeakValue.of('Secret-$_sequence'),
      BeakSemanticKind.calendarDate => semantic.encode(
        BeakDate(2026, 1, 1 + _sequence % 28),
      ),
      BeakSemanticKind.time => semantic.encode(BeakTime(_sequence % 24, 0)),
      BeakSemanticKind.duration => semantic.encode(
        Duration(minutes: _sequence),
      ),
      BeakSemanticKind.exactDecimal || BeakSemanticKind.money => BeakValue.of(
        column is BeakIntColumn ? _integer(column) : 100 * _sequence,
      ),
      BeakSemanticKind.fileSize => BeakValue.of(1024 * _sequence),
      BeakSemanticKind.primitiveList => semantic.encode([
        for (var index = 0; index < (semantic.minItems ?? 0); index++)
          switch (semantic.listItemType) {
            BeakPrimitiveType.integer => index,
            BeakPrimitiveType.decimal => index + 0.5,
            BeakPrimitiveType.boolean => index.isEven,
            BeakPrimitiveType.string || null => 'item-$index',
          },
      ]),
      BeakSemanticKind.object => semantic.encode(const <String, Object?>{}),
      BeakSemanticKind.none ||
      BeakSemanticKind.percentage ||
      BeakSemanticKind.quantity => null,
    };
  }

  /// A version-4 UUID drawn from this factory's random stream.
  String _uuid() {
    String hex(int length) => [
      for (var index = 0; index < length; index++)
        _random.nextInt(16).toRadixString(16),
    ].join();
    return '${hex(8)}-${hex(4)}-4${hex(3)}-'
        '${'89ab'[_random.nextInt(4)]}${hex(3)}-${hex(12)}';
  }

  /// Text bounded by the column's length rules, and matching a pattern rule
  /// where the shape is known.
  String _text(BeakColumn column, String candidate) {
    for (final rule in column.rules) {
      if (rule is BeakEmail) {
        return 'user$_sequence@example.com';
      }
      if (rule is BeakUrl) {
        return 'https://example.com/$_sequence';
      }
      if (rule is BeakInList) {
        return rule.allowed.isEmpty
            ? candidate
            : '${rule.allowed[_sequence % rule.allowed.length]}';
      }
    }
    var text = candidate;
    for (final rule in column.rules) {
      if (rule is BeakMinLength && text.length < rule.minLength) {
        text = text.padRight(rule.minLength, 'x');
      }
      if (rule is BeakMaxLength && text.length > rule.maxLength) {
        text = text.substring(0, rule.maxLength);
      }
    }
    if (column case BeakStringColumn(
      :final maxLength?,
    ) when text.length > maxLength) {
      text = text.substring(0, maxLength);
    }
    return text;
  }

  /// An integer inside the column's declared bounds.
  int _integer(BeakIntColumn column) {
    final int low = column.min ?? _boundOf(column, isMin: true)?.toInt() ?? 0;
    final int high =
        column.max ?? _boundOf(column, isMin: false)?.toInt() ?? low + 1000;
    return high <= low ? low : low + _random.nextInt(high - low + 1);
  }

  /// A decimal inside the column's declared bounds, at its precision.
  double _decimal(BeakDecimalColumn column) {
    final double low = _boundOf(column, isMin: true)?.toDouble() ?? 0;
    final double high =
        _boundOf(column, isMin: false)?.toDouble() ?? low + 1000;
    final double value = high <= low
        ? low
        : low + _random.nextDouble() * (high - low);
    return double.parse(value.toStringAsFixed(column.precision));
  }

  /// The numeric bound a [BeakMin]/[BeakMax] rule declares, if any.
  num? _boundOf(BeakColumn column, {required bool isMin}) {
    for (final rule in column.rules) {
      if (isMin && rule is BeakMin) {
        return rule.min;
      }
      if (!isMin && rule is BeakMax) {
        return rule.max;
      }
    }
    return null;
  }
}

/// A single record for [model], for a test that needs one and does not care
/// about reproducibility across calls.
///
/// Prefer a [BeakRecordFactory] when a test builds several and wants them to
/// differ predictably.
BeakRecord beakFakeRecord(
  BeakModel model, {
  List<BeakFieldValue> overrides = const [],
  List<BeakFieldLink> links = const [],
  int seed = 20260726,
}) => BeakRecordFactory(
  seed: seed,
).build(model, overrides: overrides, links: links);
