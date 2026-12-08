import 'dart:async';
import 'dart:convert';

import 'package:beak_backend/beak_backend.dart';
import 'package:beak_core/beak_core.dart';
import 'package:beak_serverpod/wire.dart';
import 'package:serverpod/serverpod.dart'
    show AuthenticationInfo, LogLevel, Session;
import 'package:shelf/shelf.dart' as shelf;
import 'package:worm/worm.dart' show DatabaseAdapter;

import 'beak_admin_gate.dart';
import 'beak_serverpod.dart';
import 'beak_serverpod_framework_tables.dart';
import 'beak_serverpod_write.dart';
import 'beak_tunnel_path.dart';
import 'serverpod_session_adapter.dart';

/// Turns the signed-in Serverpod user into the principal Beak's policies
/// decide on, or `null` to refuse the request (403).
///
/// It runs after the configured admission rule accepts the session.
///
/// Throw a [BeakAuthenticationException] or [BeakAuthorizationException] to
/// refuse with 401 or 403 and a message.
typedef BeakServerpodPrincipalResolver =
    FutureOr<BeakPrincipal?> Function(Session session, AuthenticationInfo auth);

/// Resolves live access to the tunnel before the principal or database is used.
///
/// It runs on every authenticated request. Return false or throw a typed
/// authentication/authorization exception to refuse admission.
typedef BeakServerpodAdmission =
    FutureOr<bool> Function(Session session, AuthenticationInfo auth);

/// Stock admission rules.
abstract final class BeakServerpodAdmissionRules {
  /// Requires the standard admin scope, preserving the default gate.
  static bool adminScope(Session session, AuthenticationInfo auth) =>
      auth.scopes.contains(BeakScopes.admin);
}

/// Stock principal resolvers.
abstract final class BeakServerpodPrincipal {
  /// The user's id, with every scope name as a role.
  static BeakPrincipal fromScopes(Session session, AuthenticationInfo auth) =>
      BeakPrincipal(
        id: auth.userIdentifier,
        roles: {
          for (final scope in auth.scopes)
            if (scope.name case final String name) name,
        },
      );
}

/// Beak's stock Shelf pipeline, run in memory inside a Serverpod request.
///
/// One app-owned endpoint method feeds it envelopes:
///
/// ```dart
/// final bookshopBeak = BeakServerpodEngine(
///   registry: bookshopRegistry,
///   policy: bookshopPolicy,
///   graphOnly: [const OrderModel()],
///   preparePlan: const BookshopOrderRules().prepare,
/// );
///
/// class BeakAdminEndpoint extends Endpoint with BeakAdminGate {
///   Future<String> dispatch(Session session, String request) =>
///       bookshopBeak.dispatch(session, request);
/// }
/// ```
///
/// Per request, [dispatch]:
///
/// 1. decodes envelope v1 and refuses any path outside `/api/**` (see
///    [beakTunnelUrl]) with 404;
/// 2. drops every header but [beakWireRequestHeaders];
/// 3. refuses a session that is not signed in (401) or fails [admit] (403),
///    which defaults to [BeakScopes.admin], then resolves the principal from
///    `session.authenticated` alone and hands it to Beak's auth middleware
///    through a context value only this library can create, so no header
///    can forge an identity;
/// 4. runs the pipeline inside [BeakServerpod.runInSession], so every
///    statement Beak issues uses the request's Serverpod session, pool and
///    (in a graph commit) one Serverpod transaction;
/// 5. logs requests and unexpected errors through the configured callbacks,
///    which default to `session.log`.
final class BeakServerpodEngine {
  /// Builds the pipeline once; [policy] is required on purpose, there is no
  /// allow-all default.
  ///
  /// [graphOnly] models accept writes only through `POST /api/commits`
  /// (their [preparePlan] owns the invariants). [frameworkTables] maps the
  /// graph-commit receipts onto the tool-owned Serverpod model
  /// ([beakServerpodFrameworkTables]). [now] is the clock behind every write.
  ///
  /// [adapter] is the worm adapter Beak runs on. It defaults to a
  /// [ServerpodSessionAdapter] that takes the request's session from the
  /// zone. Pass a decorator over one to audit or record statements; typed ORM
  /// hooks (`sessionOf`/`transactionOf`) need the undecorated adapter.
  BeakServerpodEngine({
    required this.registry,
    required BeakPolicy policy,
    this.principal = BeakServerpodPrincipal.fromScopes,
    this.admit = BeakServerpodAdmissionRules.adminScope,
    this.onUnexpectedError = _logError,
    void Function(BeakRequestLogEntry) onRequest = _logRequest,
    String Function()? generateId,
    BeakSavePlanPreparer? preparePlan,
    BeakSavePlanFinalizer? finalizePlan,
    BeakSaveOperationExecutor? executeOperation,
    List<BeakTreeRule> trees = const [],
    BeakException? Function(Object error, StackTrace stackTrace)? mapException,
    List<BeakModel> graphOnly = const [],
    int statementTimeoutInSeconds = 30,
    this.frameworkTables = beakServerpodFrameworkTables,
    DateTime Function()? now,
    DatabaseAdapter? adapter,
  }) : _source = WormDataSource(
         registry,
         adapter:
             adapter ??
             ServerpodSessionAdapter(
               statementTimeoutInSeconds: statementTimeoutInSeconds,
             ),
         now: now,
       ) {
    _handler = _pipeline(
      registry: registry,
      policy: policy,
      preparePlan: preparePlan,
      finalizePlan: finalizePlan,
      executeOperation: executeOperation,
      trees: trees,
      mapException: mapException,
      graphOnly: graphOnly,
      frameworkTables: frameworkTables,
      now: now,
      generateId: generateId,
      onUnexpectedError: onUnexpectedError,
      onRequest: onRequest,
      dataSource: _source,
    );
  }

