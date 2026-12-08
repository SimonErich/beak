/// The timestamp a scaffolded migration's name starts with:
/// `20260727_143012` for 2026-07-27 14:30:12.
///
/// Sortable as text and readable at a glance. Every command that writes a
/// migration (`beak prepare`, `beak make:migration`, `beak introspect`) names
/// it with this, so their migrations order the same way.
///
/// ```dart
/// beakMigrationTimestampOf(DateTime(2026, 7, 27, 14, 30, 12));
/// // '20260727_143012'
/// ```
String beakMigrationTimestampOf(DateTime at) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${at.year}${two(at.month)}${two(at.day)}_'
      '${two(at.hour)}${two(at.minute)}${two(at.second)}';
}
