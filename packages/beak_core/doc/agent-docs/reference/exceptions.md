# Exceptions

> The sealed BeakException family, the code and HTTP status each variant carries, what throws it, and how the client, receipts and the panel decode it.

Beak raises one sealed family of failures, `BeakException`. Each variant has a stable `code` that travels in the JSON error body, an HTTP status the backend maps it to, and a place where it is rebuilt on the client. This page lists all of it, plus the receipt types that carry a failure inside a `200`.

## Import

```dart
import 'package:beak/beak.dart';
```

The family lives in `beak_core`, so server code, panel code and tests share the same types. The status mapping lives in `beak_backend` (`package:beak/server.dart`); `beakRun` lives in `beak_frontend` (`package:beak/panel.dart`).

## Summary

| Exception | `code` | HTTP status | Typical cause | Extra members |
| --- | --- | --- | --- | --- |
| `BeakValidationException` | `validation` | 422 | A rule failed, a body or spec is malformed, a read-only field was written, a graph-only route was called | `fieldErrors` |
| `BeakNotFoundException` | `not_found` | 404 | Unknown record (or one outside the row scope), route, relationship, upload key or receipt | none |
| `BeakAuthenticationException` | `authentication` | 401 | No valid identity: wrong login, unknown or expired token, or a policy that denied an anonymous request | none |
| `BeakAuthorizationException` | `authorization` | 403 | A policy, field policy or row scope denied a signed-in principal | none |
| `BeakConflictException` | `conflict` | 409 | Duplicate unique value, stale version, reused `saveId` or effect identity | none |
| `BeakConfigurationException` | `configuration` | 500 | Beak is wired wrong: unregistered model, invalid environment value, unsupported data source | none |
| `BeakStorageException` | `storage` | 500 | A storage driver failed, or a storage key is invalid | none |
| `BeakInternalException` | `internal` | 500 | The server failed unexpectedly; also what the client reports for a 5xx it cannot type | none |
| `BeakPayloadTooLargeException` | `payload_too_large` | 413 | A JSON body is over 16 MiB, or a request body is larger than the proxy or tunnel accepts | none |
| `BeakTransportException` | `transport` | 502 | A response never reached Beak's error format and no other type fits | none |
| `BeakRecordShapeException` | `configuration` | 500 | `require` on a column or typed field found no readable value | `columnKey`, `expectedType` |
| any other `Object` thrown on the server | `internal` | 500 | A bug or an infrastructure failure | none (the body is fixed) |

`BeakRecordShapeException` extends `BeakConfigurationException`, so it maps to the same status and code. The sealed switch in the middleware covers ten direct variants; `BeakRecordShapeException` rides along with its parent. The server answers an untyped failure with the fixed `internal` body. `BeakInternalException` is the type a client rebuilds from that body, and what server code throws for a broken invariant: the caller still gets the fixed body, and `onUnexpectedError` gets the exception with its message. `BeakTransportException` is a client-side type: the server never sends `transport`, but the Serverpod tunnel does.

## The base type

