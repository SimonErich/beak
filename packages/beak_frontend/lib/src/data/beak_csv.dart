import 'package:beak_core/beak_core.dart';
import 'package:meta/meta.dart';

import '../localization/beak_localizations.dart';

/// The most characters one pasted CSV document may hold.
const int beakCsvMaximumCharacters = 2000000;

/// Parses an RFC-style CSV [source] into rows of cells: quoted commas,
/// doubled quotes, CRLF and line breaks inside quotes are accepted.
///
/// Throws a [BeakValidationException] worded by [strings] when the text is
/// longer than [beakCsvMaximumCharacters], holds more than [maximumRows] rows
/// (the header included), or is quoted wrongly.
@internal
List<List<String>> parseBeakCsv(
  String source, {
  required int maximumRows,
  required BeakLocalizations strings,
}) {
  if (source.length > beakCsvMaximumCharacters) {
    throw BeakValidationException(strings.importTextTooLong);
  }
  final rows = <List<String>>[];
  var row = <String>[];
  var cell = StringBuffer();
  var quoted = false;
  var closedQuote = false;
  void endCell() {
    row.add(cell.toString());
    cell = StringBuffer();
    closedQuote = false;
  }

  void endRow() {
    endCell();
    rows.add(row);
    row = [];
    if (rows.length > maximumRows) {
      throw BeakValidationException(strings.importTooManyRows(maximumRows - 1));
    }
  }

  for (var i = 0; i < source.length; i++) {
    final character = source[i];
    if (quoted) {
      if (character == '"') {
        if (i + 1 < source.length && source[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          quoted = false;
          closedQuote = true;
        }
      } else {
        cell.write(character);
      }
    } else if (character == ',') {
      endCell();
    } else if (character == '\r' || character == '\n') {
      endRow();
      if (character == '\r' && i + 1 < source.length && source[i + 1] == '\n') {
        i++;
      }
    } else if (character == '"' && cell.isEmpty && !closedQuote) {
      quoted = true;
    } else if (character == '"' || closedQuote) {
      throw BeakValidationException(strings.importMalformedQuoting);
    } else {
      cell.write(character);
    }
  }
  if (quoted) {
    throw BeakValidationException(strings.importUnclosedQuote);
  }
  if (cell.isNotEmpty || row.isNotEmpty || closedQuote) endRow();
  return rows;
}
