import 'dart:convert';

import 'package:beak_core/beak_core.dart';
import 'package:shelf/shelf.dart';

import '../../common/beak_unexpected_error_listener.dart';
import 'request_log_middleware.dart';

/// The catch boundary of the HTTP layer: maps every [BeakException] to its
/// status code and JSON body, and everything else to an opaque 500 (reported
/// to [onUnexpectedError]) so internals never leak to clients.
///
/// A [BeakStorageException], a [BeakConfigurationException] and a
/// [BeakInternalException] are the typed failures that are also opaque. A
/// storage message quotes the system behind the driver, so the caller gets
/// `File storage failed.`; a configuration message describes how the server
/// is wired, so the caller gets `Server configuration error.`; an internal
/// message describes a broken invariant, so the caller gets
/// `Internal server error.`. Each keeps its `code`, and [onUnexpectedError]
/// gets the exception with its detail.
// --8<-- [start:beakErrorMappingMiddleware]
Middleware beakErrorMappingMiddleware({
  BeakUnexpectedErrorListener? onUnexpectedError,
}) =>
    (Handler inner) => (Request request) async {
      try {
        return await inner(request);
      } on BeakException catch (exception, stackTrace) {
        if (!beakIsUnexpectedError(exception)) {
          return _exceptionResponse(exception, request);
        }
        // The message of these quotes the system behind a driver, names how
        // the server is wired or describes a broken invariant: the operator
        // gets all of it, the caller only its code and a generic line.
        onUnexpectedError?.call(exception, stackTrace);
        return _jsonResponse(500, {
          'code': exception.code.wireName,
          'message': switch (exception) {
            BeakStorageException() => 'File storage failed.',
            BeakConfigurationException() => 'Server configuration error.',
            _ => 'Internal server error.',
          },
          ..._requestIdEntry(request),
        });
      } catch (error, stackTrace) {
        onUnexpectedError?.call(error, stackTrace);
        return _jsonResponse(500, {
          'code': 'internal',
          'message': 'Internal server error.',
          ..._requestIdEntry(request),
        });
      }
    };
// --8<-- [end:beakErrorMappingMiddleware]

Response _exceptionResponse(BeakException exception, Request request) {
  // --8<-- [start:exceptionStatus]
  final int statusCode = switch (exception) {
    BeakValidationException() => 422,
    BeakNotFoundException() => 404,
    BeakAuthenticationException() => 401,
    BeakAuthorizationException() => 403,
    BeakConflictException() => 409,
    BeakConfigurationException() => 500,
    BeakStorageException() => 500,
    BeakInternalException() => 500,
    BeakPayloadTooLargeException() => 413,
    BeakTransportException() => 502,
  };
  // --8<-- [end:exceptionStatus]
  final Map<String, List<String>> fieldErrors = switch (exception) {
    BeakValidationException(:final fieldErrors) => fieldErrors,
    _ => const {},
  };
  return _jsonResponse(statusCode, {
    'code': exception.code.wireName,
    'message': exception.message,
    if (fieldErrors.isNotEmpty) 'fieldErrors': fieldErrors,
    ..._requestIdEntry(request),
  });
}

Map<String, String> _requestIdEntry(Request request) => {
  'requestId': ?beakRequestId(request),
};

Response _jsonResponse(int statusCode, Map<String, Object?> body) => Response(
  statusCode,
  body: jsonEncode(body),
  headers: const {'content-type': 'application/json; charset=utf-8'},
);