```dart title="packages/beak_core/lib/src/common/beak_exception.dart"
@immutable
sealed class BeakException implements Exception {
  /// Creates an exception carrying a stable [code] and a [message].
  const BeakException({required this.code, required this.message});

  /// The Beak exception of [code] described by [message].
  ///
  /// The one place a code becomes an exception: the client decodes error
  /// bodies through it, and a host whose own exceptions carry a category maps
  /// each to a [BeakErrorCode] and lets Beak pick the type. [fieldErrors]
  /// travels with a [BeakErrorCode.validation] failure and is ignored for
  /// every other code. The [message] reaches the caller, so keep internals
  /// out of it.
  ///
  /// ```dart
  /// throw BeakException.fromCode(BeakErrorCode.conflict, 'Taken.');
  /// ```
  factory BeakException.fromCode(
    BeakErrorCode code,
    String message, {
    Map<String, List<String>> fieldErrors = const {},
  }) => switch (code) {
    BeakErrorCode.validation => BeakValidationException(
      message,
      fieldErrors: fieldErrors,
    ),
    BeakErrorCode.notFound => BeakNotFoundException(message),
    BeakErrorCode.authentication => BeakAuthenticationException(message),
    BeakErrorCode.authorization => BeakAuthorizationException(message),
    BeakErrorCode.configuration => BeakConfigurationException(message),
    BeakErrorCode.storage => BeakStorageException(message),
    BeakErrorCode.conflict => BeakConflictException(message),
    BeakErrorCode.internal => BeakInternalException(message),
    BeakErrorCode.payloadTooLarge => BeakPayloadTooLargeException(message),
    BeakErrorCode.transport => BeakTransportException(message),
  };

  /// Stable machine-readable identifier of the failure category.
  final BeakErrorCode code;

  /// Human-readable description of what went wrong.
  final String message;

  @override
  String toString() => '$runtimeType(${code.wireName}): $message';
}
```

| Member | Type | Meaning |
| --- | --- | --- |
| `code` | `BeakErrorCode` | Stable machine-readable category. The only field a client should switch on. `code.wireName` is the string the JSON body carries. |
| `message` | `String` | Text for a person. Not stable, do not parse it. |
| `toString()` | `String` | `<runtimeType>(<code.wireName>): <message>` |

Because the class is `sealed`, a `switch` over a `BeakException` is checked for completeness. Adding a variant breaks every mapper that does not handle it.

## The variants

`BeakValidationException` is the only variant with a payload.

```dart title="packages/beak_core/lib/src/common/beak_exception.dart"
/// Raised when user-supplied data violates one or more column rules.
///
/// [fieldErrors] maps a column key to its messages, so a form can highlight
/// the offending inputs individually:
///
/// ```dart
/// throw const BeakValidationException(
///   'The product could not be saved.',
///   fieldErrors: {
///     'price': ['Must be greater than 0'],
///     'sku': ['Already taken'],
///   },
/// );
/// ```
final class BeakValidationException extends BeakException {
  /// Creates a validation failure with an overall [message] and optional
  /// per-field [fieldErrors].
  const BeakValidationException(String message, {this.fieldErrors = const {}})
    : super(code: BeakErrorCode.validation, message: message);

  /// Validation messages aggregated per column key.
  final Map<String, List<String>> fieldErrors;

  @override
  String toString() => fieldErrors.isEmpty
      ? super.toString()
      : '${super.toString()} $fieldErrors';
}
```

`fieldErrors` maps a column key (or a relationship key) to every message for that field. The server collects all rule failures before it throws, so a form can mark every input at once.

The other nine take a message and set their `code`:

```dart title="packages/beak_core/lib/src/common/beak_exception.dart"
/// Raised when a requested record or resource does not exist.
final class BeakNotFoundException extends BeakException {
  /// Creates a not-found failure described by [message].
  const BeakNotFoundException(String message)
    : super(code: BeakErrorCode.notFound, message: message);
}

/// Raised when a request carries no valid identity (missing, invalid, or
/// expired credentials) — the 401 counterpart to authorization's 403.
final class BeakAuthenticationException extends BeakException {
  /// Creates an authentication failure described by [message].
  const BeakAuthenticationException(String message)
    : super(code: BeakErrorCode.authentication, message: message);
}

/// Raised when the current user is not allowed to perform an operation.
final class BeakAuthorizationException extends BeakException {
  /// Creates an authorization failure described by [message].
  const BeakAuthorizationException(String message)
    : super(code: BeakErrorCode.authorization, message: message);
}

/// Raised when Beak itself is set up incorrectly (missing driver, duplicate
/// column key, unregistered model, ...) — a developer error, not user input.
final class BeakConfigurationException extends BeakException {
  /// Creates a configuration failure described by [message].
  const BeakConfigurationException(String message)
    : super(code: BeakErrorCode.configuration, message: message);
}

/// Raised when a storage driver fails to store, read, or delete a file.
final class BeakStorageException extends BeakException {
  /// Creates a storage failure described by [message].
  const BeakStorageException(String message)
    : super(code: BeakErrorCode.storage, message: message);
}

/// Raised when an operation conflicts with existing state (duplicate unique
/// value, concurrent modification).
final class BeakConflictException extends BeakException {
  /// Creates a conflict failure described by [message].
  const BeakConflictException(String message)
    : super(code: BeakErrorCode.conflict, message: message);
}

/// Raised when the server failed in a way it does not describe: an unexpected
/// error behind an opaque `500`, or a gateway's `5xx` with no Beak body.
///
/// This is the server's fault, never the caller's configuration. The message
/// is safe to show: the server keeps the real cause to itself.
final class BeakInternalException extends BeakException {
  /// Creates an internal failure described by [message].
  const BeakInternalException(String message)
    : super(code: BeakErrorCode.internal, message: message);
}

/// Raised when a request body is larger than the server accepts (HTTP 413),
/// for example an upload above the size cap of a proxy or of the host.
final class BeakPayloadTooLargeException extends BeakException {
  /// Creates a size-limit failure described by [message].
  const BeakPayloadTooLargeException(String message)
    : super(code: BeakErrorCode.payloadTooLarge, message: message);
}

