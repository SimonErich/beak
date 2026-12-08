import 'package:beak_core/beak_core.dart';

/// The body of `POST /api/{table}/export`: the query to export plus how to
/// render it.
///
/// The query fields sit at the top level of the body, exactly as
/// `POST /query` takes them, next to the export's own keys:
///
/// ```json
/// {
///   "table": "products",
///   "filter": null,
///   "columns": ["name", "price"],
///   "raw": false,
///   "formats": {"price": {"format": "currency", "scale": 2}},
///   "formatting": {"locale": "de-AT"}
/// }
/// ```
final class BeakExportRequest {
  /// Creates a request exporting [spec].
  const BeakExportRequest({
    required this.spec,
    this.columns,
    this.raw = false,
    this.formats = const {},
    this.formatting,
  });

  /// Decodes [json], the request body.
  ///
  /// Throws a [BeakConfigurationException] naming the malformed key, which
  /// `readBeakSpec` answers with a 422.
  static BeakExportRequest fromJson(Map<String, Object?> json) =>
      BeakExportRequest(
        spec: BeakQuerySpec.fromJson(json),
        columns: switch (json['columns']) {
          null => null,
          final List<Object?> values => [
            for (final value in values)
              switch (value) {
                final String key => key,
                _ => throw const BeakConfigurationException(
                  'Export columns must be a list of field names.',
                ),
              },
          ],
          _ => throw const BeakConfigurationException(
            'Export columns must be a list of field names.',
          ),
        },
        raw: switch (json['raw']) {
          null => false,
          final bool value => value,
          _ => throw const BeakConfigurationException(
            'Export raw must be a boolean.',
          ),
        },
        formats: switch (json['formats']) {
          null => const {},
          final Map<String, Object?> fields => {
            for (final MapEntry(:key, :value) in fields.entries)
              key: switch (value) {
                final Map<String, Object?> format => BeakExportFormat.fromJson(
                  format,
                ),
                _ => throw const BeakConfigurationException(
                  'Export field format must be an object.',
                ),
              },
          },
          _ => throw const BeakConfigurationException(
            'Export field formats must be an object.',
          ),
        },
        formatting: switch (json['formatting']) {
          null => null,
          final Map<String, Object?> value => BeakFormatPolicy.fromJson(value),
          _ => throw const BeakConfigurationException(
            'Export formatting must be an object.',
          ),
        },
      );

  /// The query whose rows are exported.
  final BeakQuerySpec spec;

  /// The keys of the columns to export, in order, or `null` for the model's
  /// table columns.
  final List<String>? columns;

  /// Whether cells carry stored values instead of display text.
  final bool raw;

  /// Per-column display formats, by column key.
  final Map<String, BeakExportFormat> formats;

  /// The locale-level formatting every cell follows, or `null` for none.
  final BeakFormatPolicy? formatting;
}
