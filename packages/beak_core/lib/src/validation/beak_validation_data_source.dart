import '../common/beak_exception.dart';
import '../common/json_support.dart';
import '../model/beak_model.dart';
import '../query/beak_record.dart';

/// Optional transport for authoritative model validation without writing data.
abstract interface class BeakValidationDataSource {
  /// Checks trusted server declarations, excluding the current id on edits.
  Future<BeakValidationReport> validateRecord(BeakValidationRequest request);
}

/// Candidate values sent for authoritative validation; rules stay server-owned.
final class BeakValidationRequest {
  /// Creates a transport request for [table]. Prefer [forModel] in app code.
  const BeakValidationRequest({
    required this.table,
    required this.record,
    this.recordId,
  });

  /// Creates a request without repeating the model's table name.
  BeakValidationRequest.forModel(BeakModel model, this.record, {this.recordId})
    : table = model.table;

  /// Model being validated.
  final String table;

  /// Candidate values and staged relation contents.
  final BeakRecord record;

  /// Existing identity for edits; null means creation.
  final Object? recordId;

  /// Serializes candidate state only, never executable rules or query scopes.
  Map<String, Object?> toJson() => {
    'table': table,
    'record': record.toJson(),
    if (recordId != null) 'recordId': recordId,
  };

  /// Decodes the public validation request.
  ///
  /// Throws a [BeakConfigurationException] on malformed input.
  factory BeakValidationRequest.fromJson(Map<String, Object?> json) {
    const context = 'BeakValidationRequest';
    final table = requireJsonString(json, 'table', context);
    final id = json['recordId'];
    if (table.isEmpty || (id != null && id is! String && id is! int)) {
      throw const BeakConfigurationException('Invalid validation request.');
    }
    return BeakValidationRequest(
      table: table,
      record: BeakRecord.fromJson(requireJsonMap(json, 'record', context)),
      recordId: id,
    );
  }
}

/// Structured validation errors safe to route back to their typed form fields.
final class BeakValidationReport {
  /// Creates a report; an empty map means the current candidate is valid.
  const BeakValidationReport({this.fieldErrors = const {}});

  /// Field or relation paths with all actionable errors.
  final Map<String, List<String>> fieldErrors;

  /// Whether this candidate passed the checks that were evaluated.
  bool get valid => fieldErrors.isEmpty;

  /// Serializes the report for an optional remote validation transport.
  Map<String, Object?> toJson() => {'fieldErrors': fieldErrors};

  /// Decodes a report, rejecting malformed field errors with a
  /// [BeakConfigurationException].
  factory BeakValidationReport.fromJson(Map<String, Object?> json) =>
      BeakValidationReport(
        fieldErrors: requireJsonFieldErrors(
          json,
          'fieldErrors',
          'BeakValidationReport',
        ),
      );
}