/// Raised when a response never reached Beak's own error format and no more
/// specific type fits: an unexpected status, or a tunnel that failed on the
/// way (for example a Serverpod gate answering before Beak's API ran).
final class BeakTransportException extends BeakException {
  /// Creates a transport failure described by [message].
  const BeakTransportException(String message)
    : super(code: BeakErrorCode.transport, message: message);
}
```

`BeakRecordShapeException` is the one subclass:

| Member | Type | Meaning |
| --- | --- | --- |
| `BeakRecordShapeException({required columnKey, required expectedType})` | constructor | Builds the message from both values |
| `columnKey` | `String` | The column whose value could not be read |
| `expectedType` | `Type` | The Dart type the column reads its values as |

`BeakTypedColumn.require` and `BeakScalarField.require` throw it when the record has no readable value for the column (absent, `null`, or the wrong shape). Their counterpart `readFrom` returns `null` instead.

## What throws each variant

Messages below were captured from a running quickstart server unless marked "source". The exact text is not part of the contract, the `code` is.

### validation (422)

| Cause | Message or field error |
| --- | --- |
| A column rule failed on create or update | `Validation failed for "notes".` with `fieldErrors: {"title": ["This field is required."]}` |
| Body is not UTF-8 or JSON, or not a JSON object | `Request body must be a JSON object, got [1].` |
| A query, aggregate, summary, commit or validation body cannot be decoded | `Malformed spec body: BeakSavePlan JSON is missing the "root" key.` |
| A spec names another table than the path | `Query spec targets "x" but this endpoint serves "notes".` (source) |
| A direct write to a graph-only table | `This resource must be saved through a graph commit.` |
| A read-only field was sent | `Read-only fields cannot be written.` with `fieldErrors: {"<key>": ["This field is read-only."]}` (source) |
| `restore` on a model without soft deletes | `Model "notes" does not soft-delete, so there is nothing to restore.` |
| `If-Unmodified-Since` is not ISO-8601 | `"if-unmodified-since" must be an ISO-8601 timestamp, got "yesterday".` |
| Upload is not multipart, has no `file` part, exceeds the size limit, or breaks a type rule | `Upload requests must be multipart/form-data with a "file" field.`, `The multipart body has no "file" field.`, `fieldErrors: {"size": [...]}` |
| An upload key does not start with the column's storage path | `Key "other/x.png" does not belong to column "image" (expected the "product-images/" prefix).` |
| `batch`, `attach` or `detach` got bad ids | `Ids must be integers or strings, got 1.5.` |
| Login body lacks a string | `Request body must carry a "password" string, got null.` |
| A query names an unknown table, field or relationship | `Unknown table "ghosts".`, `Unknown field "nope" on "notes".`, `Unknown relationship "title".` |
| A sort, aggregate column, summary group or summary measure reaches through a relationship | `Sort key "category.name" must be a column of "products" itself, not a field reached through a relationship.` |
| An aggregate sums or averages a column that is not numeric | `Aggregate column "title" must be numeric.` |
| A filter operand does not fit its operator or its column | `Operator "contains" on "title" needs a string operand, got 5.`, `Operator "between" on "rating" needs exactly two bounds, ...`, `Operator "gt" on "rating" needs an integer operand, got "abc".`, `Operator "eq" on "title" needs a single value, got a list.`, `Operator "contains" on "rating" only applies to text fields.` |
| The database refuses a value in a filter (an integer outside an `integer` column) | `A value in the request does not fit the field it is compared with.` |
| A write breaks a foreign key, a CHECK or NOT NULL rule, or a column's size or range | `A record this one refers to does not exist.`, `A value is missing or not allowed.`, `A value is too long or out of range for its column.` (with a field error when the driver names the column) |
| A search names a column or relationship that does not exist, or one that cannot be searched | `Model "notes" has no column "bogus".`, `Password column "secret" cannot be searched.` |
| A relationship filter reaches more than 16 levels | `Relationship filter exceeds 16 levels.` |
| A page whose offset no database can address | `Page 9007199254740992 is out of range for 200 records per page.` |
| A plan names an `action` and the data source is not transactional | `This data source cannot run a named action: actions need a transactional data source.` |

### not_found (404)

| Cause | Message |
| --- | --- |
| Unknown or out-of-scope record | `No record of "notes" with id "zzz".` |
| No route matches | `No handler for GET /api/nope.` |
| Unknown relationship key on attach or detach | `Unknown relationship "nope".` |
| Unknown upload column | `Model "notes" has no column "nope".` |
| Upload key with no stored file | `No stored file "product-images/none.png".` |
| `GET /api/commits/{saveId}` for an id the principal never used | `No receipt for save "nope".` |
| A local-disk file route with no file, or a key that climbs out of the root | `No stored file at "none.txt".` |

An integer primary key with a non-integer path id is a 404, never a crash. A row that a row policy excludes reports as missing too, because "forbidden" would tell the caller the row exists.

### authentication (401)

| Cause | Message |
| --- | --- |
| Wrong username or password | `Invalid username or password.` |
| Token unknown, revoked or expired | `The session token is invalid or expired.` |
| `Authorization` header is not `Bearer <token>` | `The authorization header must carry a Bearer token.` |
| `GET /api/auth/me` without a session | `Sign in to continue.` |
| `POST /api/auth/logout` without a header | `A Bearer token is required to log out.` |
| A policy denied `null` principal | `Sign in to update "notes".` (the action varies) |
| A graph operation was denied to `null` | `Authentication is required.` (inside a receipt) |

### authorization (403)

| Cause | Message |
| --- | --- |
| A policy denied a signed-in principal | `Principal "admin" is not allowed to update "notes".` (source, the action varies) |
| A graph operation was denied | `This operation is not permitted.` (inside a receipt) |
| A create or an update would leave the record outside the row scope | `The record would be outside your permitted scope of "notes".` (source) |
| A field policy denied a field | `Principal "x" is not allowed to write field "y" of "notes".` (source) |

`enforcePolicyDecision` picks between the two: a denied `null` principal raises `BeakAuthenticationException`, a denied principal raises `BeakAuthorizationException`.

### conflict (409)

| Cause | Message |
| --- | --- |
| A unique constraint fired on insert or update | `A value that must be unique is already in use.` |
| A row other records still reference is force-deleted | `This "notes" record is still referenced by other records.` |
| `If-Unmodified-Since` is older than the stored `updated_at` | `Record "<id>" of "notes" changed since it was read (expected <a>, found <b>).` |
| `expectedUpdatedAt` in a graph operation is stale | `The record changed since it was loaded.` (inside a receipt) |
| A `saveId` was reused with a different plan | `Save identity was reused with different content.` |
| An outbox effect identity was reused with different content | `Effect identity was reused with different content.` (source) |
| The Serverpod auth adapter rate-limited a sign-in | `Too many sign-in attempts.` (source) |

### configuration (500)

| Cause | Message |
| --- | --- |
| A model's relationship points at a table nobody registered | `No model registered for table "ghosts".` |
| `DATABASE_URL`, `PORT` or `HOST` is malformed | `PORT must be an integer between 1 and 65535, got "x".` (source) |
| A preparer, finalizer or model behavior meets a non-transactional data source | `Graph preparation requires a transactional data source.` (source) |
| The data source cannot summarize | `This data source does not support summaries.` (source) |
| A storage driver is selected but not registered | `No storage driver is registered for "s3". Registered drivers: memory, local.` (source, raised at boot) |

### storage (500)

The messages below are what the exception carries. Over HTTP every one of them becomes `File storage failed.`, and the original goes to `onUnexpectedError`.

| Cause | Message |
| --- | --- |
| A driver has no file under a key | `No file is stored under "key".` |
| A key is empty, absolute, uses backslashes or has a `.` or `..` segment | `Storage key "x" must be relative, not absolute.` (source) |
| S3 or FTP failed | `S3 <operation> failed for "<key>": <driver error>` |

The S3 driver appends the driver's own error text to the message. The middleware does not send it: the caller gets `{"code":"storage","message":"File storage failed."}`. Code that calls a driver directly sees the full text.

### internal (500), payload_too_large (413) and transport (502)

| Cause | Type and message |
| --- | --- |
| Any exception that is not a `BeakException` reaches the middleware | `internal`, always `Internal server error.` |
| Server code throws `BeakInternalException` | `internal`, always `Internal server error.`; the message goes to `onUnexpectedError` |
| The client reads a `5xx` with no Beak error code (a proxy's error page, an empty body) | `BeakInternalException`, message `HTTP 502.` |
| The client reads a `413`, or the tunnel reports one (Serverpod's `maxRequestSize`) | `BeakPayloadTooLargeException` |
| The client reads a status Beak does not use (a `400` or `3xx` with no Beak code), or the tunnel reports a fault it cannot name | `BeakTransportException` |

## How an exception becomes a response

`beakErrorMappingMiddleware` is the only catch boundary of the HTTP layer. It sits inside the request-log, CORS and JSON middleware and outside authentication, so a `BeakAuthenticationException` thrown by the guard is mapped like any other.

```dart title="packages/beak_backend/lib/src/server/middleware/error_mapping_middleware.dart"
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
```

```dart title="packages/beak_backend/lib/src/server/middleware/error_mapping_middleware.dart"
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
```

The body is JSON with `content-type: application/json; charset=utf-8`.

| Key | Present | Meaning |
| --- | --- | --- |
| `code` | always | The variant's `code`, or `internal` |
| `message` | always | The exception's message, or `Internal server error.` |
| `fieldErrors` | only for `BeakValidationException` with at least one entry | `{ "<key>": ["<message>", ...] }` |
| `requestId` | when the request-log middleware is installed (it is, in `BeakServer`) | The incoming `x-request-id` when it is a plain token (at most 128 letters, digits and `. _ : / -`), or one minted per request. The same value is echoed as the `x-request-id` response header. |

Real bodies:

```json
{
  "code": "validation",
  "message": "Validation failed for \"notes\".",
  "fieldErrors": { "title": ["This field is required."], "pinned": ["This field is required."] },
  "requestId": "1c63e624ca6a571a"
}
```

```json
{ "code": "internal", "message": "Internal server error.", "requestId": "1103bf8bc84f1c1d" }
```

An error that is not a `BeakException` is passed to `onUnexpectedError` (default: stderr) and answered with the fixed `internal` body. Driver messages, host names and stack traces stay on the server. The per-route status codes are in the [REST API](rest-api.md).

## What the client rebuilds

`BeakClient` decodes every non-2xx response by `code`. When the body has no code, or one this client does not know, the HTTP status decides. It is the transport under `HttpBeakDataSource`, so panel code sees the same types.

```dart title="packages/beak_core/lib/src/client/beak_client.dart"
void _ensureSuccess(http.Response response) {
  if (response.statusCode >= 200 && response.statusCode < 300) {
    return;
  }
  final Map<String, Object?> body = _errorBody(response);
  final String message = switch (body['message']) {
    final String text => text,
    _ => 'HTTP ${response.statusCode}.',
  };
  throw switch (BeakErrorCode.fromWireName(switch (body['code']) {
    final String code => code,
    _ => null,
  })) {
    final BeakErrorCode code => BeakException.fromCode(
      code,
      message,
      fieldErrors: _fieldErrors(body),
    ),
    null => _exceptionForStatus(response.statusCode, message, body),
  };
}