  /// Builds the pipeline from generated models and their server handlers.
  ///
  /// This is the one-line composition a generated admin uses: it registers
  /// [models], derives the policy from each model's permissions, admission,
  /// capabilities and [handlers]' row scopes, and validates the handlers'
  /// write bindings against the models.
  ///
  /// ```dart
  /// final engine = BeakServerpodEngine.admitted(
  ///   models: qateryAdminModels,
  ///   handlers: QateryAdminHandlers(voucher: VoucherAdminHandler()),
  ///   principal: resolveQateryPrincipal,
  ///   trees: qateryAdminTrees,
  /// );
  /// ```
  ///
  /// The handlers run in the save transaction; a stock model is persisted
  /// the stock way.
  factory BeakServerpodEngine.admitted({
    required List<BeakModel> models,
    required BeakServerpodPrincipalResolver principal,
    required BeakServerpodHandlers handlers,
    List<BeakTreeRule> trees = const [],
    BeakServerpodAdmission admit = BeakServerpodAdmissionRules.adminScope,
    BeakUnexpectedErrorListener onUnexpectedError = _logError,
    void Function(BeakRequestLogEntry) onRequest = _logRequest,
    String Function()? generateId,
    BeakSavePlanPreparer? preparePlan,
    BeakSavePlanFinalizer? finalizePlan,
    BeakException? Function(Object error, StackTrace stackTrace)? mapException,
    List<BeakModel> graphOnly = const [],
    int statementTimeoutInSeconds = 30,
    BeakFrameworkTables frameworkTables = beakServerpodFrameworkTables,
    DateTime Function()? now,
    DatabaseAdapter? adapter,
  }) {
    final registry = BeakModelRegistry.of(models);
    final writes = handlers.writes;
    if (writes == null) {
      final writable = [
        for (final model in registry.all)
          if (model.admission?.write != null) model.table,
      ];
      if (writable.isNotEmpty) {
        throw BeakConfigurationException(
          'The server handlers return no write bindings, but '
          '${writable.map((table) => '"$table"').join(', ')} admit writes. '
          'Return them from the generated handlers, or close the writes.',
        );
      }
    } else {
      writes.validate(registry);
    }
    return BeakServerpodEngine(
      registry: registry,
      policy: BeakPolicies.admitted(registry, scopes: handlers.scopes),
      principal: principal,
      admit: admit,
      onUnexpectedError: onUnexpectedError,
      onRequest: onRequest,
      generateId: generateId,
      preparePlan: preparePlan,
      finalizePlan: finalizePlan,
      executeOperation: writes == null
          ? null
          : (context) => writes.handlerForModel(context.model).run(context),
      trees: trees,
      mapException: mapException,
      graphOnly: graphOnly,
      statementTimeoutInSeconds: statementTimeoutInSeconds,
      frameworkTables: frameworkTables,
      now: now,
      adapter: adapter,
    );
  }

