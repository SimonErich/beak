import 'package:beak_core/beak_core.dart';

import '../form/beak_input_codec.dart';
import '../formatting/beak_formatting.dart';
import '../localization/beak_localizations.dart';
import 'beak_batch_preview.dart';
import 'beak_batch_validation.dart';
import 'beak_csv.dart';

/// Maps CSV headers to typed fields, using model codecs and shared validation.
final class BeakImportDefinition {
  /// Defaults header names to field labels; [headers] overrides individual names.
  BeakImportDefinition({
    required this.model,
    required Iterable<BeakScalarField<Object>> fields,
    Map<BeakScalarField<Object>, String> headers = const {},
    this.maximumRows = 500,
  }) : fields = List.unmodifiable(fields),
       headers = Map.unmodifiable(headers) {
    final keys = <String>{};
    final names = <String>{};
    for (final field in this.fields) {
      if (field.model.table != model.table ||
          field.path.isNotEmpty ||
          !keys.add(field.key) ||
          !names.add(header(field)) ||
          header(field).isEmpty) {
        throw const BeakConfigurationException(
          'Import fields and headers must be unique and belong to the model.',
        );
      }
    }
    if (maximumRows < 1 || this.fields.isEmpty) {
      throw const BeakConfigurationException(
        'Imports need fields and a positive row limit.',
      );
    }
  }

  /// Resource being imported.
  final BeakModel model;

  /// Explicit allowlist of importable fields.
  final List<BeakScalarField<Object>> fields;

  /// Optional presentation names for source columns.
  final Map<BeakScalarField<Object>, String> headers;

  /// Maximum data rows in one preview.
  final int maximumRows;

  /// Expected CSV header for a field.
  String header(BeakScalarField<Object> field) => headers[field] ?? field.label;

  /// Parses a bounded RFC-style CSV document without making network requests.
  ///
  /// Cells are read with [formatting], the policy the panel shows values in,
  /// and every failure is worded by [strings].
  BeakBatchPreview preview(
    String csv, {
    BeakFormatting formatting = const BeakFormatting(),
    BeakLocalizations strings = BeakLocalizations.english,
  }) {
    final records = parseBeakCsv(
      csv.startsWith('﻿') ? csv.substring(1) : csv,
      maximumRows: maximumRows + 1,
      strings: strings,
    );
    if (records.isEmpty) {
      throw BeakValidationException(strings.importEmptyCsv);
    }
    final names = records.first.map((name) => name.trim()).toList();
    if (names.isNotEmpty) names[0] = names[0].replaceFirst('﻿', '');
    if (names.toSet().length != names.length ||
        names.any((name) => !fields.any((field) => header(field) == name))) {
      throw BeakValidationException(strings.importUnknownHeaders);
    }
    final byHeader = {for (final field in fields) header(field): field};
    final rows = <BeakBatchRow>[];
    for (var index = 1; index < records.length; index++) {
      final cells = records[index];
      if (cells.length != names.length) {
        throw BeakValidationException(
          strings.importRowWidth(index + 1, cells.length, names.length),
        );
      }
      final errors = <String, List<String>>{};
      final values = <String, BeakValue>{};
      for (var cell = 0; cell < names.length; cell++) {
        final field = byHeader[names[cell]]!;
        try {
          final value = _parse(field.column, cells[cell], formatting, strings);
          values[field.key] = beakValueForColumn(field.column, value);
        } on FormatException catch (error) {
          errors[field.key] = [error.message];
        } on ArgumentError {
          errors[field.key] = [strings.importValueMismatch(field.label)];
        }
      }
      final record = BeakRecord(values: values);
      for (final entry in beakBatchRowErrors(model, record).entries) {
        errors.putIfAbsent(entry.key, () => entry.value);
      }
      rows.add(BeakBatchRow(number: index + 1, values: record, errors: errors));
    }
    return BeakBatchPreview(model: model, rows: rows);
  }

  Object? _parse(
    BeakColumn column,
    String text,
    BeakFormatting formatting,
    BeakLocalizations strings,
  ) {
    if (text.isEmpty) return null;
    if (column.semantic.hasCodec ||
        column.semantic.kind == BeakSemanticKind.percentage ||
        column is BeakJsonColumn) {
      final parsed = BeakInputCodec.parse(
        column,
        text,
        formatting,
        strings: strings,
      );
      if (parsed.error case final String error) throw FormatException(error);
      return parsed.value;
    }
    return switch (column) {
      BeakIntColumn() => switch (formatting.parseNumber(text)) {
        final num value when value.isFinite && value == value.roundToDouble() =>
          value.toInt(),
        _ => throw FormatException(strings.importWholeNumber),
      },
      BeakDecimalColumn() => switch (formatting.parseNumber(text)) {
        final num value when value.isFinite => value.toDouble(),
        _ => throw FormatException(strings.importFiniteNumber),
      },
      BeakBoolColumn() => switch (text.trim().toLowerCase()) {
        'true' => true,
        'false' => false,
        _ => throw FormatException(strings.importBoolean),
      },
      BeakDateTimeColumn() =>
        DateTime.tryParse(text) ??
            (throw FormatException(strings.importTimestamp)),
      _ => text,
    };
  }
}
