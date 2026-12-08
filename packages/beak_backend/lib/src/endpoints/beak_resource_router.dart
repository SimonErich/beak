import 'package:beak_core/beak_core.dart';
import 'package:beak_core/io.dart';
import 'package:beak_image/beak_image.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../auth/auth_router.dart';
import '../auth/beak_capability_policy.dart';
import '../auth/beak_policy.dart';
import '../common/beak_unexpected_error_listener.dart';
import '../data/worm/worm_data_source.dart';
import '../export/csv_export_service.dart';
import '../export/export_router.dart';
import '../server/beak_commit_options.dart';
import '../service/beak_framework_tables.dart';
import '../service/beak_resource_service.dart';
import '../service/commit/beak_graph_commit_service.dart';
import '../service/commit/beak_tree_rule.dart';
import '../uploads/upload_router.dart';
import '../uploads/upload_service.dart';
import '../writes/beak_write_bindings.dart';
import 'crud_handlers.dart';
import 'commit_router.dart';
import 'health_router.dart';
import 'local_uploads_router.dart';

/// The generated routes of one model's REST surface, relative to its mount
/// point (`/api/{table}`).
///
/// Wires the [BeakCrudHandlers] for [service] onto the query, aggregate,
/// batch, CRUD, and relation attach/detach routes, each gated by [policy].
/// A query asking for more than [maxPerPage] rows is served [maxPerPage].
/// Internal to `beak_backend`: [beakApiRouter] mounts one of these per
/// registered model.
// --8<-- [start:beakResourceRouter]
Router beakResourceRouter(
  BeakResourceService service, {
  BeakPolicy policy = const BeakAllowAllPolicy(),
  BeakModelRegistry? registry,
  bool graphOnly = false,
  int maxPerPage = BeakPagination.maxPerPage,
}) {
  final handlers = BeakCrudHandlers(
    service,
    policy: policy,
    registry: registry,
    maxPerPage: maxPerPage,
  );
  Response closedCreate(Request request) =>
      handlers.requireGraph(request, BeakDirectWrite.create);
  Response closedUpdate(Request request, String id) =>
      handlers.requireGraph(request, BeakDirectWrite.update, id);
  Response closedDelete(Request request, String id) =>
      handlers.requireGraph(request, BeakDirectWrite.delete, id);
  Response closedRestore(Request request, String id) =>
      handlers.requireGraph(request, BeakDirectWrite.restore, id);
  Response closedRelation(Request request, String id, String relationKey) =>
      handlers.requireGraph(request, BeakDirectWrite.update, id);
  return Router()
    ..get('/capabilities', handlers.capabilities)
    ..post('/query', handlers.query)
    ..post('/validate', handlers.validateRecord)
    ..post('/aggregate', handlers.aggregate)
    ..post('/summary', handlers.summary)
    ..post('/batch', handlers.batch)
    ..post('/', graphOnly ? closedCreate : handlers.create)
    ..get('/<id>', handlers.getOne)
    ..patch('/<id>', graphOnly ? closedUpdate : handlers.update)
    ..delete('/<id>', graphOnly ? closedDelete : handlers.delete)
    ..post('/<id>/restore', graphOnly ? closedRestore : handlers.restore)
    ..post(
      '/<id>/relations/<relationKey>/attach',
      graphOnly ? closedRelation : handlers.attach,
    )
    ..post(
      '/<id>/relations/<relationKey>/detach',
      graphOnly ? closedRelation : handlers.detach,
    );
}
// --8<-- [end:beakResourceRouter]