  /// The models this engine serves.
  final BeakModelRegistry registry;

  /// Maps the signed-in Serverpod user to a Beak principal.
  final BeakServerpodPrincipalResolver principal;

  /// Live admission checked for every authenticated request.
  final BeakServerpodAdmission admit;

  /// Receives opaque unexpected failures, including admission failures.
  final BeakUnexpectedErrorListener onUnexpectedError;

  /// Where the graph-commit receipts live.
  final BeakFrameworkTables frameworkTables;

  final WormDataSource _source;
  late final shelf.Handler _handler;

  /// How long a commit receipt is kept by
  /// [pruneExpiredReceipts] unless told otherwise.
  static const Duration receiptRetention = Duration(days: 30);

  /// Deletes the commit receipts older than [retain] (default: 30 days).
  ///
  /// Schedule this from a host `FutureCall`; Serverpod only discovers those in
  /// the host package, so the engine cannot register one itself. The window
  /// must stay longer than any client retry, because a pruned receipt no
  /// longer protects a replayed save.
  Future<int> pruneExpiredReceipts(
    Session session, {
    Duration retain = receiptRetention,
  }) => pruneReceipts(
    session,
    olderThan: DateTime.now().toUtc().subtract(retain),
  );

  /// Deletes durable receipts strictly older than [olderThan], using the mapped
  /// receipt table and the maintenance session. Schedule this in the host.
  /// Removing a receipt ends its replay protection; retain it longer than any
  /// supported client retry window. No endpoint exposes this operation.
  Future<int> pruneReceipts(Session session, {required DateTime olderThan}) =>
      BeakServerpod.runInSession(
        session,
        () => BeakGraphCommitService(
          registry: registry,
          source: _source,
          receipts: frameworkTables.receipts,
        ).pruneReceipts(olderThan: Duration.zero, now: () => olderThan),
      );

  static shelf.Handler _pipeline({
    required BeakModelRegistry registry,
    required BeakPolicy policy,
    required BeakSavePlanPreparer? preparePlan,
    required BeakSavePlanFinalizer? finalizePlan,
    required BeakSaveOperationExecutor? executeOperation,
    required List<BeakTreeRule> trees,
    required BeakException? Function(Object error, StackTrace stackTrace)?
    mapException,
    required List<BeakModel> graphOnly,
    required BeakFrameworkTables frameworkTables,
    required DateTime Function()? now,
    required WormDataSource dataSource,
    required String Function()? generateId,
    required BeakUnexpectedErrorListener onUnexpectedError,
    required void Function(BeakRequestLogEntry) onRequest,
  }) => const shelf.Pipeline()
      .addMiddleware(beakRequestLogMiddleware(onRequest: onRequest))
      .addMiddleware(beakJsonMiddleware())
      .addMiddleware(
        beakErrorMappingMiddleware(onUnexpectedError: onUnexpectedError),
      )
      .addMiddleware(beakAuthMiddleware(guard: const _TrustedGuard()))
      .addHandler(
        beakApiRouter(
          registry: registry,
          dataSource: dataSource,
          policy: policy,
          preparePlan: preparePlan,
          finalizePlan: finalizePlan,
          executeOperation: executeOperation,
          trees: trees,
          mapException: mapException,
          graphOnly: graphOnly,
          commitReceipts: frameworkTables.receipts,
          now: now,
          generateId: generateId,
          onUnexpectedError: onUnexpectedError,
        ),
      );

  /// Runs one envelope-v1 request on [session] and returns the response
  /// envelope.
  // --8<-- [start:dispatch]
  Future<String> dispatch(Session session, String request) =>
      BeakServerpod.runInSession(
        session,
        () async => (await _handle(session, request)).encode(),
      );
  // --8<-- [end:dispatch]

