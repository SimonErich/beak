import '../common/beak_exception.dart';
import '../common/json_support.dart';

// --8<-- [start:BeakAccessCapabilities]
/// Server-resolved access for one resource and current identity: the fields
/// it may read and write, the actions it may run, and whether it may create
/// and delete records.
///
/// Null sets allow every field; empty sets allow none. These values guide
/// presentation. The server rechecks its policy on every read and write.
final class BeakAccessCapabilities {
  /// Creates an access description, unrestricted unless a set is supplied.
  const BeakAccessCapabilities({
    this.readableFields,
    this.writableFields,
    this.executableActions,
    this.canCreate = true,
    this.canDelete = true,
  });

  /// Fields the current identity may read, or null for all fields.
  final Set<String>? readableFields;

  /// Fields the current identity may write, or null for all fields.
  final Set<String>? writableFields;

  /// Named model actions permitted for this account, or null when unspecified.
  final Set<String>? executableActions;

  /// Whether this identity may create records, so a screen can leave the
  /// create button out instead of offering a save the server will refuse.
  final bool canCreate;

  /// Whether this identity may delete records, so a table can leave the
  /// delete action out.
  ///
  /// Asked without a record, this is the policy's answer for a record that
  /// has no id yet: exact for role rules, a lower bound for a policy that
  /// decides per record. Ask with a record id for those.
  final bool canDelete;

  /// Whether a named model action may be offered to this identity.
  bool canExecuteAction(String name) =>
      executableActions?.contains(name) ?? true;

  /// Whether [key] may be displayed or queried.
  bool canRead(String key) => readableFields?.contains(key) ?? true;

  /// Whether [key] may be submitted by this identity.
  bool canWrite(String key) => writableFields?.contains(key) ?? true;

  /// Encodes the access description at the transport boundary.
  Map<String, Object?> toJson() => {
    'readableFields': readableFields?.toList(),
    'writableFields': writableFields?.toList(),
    'executableActions': executableActions?.toList(),
    'canCreate': canCreate,
    'canDelete': canDelete,
  };

  /// Decodes a server access description.
  ///
  /// An absent permission allows the operation and an absent allowlist allows
  /// every entry. Throws a [BeakConfigurationException] for a permission that
  /// is not a boolean or an allowlist that is not a list of strings.
  factory BeakAccessCapabilities.fromJson(Map<String, Object?> json) {
    const context = 'BeakAccessCapabilities';
    Set<String>? allowlist(String key) =>
        switch (optionalJsonStringList(json, key, context)) {
          null => null,
          final List<String> keys => Set.unmodifiable(keys),
        };
    return BeakAccessCapabilities(
      readableFields: allowlist('readableFields'),
      writableFields: allowlist('writableFields'),
      executableActions: allowlist('executableActions'),
      canCreate: optionalJsonBool(json, 'canCreate', context, orElse: true),
      canDelete: optionalJsonBool(json, 'canDelete', context, orElse: true),
    );
  }
}
// --8<-- [end:BeakAccessCapabilities]

/// Optional data-source capability for server-authoritative field permissions.
abstract interface class BeakCapabilityDataSource {
  /// Resolves access for the current identity, optionally targeting a record.
  Future<BeakAccessCapabilities> capabilities(String table, {Object? id});
}