/// The exception a status alone implies, for a response that carries no
/// Beak error code: a proxy's HTML page, an empty body, a code from a newer
/// server.
BeakException _exceptionForStatus(
  int statusCode,
  String message,
  Map<String, Object?> body,
) => switch (statusCode) {
  401 => BeakAuthenticationException(message),
  403 => BeakAuthorizationException(message),
  404 => BeakNotFoundException(message),
  409 => BeakConflictException(message),
  413 => BeakPayloadTooLargeException(message),
  422 => BeakValidationException(message, fieldErrors: _fieldErrors(body)),
  >= 500 => BeakInternalException(message),
  _ => BeakTransportException(message),
};
```

The message is the body's `message`, or `HTTP <status>.` when the body is not a JSON object. Real decodes, from a `BeakClient` over a mock transport:

| Response | Thrown |
| --- | --- |
| `422` `{"code":"validation","fieldErrors":{...}}` | `BeakValidationException` with `fieldErrors` |
| `404` `{"code":"not_found"}` | `BeakNotFoundException` |
| `500` `{"code":"internal"}` | `BeakInternalException`, message `Internal server error.` |
| `500` `{"code":"configuration"}` | `BeakConfigurationException` |
| `502` with an HTML body | `BeakInternalException`, message `HTTP 502.` |
| `413` `{"code":"payload_too_large"}` | `BeakPayloadTooLargeException` |
| `422` with no body | `BeakValidationException`, message `HTTP 422.` |
| `400` with no Beak code | `BeakTransportException`, message `HTTP 400.` |

The status fallback maps `401`, `403`, `404`, `409`, `413` and `422` to their types, every `5xx` to `BeakInternalException` and everything else to `BeakTransportException`. So a server that failed on its own account is never reported as a configuration problem, and a proxy error page is reported as what it is, a failure that is not the caller's fault. Switch on the exception type. `BeakConfigurationException` is left for the case the server itself names: Beak is wired wrong.

Two calls change the rule for a single status. `BeakClient.getOne` returns `null` on a 404 instead of throwing. `BeakClient.discardUpload` skips a 404, so an interrupted cleanup can be retried.

The Serverpod tunnel (`packages/beak_serverpod/lib/src/tunnel_http_client.dart`) builds the same envelope for faults that never reached Beak: `401` becomes `authentication`, `403` `authorization`, `404` `not_found`, `409` `conflict`, `413` `payload_too_large`, anything else `transport`. The client rebuilds all of them as their own types.

## Failures inside a receipt

A graph commit answers `200` even when the save failed. The failure travels inside the receipt, so a retry never mistakes it for a transport error. See [REST API](rest-api.md#graph-commits) for the route and [Graph commits](../architecture/graph-commits.md) for the mechanics.

| Type | Members | Meaning |
| --- | --- | --- |
| `BeakSaveError` | `code`, `message`, `fieldErrors` | A failure safe to serialize into a receipt |
| `BeakOperationResult` | `id`, `status`, `draftId`, `resolvedId`, `table`, `record`, `error`, `reason` | One operation's outcome |
| `BeakWriteOutcome` | `applied`, `unapplied`, `unknown` | Confirmed written, confirmed not written, cannot be proven either way |
| `BeakSaveMode` | `atomic`, `staged` | One transaction, or one checkpoint per operation |
| `BeakSaveResult` | `saveId`, `mode`, `outcomes`, `rootOperationId` | The receipt. `complete`, `hasUnknown` and `identities` are derived. |

`BeakSaveError.fromException` keeps a recognized `BeakException` as is (a `BeakValidationException` keeps its `fieldErrors`) and turns anything else into an error with no `code` and the message `The write outcome could not be confirmed.` Its `code` is a `BeakErrorCode?`, written as the same wire names as `BeakException.code`. A receipt whose error names a code this version does not know decodes with a `null` code, so an older client still reads a newer server's receipt.

`BeakOperationResult.reason` is a `BeakOperationReason?`, written by its name. Decoding refuses a name it does not know. These are the values the code sets:

| `reason` | Set by | Status | Meaning |
| --- | --- | --- | --- |
| `rejected` | server | `unapplied` | This operation carried the failure in `error` |
| `rolledBack` | server | `unapplied` | Fine on its own, undone because another operation of the atomic plan failed |
| `notStarted` | server, staged runner | `unapplied` | Placeholder before dispatch |
| `inFlight` | staged runner | `unknown` | Checkpoint written before the operation ran |
| `unsupportedBehavior` | staged runner | `unapplied` | The plan needs model behavior and the data source cannot commit atomically |
| `rejected` | `BeakFormCommitRepository` | `unapplied` | The commit call threw a typed refusal (422, 413, 401, 403, 404, 409), so the server ran no write. The error is in `error` |
| `responseUnavailable` | `BeakFormCommitRepository` | `unknown` | The commit call threw something that cannot prove nothing was written (a dropped connection, a timeout, a 5xx), so nothing is known |
| `notReceived` | `BeakFormCommitRepository` | `unapplied` | The receipt lookup answered 404 from a source that keeps receipts durably, or for a save this same page sent, so the plan never arrived |
| `receiptLost` | `BeakFormCommitRepository` | `unknown` | A reload found a pending save and the source keeps receipts in memory only, so its 404 proves nothing. The form asks the user to check and discard |
| `restoredPendingSave` | draft runtime | `unknown` | A reload found a stored snapshot of a save in flight |

A `saveId` with an `unknown` outcome is never replayed. `GET /api/commits/{saveId}` resolves it. When a receipt has to become an exception again (a single-record delete through `ModelBeakDataSource`), `BeakSaveError.toException()` rebuilds the first outcome error through `BeakException.fromCode`, so every code keeps its type. An error with no code becomes `BeakConflictException`.

## Failures in the panel

View models never catch. The repository is the catch boundary and returns a `BeakResult<T>`.

```dart title="packages/beak_core/lib/src/common/beak_result.dart"
sealed class BeakResult<T> {
  const BeakResult();

