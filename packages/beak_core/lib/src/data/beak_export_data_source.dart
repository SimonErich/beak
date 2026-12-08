import '../columns/beak_column.dart';
import '../common/beak_exception.dart';
import '../common/json_support.dart';
import '../formatting/beak_format_policy.dart';
import '../query/beak_query_spec.dart';

/// Optional server-authorized CSV export capability.
///
/// Export covers every matching row, irrespective of query pagination. The
/// ordered [columns] projection contains physical scalar model columns; custom
/// UI templates and client-only calculations are deliberately not serialized.
abstract interface class BeakExportDataSource {
  /// Exports an authorized query with an explicit display policy or raw values.
  Future<String> export(
    BeakQuerySpec spec, {
    List<BeakColumn>? columns,
    Map<String, BeakExportFormat> formats = const {},
    BeakFormatPolicy? formatting,
    bool raw = false,
  });
}

/// A portable display override for one authorized scalar export field.
final class BeakExportFormat {
  /// Keeps storage values intact; minor units apply only to integer amounts.
  const BeakExportFormat(
    this.format, {
    this.minorUnits = false,
    this.scale = 2,
  });

  /// Requested presentation.
  final BeakValueFormat format;

  /// Interprets integer values as exact scaled units before formatting.
  final bool minorUnits;

  /// Decimal places in the stored integer units.
  final int scale;

  /// Serializes the display-only override.
  Map<String, Object?> toJson() => {
    'format': format.name,
    'minorUnits': minorUnits,
    'scale': scale,
  };

  /// The largest [scale] an export override accepts, matching the widest
  /// fixed-scale decimal a column can store.
  static const int _maxScale = 12;

  /// Decodes an override, throwing a [BeakConfigurationException] for an
  /// unknown format or a malformed scale or storage option.
  factory BeakExportFormat.fromJson(Map<String, Object?> json) {
    const context = 'BeakExportFormat';
    final format = BeakValueFormat.values
        .asNameMap()[requireJsonString(json, 'format', context)];
    final scale = optionalJsonInt(json, 'scale', context, orElse: 2);
    if (format == null || scale < 0 || scale > _maxScale) {
      throw const BeakConfigurationException(
        'Invalid export field formatting.',
      );
    }
    return BeakExportFormat(
      format,
      minorUnits: optionalJsonBool(json, 'minorUnits', context, orElse: false),
      scale: scale,
    );
  }
}
