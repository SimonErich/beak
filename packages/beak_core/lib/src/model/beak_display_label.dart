import '../query/beak_record.dart';
import 'beak_translation_display.dart';

/// The display text of [record]: the label [translation] reads when the text
/// lives in translation rows, otherwise the raw value of [displayColumnKey],
/// empty when absent.
///
/// Models and relationships both label a record through it, so a record
/// reads the same in a picker, a link and a relation cell.
String readDisplayLabel(
  BeakRecord record, {
  required String displayColumnKey,
  required BeakTranslationDisplay? translation,
}) =>
    translation?.labelOf(record) ??
    record[displayColumnKey]?.raw?.toString() ??
    '';