  /// Whether this result is a [BeakOk].
  bool get isOk;

  /// The success value; throws the wrapped [BeakException] on a [BeakErr].
  T get valueOrThrow;

  /// Reduces both cases into a single value of type [R].
  R fold<R>({
    required R Function(T value) onOk,
    required R Function(BeakException error) onErr,
  });

  /// Transforms the success value with [transform], leaving errors untouched.
  BeakResult<R> map<R>(R Function(T value) transform);
}
```

| Type | Members |
| --- | --- |
| `BeakOk<T>` | `value`; `isOk` is `true` |
| `BeakErr<T>` | `error` (a `BeakException`); `isOk` is `false`; `valueOrThrow` rethrows `error` |

`BeakResourceRepository` wraps each data-source call with `beakRun`:

```dart title="packages/beak_frontend/lib/src/data/beak_run.dart"
Future<BeakResult<T>> beakRun<T>(
  Future<T> Function() operation, {
  BeakException? Function(Exception exception, StackTrace stack)? mapException,
}) async {
  try {
    return BeakOk(await operation());
  } on BeakException catch (exception) {
    return BeakErr(exception);
  } on Exception catch (exception, stack) {
    final mapped = mapException?.call(exception, stack);
    if (mapped != null) return BeakErr(mapped);
    rethrow;
  }
}
```

A `BeakException` becomes a `BeakErr`. Any other `Exception` is offered to `mapException` and rethrown when the mapper returns `null` or is absent. An `Error` (a programming mistake) always propagates. `BeakPanelConfig.mapException` installs the same mapper for every resource of a panel, and `BeakPanel(mapException: ...)` sets it without a config.

`BeakFormSession` exposes the most recent load or save failure as `error` (`ReadonlySignal<BeakException?>`) and the latest receipt as `saveResult` (`ReadonlySignal<BeakSaveResult?>`). `hasUnknown` is `true` while any outcome is `unknown`, and a form with an unknown outcome refuses to save again until `recover()` has resolved it.

`BeakLocalizations.authError(BeakException)` turns an authentication failure into a fixed, localized sentence (English and German) and never shows the backend's message.

## Mapping a host's own failures

A host that has its own exception type, a Serverpod project for one, maps it to Beak's family at the edge. `BeakException.fromCode(code, message, {fieldErrors})` picks the subtype from a `BeakErrorCode`, so the mapper never names a Beak exception class. `BeakClient` decodes error bodies through the same factory:

```dart title="packages/beak_core/lib/src/common/beak_exception.dart"
enum BeakErrorCode {
  /// The input is invalid; a [BeakValidationException].
  validation('validation'),