/// The full generated API: one resource router per registered model
/// (mounted under `/api/{table}`, with CSV export), the graph commit
/// endpoints, the health probes, the auth surface when [auth] is configured,
/// and per-column upload endpoints when [storage] is — registering a model is
/// all it takes to get its surface, and every operation consults [policy].
///
/// [now] and [generateId] are the clock and the id mint behind every write:
/// the per-record CRUD routes, the graph commits, and the upload storage keys
/// all use them, so a frozen-clock test sees one instant on every path.
/// [maxPerPage] is the largest page a query is served; a larger request is
/// answered at this size (default: `BeakPagination.maxPerPage`, 200).
///
/// Whatever [policy] allows, an operation outside a model's
/// `BeakModel.capabilities` is refused (`canView`, `canCreate`, `canUpdate`
/// and `canDelete` are all asked through a wrapper that checks them first), so
/// a permissive policy cannot enable what the model does not support.
///
/// [transformRunner] overrides the image pipeline behind the uploads (default:
/// the real `beak_image` runner), and [signedUrlLifetime] is how long the
/// links `GET /api/{table}/{column}/upload?key=` returns stay valid on
/// drivers that sign them (default: one hour).
///
/// [preparePlan] normalizes and validates complete graphs within a
/// transaction. [graphOnly] restricts models to the commit write path,
/// rejecting direct CRUD and relationship mutations while retaining all read
/// operations; every model it names must be registered, and it needs no
/// [preparePlan] when the direct routes are all you want closed.
///
/// [options] carries everything that shapes graph commits as one value (see
/// [BeakCommitOptions]): the hooks, the write bindings, the tree rules, the
/// closed routes and the framework tables. [preparePlan], [finalizePlan],
/// [executeOperation], [trees], [mapException], [graphOnly], [commitReceipts]
/// and [maxStagedReceipts] are shorthands for its fields and win when both
/// are given. `options.writes` is validated against [registry] and persists
/// each operation through the handler its model names; it excludes an
/// [executeOperation].
///
/// [commitReceipts] maps the graph-commit receipts onto a table (default:
/// Beak's own `_beak_commit_receipts`), for a host whose migrations Beak does
/// not own.
///
/// The commit routes exist for every data source. A [WormDataSource] on a
/// transactional adapter saves a graph atomically with a durable receipt;
/// any other source is written through its ordinary CRUD calls, staged, with
/// its receipts kept in memory ([maxStagedReceipts] of them, default 1024).
///
/// [onUnexpectedError] receives the failures the readiness probe swallows, so
/// `/readyz` can answer with a generic detail instead of the raw error, and
/// those a graph commit records in a receipt instead of throwing.
///
/// `BeakServer` composes this with the full middleware stack, and a project
/// normally reaches it through the generated host. Call it directly to embed
/// Beak in a larger Shelf app: the result is a Shelf [Handler]; wrap it in a
/// [Pipeline] with Beak's JSON and error-mapping middleware so typed
/// exceptions become HTTP/JSON.
///
/// ```dart
/// final registry = buildBeakRegistry();
/// final handler = const Pipeline()
///     .addMiddleware(beakJsonMiddleware())
///     .addMiddleware(beakErrorMappingMiddleware())
///     .addHandler(
///       beakApiRouter(
///         registry: registry,
///         dataSource: WormDataSource(registry, adapter: Worm.adapter()),
///       ),
///     );
/// // POST /api/products/query, GET /api/products/<id>, ... are now live.
/// ```
Handler beakApiRouter({
  required BeakModelRegistry registry,
  required BeakDataSource dataSource,
  BeakCommitOptions options = const BeakCommitOptions(),
  BeakPolicy policy = const BeakAllowAllPolicy(),
  BeakAuthSessions? auth,
  BeakStorageDriver? storage,
  BeakTransformRunner? transformRunner,
  Duration? signedUrlLifetime,
  DateTime Function()? now,
  String Function()? generateId,
  BeakSavePlanPreparer? preparePlan,
  BeakSavePlanFinalizer? finalizePlan,
  BeakSaveOperationExecutor? executeOperation,
  List<BeakTreeRule> trees = const [],
  BeakException? Function(Object error, StackTrace stackTrace)? mapException,
  List<BeakModel> graphOnly = const [],
  BeakCommitReceiptTable? commitReceipts,
  int? maxStagedReceipts,
  int maxPerPage = BeakPagination.maxPerPage,
  BeakUnexpectedErrorListener? onUnexpectedError,
}) {
  // Whatever [policy] says, an operation a model's capabilities leave out is
  // refused: every route below consults this one wrapper.
  final BeakPolicy enforced = BeakCapabilityPolicy.enforcing(policy);
  final BeakCommitOptions commit = options.copyWith(
    preparePlan: preparePlan,
    finalizePlan: finalizePlan,
    executeOperation: executeOperation,
    trees: trees.isEmpty ? null : trees,
    mapException: mapException,
    graphOnly: graphOnly.isEmpty ? null : graphOnly,
    tables: commitReceipts == null
        ? null
        : BeakFrameworkTables(
            receipts: commitReceipts,
            outbox: options.tables.outbox,
          ),
    maxStagedReceipts: maxStagedReceipts,
  );
  final BeakSaveOperationExecutor? execute = _executorOf(commit, registry);
  // --8<-- [start:graphOnlyGuards]
  final graphOnlyTables = {
    for (final model in commit.graphOnly)
      registry.byTableOrThrow(model.table).table,
  };
  if ((commit.preparePlan != null ||
          commit.finalizePlan != null ||
          execute != null) &&
      dataSource is! WormDataSource) {
    throw const BeakConfigurationException(
      'Graph preparation requires a Worm data source.',
    );
  }
  final constrainedTables = <String>{
    ...graphOnlyTables,
    for (final model in registry.all)
      if (!model.behavior.isEmpty) model.table,
  };
  // --8<-- [end:graphOnlyGuards]
  final protectedOwners = <String>{};
  void protectOwned(BeakModel model) {
    if (!protectedOwners.add(model.table)) return;
    constrainedTables.add(model.table);
    for (final relation in model.relationships) {
      if (relation case BeakChildRelationship(owned: true)) {
        protectOwned(registry.byTableOrThrow(relation.relatedTable));
      }
    }
  }

  for (final model in registry.all) {
    if (model.behavior.editableWhen != null) protectOwned(model);
  }
  void protect(BeakModel model, List<BeakRelationLoad> loads) {
    constrainedTables.add(model.table);
    for (final load in loads) {
      final relation = model.relationshipByKey(load.relationKey);
      if (relation == null) {
        throw BeakConfigurationException(
          'Model "${model.table}" loads the relationship '
          '"${load.relationKey}", which it does not declare.',
        );
      }
      protect(registry.byTableOrThrow(relation.relatedTable), load.nested);
    }
  }

  for (final model in registry.all) {
    final loads = [
      for (final rule in model.validationRules) ...rule.relationLoads,
      ...model.behavior.relationLoads,
    ];
    if (loads.isNotEmpty) protect(model, loads);
  }
  if (constrainedTables.length > graphOnlyTables.length &&
      dataSource is! WormDataSource) {
    throw const BeakConfigurationException(
      'Shared relationship validation requires an atomic graph data source.',
    );
  }
  final router = Router(
    notFoundHandler: (Request request) => throw BeakNotFoundException(
      'No handler for ${request.method} /${request.url.path}.',
    ),
  );
  // Outside `/api`, and mounted first. The auth middleware skips the same
  // paths (`beakProbePaths`), so a platform's probes never meet the guard
  // that protects the API.
  router.mount(
    '/',
    beakHealthRouter(
      registry: registry,
      dataSource: dataSource,
      onUnexpectedError: onUnexpectedError,
    ).call,
  );
  // Files the local-disk driver wrote are served by this server, so an
  // upload's URL resolves with no CDN, bucket or proxy in front.
  if (storage case final BeakLocalDiskStorageDriver local) {
    router.mount('/', beakLocalUploadsRouter(local).call);
  }
  if (auth != null) {
    router.mount('/api/auth', beakAuthRouter(auth).call);
  }
  final exportService = CsvExportService(registry, dataSource);
  // --8<-- [start:commitRoutes]
  registerBeakCommitRoutes(
    router,
    BeakGraphCommitService(
      registry: registry,
      source: dataSource,
      policy: enforced,
      preparePlan: commit.preparePlan,
      finalizePlan: commit.finalizePlan,
      executeOperation: execute,
      trees: commit.trees,
      mapException: commit.mapException,
      onUnexpectedError: onUnexpectedError,
      receipts: commit.tables.receipts,
      maxStagedReceipts:
          commit.maxStagedReceipts ??
          BeakGraphCommitService.defaultMaxStagedReceipts,
      now: now,
      generateId: generateId,
    ),
  );
  // --8<-- [end:commitRoutes]
  final uploads = storage == null
      ? null
      : UploadService(
          registry: registry,
          storage: storage,
          transformRunner: transformRunner ?? const ImageTransformRunner(),
          generateKeyId: generateId,
          signedUrlLifetime:
              signedUrlLifetime ?? UploadService.defaultSignedUrlLifetime,
        );
  for (final model in registry.all) {
    final service = BeakResourceService(
      model,
      dataSource,
      registry: registry,
      now: now,
      generateId: generateId,
    );
    final resourceRouter = beakResourceRouter(
      service,
      policy: enforced,
      registry: registry,
      graphOnly: constrainedTables.contains(model.table),
      maxPerPage: maxPerPage,
    );
    registerExportRoutes(
      resourceRouter,
      model: model,
      service: exportService,
      policy: enforced,
    );
    if (uploads != null) {
      registerUploadRoutes(
        resourceRouter,
        model: model,
        service: uploads,
        policy: enforced,
        dataSource: dataSource,
      );
    }
    router.mount('/api/${model.table}', resourceRouter.call);
  }
  return router.call;
}

/// The executor [options] asks for: its own, or one that runs each operation
/// through the handler `options.writes` binds to the operation's model.
///
/// Throws a [BeakConfigurationException] when both are set, or when the
/// bindings cannot serve [registry].
BeakSaveOperationExecutor? _executorOf(
  BeakCommitOptions options,
  BeakModelRegistry registry,
) {
  final BeakWriteBindings<Enum>? writes = options.writes;
  if (writes == null) return options.executeOperation;
  if (options.executeOperation != null) {
    throw const BeakConfigurationException(
      'Pass either writes or executeOperation, not both: writes already '
      'builds the executor.',
    );
  }
  writes.validate(registry);
  return (BeakSaveOperationContext context) =>
      writes.handlerForModel(context.model).run(context);
}