  Future<BeakWireResponse> _handle(Session session, String envelope) async {
    final BeakWireRequest wire;
    try {
      wire = BeakWireRequest.decode(envelope);
    } on BeakValidationException catch (error) {
      return _error(400, error);
    }
    final Uri? url = beakTunnelUrl(wire.path, wire.query);
    if (url == null) {
      return _error(
        404,
        BeakNotFoundException('No handler for ${wire.method} ${wire.path}.'),
      );
    }
    final AuthenticationInfo? auth = session.authenticated;
    if (auth == null) {
      // The endpoint gate normally answers first; this is the fallback when
      // the engine is mounted behind an ungated endpoint.
      return _error(
        401,
        const BeakAuthenticationException('Sign in to use the Beak admin.'),
      );
    }
    final BeakPrincipal? resolved;
    try {
      if (!await admit(session, auth)) {
        return _error(403, const BeakAuthorizationException(_notAllowed));
      }
      resolved = await principal(session, auth);
    } on BeakAuthenticationException catch (error) {
      return _error(401, error);
    } on BeakAuthorizationException catch (error) {
      return _error(403, error);
    } on Object catch (error, stackTrace) {
      onUnexpectedError(error, stackTrace);
      return _error(500, const BeakInternalException('Internal server error.'));
    }
    if (resolved == null) {
      return _error(403, const BeakAuthorizationException(_notAllowed));
    }
    final shelf.Response response = await _handler(
      shelf.Request(
        wire.method,
        url,
        headers: {
          for (final MapEntry(:key, :value) in wire.headers.entries)
            key == 'x-beak-request-id' ? 'x-request-id' : key: value,
        },
        body: wire.body,
        context: {_trustedPrincipalKey: _TrustedPrincipal(resolved)},
      ),
    );
    return BeakWireResponse(
      status: response.statusCode,
      headers: {
        for (final MapEntry(:key, :value) in response.headers.entries)
          if (!_hopByHop.contains(key.toLowerCase())) key: value,
      },
      body: await response.readAsString(),
    );
  }

  static const String _notAllowed = 'Not allowed to use the Beak admin.';

  static const Set<String> _hopByHop = {
    'content-length',
    'transfer-encoding',
    'connection',
  };

  static BeakWireResponse _error(int status, BeakException error) =>
      BeakWireResponse(
        status: status,
        headers: const {'content-type': 'application/json; charset=utf-8'},
        body: jsonEncode({
          'code': error.code.wireName,
          'message': error.message,
        }),
      );

  static void _logRequest(BeakRequestLogEntry entry) =>
      BeakServerpod.currentSessionOrNull?.log(
        'beak ${entry.method} /${entry.path} -> ${entry.statusCode} '
        '(${entry.duration.inMilliseconds} ms) [${entry.requestId}]',
        level: entry.statusCode >= 500 ? LogLevel.error : LogLevel.info,
      );

  static void _logError(Object error, StackTrace stackTrace) =>
      BeakServerpod.currentSessionOrNull?.log(
        'beak: unexpected error',
        level: LogLevel.error,
        exception: error,
        stackTrace: stackTrace,
      );
}

const String _trustedPrincipalKey = 'beak.serverpod.principal';

/// Only this library can construct one, so a context entry of this type
/// always comes from [BeakServerpodEngine.dispatch].
final class _TrustedPrincipal {
  const _TrustedPrincipal(this.principal);

  final BeakPrincipal principal;
}

/// Reads the principal [BeakServerpodEngine] resolved from the Serverpod
/// session. Headers are never consulted.
// --8<-- [start:TrustedGuard]
final class _TrustedGuard implements BeakAuthGuard {
  const _TrustedGuard();

  @override
  Future<BeakPrincipal?> authenticate(shelf.Request request) async =>
      switch (request.context[_trustedPrincipalKey]) {
        _TrustedPrincipal(:final principal) => principal,
        _ => null,
      };
}
// --8<-- [end:TrustedGuard]