  /// The record or resource does not exist; a [BeakNotFoundException].
  notFound('not_found'),

  /// There is no valid identity; a [BeakAuthenticationException].
  authentication('authentication'),

  /// The identity may not do this; a [BeakAuthorizationException].
  authorization('authorization'),

  /// Beak is set up incorrectly; a [BeakConfigurationException].
  configuration('configuration'),

  /// A storage driver failed; a [BeakStorageException].
  storage('storage'),

  /// The request conflicts with existing state; a [BeakConflictException].
  conflict('conflict'),

  /// The failure is the server's own; a [BeakInternalException].
  internal('internal'),

  /// The request body is too large; a [BeakPayloadTooLargeException].
  payloadTooLarge('payload_too_large'),

  /// The response never reached Beak's error format; a
  /// [BeakTransportException].
  transport('transport');

  const BeakErrorCode(this.wireName);

  /// The code as the wire format spells it.
  final String wireName;

  /// The code spelled [wireName] on the wire, or `null` when [wireName] is
  /// `null` or names no code this version knows (a newer server's, a proxy's).
  static BeakErrorCode? fromWireName(String? wireName) {
    for (final code in values) {
      if (code.wireName == wireName) {
        return code;
      }
    }
    return null;
  }
}
```

| Code | Becomes | HTTP |
| --- | --- | --- |
| `validation` | `BeakValidationException`, with `fieldErrors` when given | 422 |
| `notFound` | `BeakNotFoundException` | 404 |
| `authentication` | `BeakAuthenticationException` | 401 |
| `authorization` | `BeakAuthorizationException` | 403 |
| `configuration` | `BeakConfigurationException` | 500 |
| `storage` | `BeakStorageException` | 500 |
| `conflict` | `BeakConflictException` | 409 |
| `internal` | `BeakInternalException` | 500 |
| `payloadTooLarge` | `BeakPayloadTooLargeException` | 413 |
| `transport` | `BeakTransportException` | 502 |

`fieldErrors` only applies to `validation` and is ignored for the others. The message reaches the caller, except for `storage` and `internal`, where the server replaces it with a fixed body. The package tests pin every row:

```dart title="packages/beak_core/test/src/common/beak_exception_test.dart"
group('fromCode', () {
  test('builds the exception each code names, keeping code and message', () {
    for (final code in BeakErrorCode.values) {
      final exception = BeakException.fromCode(code, 'Message.');
      expect(exception.code, code);
      expect(exception.message, 'Message.');
      expect(exception.code.wireName, expectedCodeOf(exception));
    }
  });

  test('a validation failure carries the given field errors', () {
    final exception = BeakException.fromCode(
      BeakErrorCode.validation,
      'Already taken.',
      fieldErrors: const {
        'sku': ['Already taken.'],
      },
    );
    expect(
      exception,
      isA<BeakValidationException>().having(
        (error) => error.fieldErrors,
        'fieldErrors',
        {
          'sku': ['Already taken.'],
        },
      ),
    );
  });

  test('a validation failure without field errors has none', () {
    expect(
      BeakException.fromCode(BeakErrorCode.validation, 'Bad.'),
      isA<BeakValidationException>().having(
        (error) => error.fieldErrors,
        'fieldErrors',
        isEmpty,
      ),
    );
  });
});

group('BeakErrorCode', () {
  test('reads every wire name back, and nothing else', () {
    for (final code in BeakErrorCode.values) {
      expect(BeakErrorCode.fromWireName(code.wireName), code);
    }
    expect(BeakErrorCode.fromWireName('unknown'), isNull);
    expect(BeakErrorCode.fromWireName(null), isNull);
  });
});
```

## Exceptions outside the family

These are not `BeakException`s, because nothing maps them to an HTTP response.

| Type | Where | Behavior |
| --- | --- | --- |
| `BeakProjectConfigException` | `beak_cli` | `beak.yaml` cannot be read. The runner prints `beak.yaml: <message>` and exits `1`. |
| `BeakIrreversibleMigrationException` | `beak_backend` | Rolling back the baseline migration `beak introspect` writes. Carries `migration`. |
| `BeakTemplateException` | `beak_cli` | A block template in the agent files failed to render. |
| `FtpProtocolException` | `beak_storage_ftp` | Low-level FTP failure. The driver wraps it as `BeakStorageException`. |
| `UniqueConstraintException` | `worm` | Caught by the data source and the graph service and rethrown as `BeakConflictException`. |
| `ForeignKeyException`, `CheckConstraintException`, `DataException` | `worm` | Caught by the data source: a foreign key on delete is a `BeakConflictException`, the others a `BeakValidationException`. |

## Rules and limits

- Switch on `code` or on the exception type. Never parse `message`.
- Only `BeakValidationException` carries `fieldErrors`. A `BeakSaveError` also carries them, so a form can show receipt errors on the fields.
- `code` is a `BeakErrorCode` in Dart and its `wireName` string on the wire. A client of the JSON API that is not written in Dart matches the strings with a default branch, because a newer server may add a code.
- Typed messages are sent as written, except three that the middleware replaces and reports to `onUnexpectedError`: `BeakStorageException` becomes `File storage failed.`, `BeakConfigurationException` becomes `Server configuration error.` and `BeakInternalException` becomes `Internal server error.`. Keep secrets out of the message of every other exception you throw from a policy or preparer.
- `BeakClient` lets the `http` package's `ClientException` (a refused connection) propagate, and `beakRun` rethrows it unless `mapException` maps it. The panel's data source does the mapping for you: a `ClientException` or a `TimeoutException` that your `mapException` does not claim becomes a `BeakTransportException` with a generic message, so a list shows its error state instead of loading for ever.

## Source

- `packages/beak_core/lib/src/common/beak_exception.dart` defines the family.
- `packages/beak_core/lib/src/common/beak_result.dart` defines `BeakResult`, `BeakOk` and `BeakErr`.
- `packages/beak_core/lib/src/client/beak_client.dart` decodes error bodies.
- `packages/beak_core/lib/src/data/beak_commit.dart` defines `BeakSaveError`, `BeakOperationResult` and `BeakSaveResult`.
- `packages/beak_backend/lib/src/server/middleware/error_mapping_middleware.dart` maps exceptions to responses.
- `packages/beak_backend/lib/src/auth/beak_policy.dart` holds `enforcePolicyDecision`.
- `packages/beak_frontend/lib/src/data/beak_run.dart` and `packages/beak_frontend/lib/src/data/beak_resource_repository.dart` are the panel's catch boundary.
- `packages/beak_serverpod/lib/src/tunnel_http_client.dart` builds envelopes for transport faults.

## Continue reading

- [REST API](rest-api.md) lists the status each route returns and the request that provokes it.
- [Results and errors](../concepts/results-and-errors.md) explains why view models never catch.
- [Auth and policies](../backend/auth-and-policies.md) covers the 401 and 403 decisions.
- [Middleware](../backend/middleware.md) places the error-mapping boundary in the request pipeline.
