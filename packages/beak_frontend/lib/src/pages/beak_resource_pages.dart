import '../presentation/beak_record_template.dart';
import '../actions/beak_model_action_runner.dart';
import '../auth/beak_auth_adapter.dart';
import '../auth/beak_session_store.dart';
import '../query/beak_list_definition.dart';
import '../formatting/beak_formatting.dart';
import '../query/beak_list_export.dart';
import '../presentation/beak_action_presentation.dart';
import '../panel/beak_back_button.dart';
import '../form/beak_form_session.dart';
import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:obers_ui/obers_ui.dart';
import 'package:signals/signals_flutter.dart';

import '../actions/beak_action.dart';
import '../localization/beak_localizations.dart';
import '../actions/beak_action_button.dart';
import '../actions/beak_action_menu.dart';
import '../blocks/beak_block_host.dart';
import '../blocks/beak_block.dart';
import '../data/beak_data_changes.dart';
import '../di/beak_locator.dart';
import '../data/beak_resource_repository.dart';
import '../data/beak_table_capabilities.dart';
import '../filters/beak_filter_widget.dart';
import '../form/beak_configured_form.dart';
import '../form/beak_form_controller_builder.dart' show BeakFormValueMode;
import '../form/beak_form_layout.dart';
import '../panel/beak_resource_screen.dart';
import '../panel/beak_panel_access.dart';
import '../panel/beak_metadata_aside.dart';
import '../panel/beak_panel_config.dart';
import '../panel/beak_routes.dart';
import '../table/beak_data_table.dart';
import '../table/beak_table_action.dart';
import '../table/beak_table_view_model.dart';
import 'beak_default_show_layout.dart';
import 'beak_page_scaffold.dart';
import '../query/beak_query_controller.dart';
import '../query/beak_query_scope.dart';
import '../query/beak_list_toolbar.dart';

/// The generated list page: the resource's filter bar, its global actions
/// (create built in), and a [BeakDataTable] whose rows navigate to the
/// show page — declaring a [BeakResource] is all it takes.
class BeakResourceListPage extends HookWidget {
  /// Creates the list page for [resource] over [dataSource].
  const BeakResourceListPage({
    required this.resource,
    required this.dataSource,
    super.key,
  });

  /// The resource this page lists.
  final BeakResource resource;

  /// The source queries and mutations run against.
  final BeakDataSource dataSource;

  @override
  Widget build(BuildContext context) {
    final panelAccess = BeakPanelAccess.of(context);
    final filter = useState<BeakFilter?>(null);
    final generation = useState(0);
    final tableViewModel = useRef<BeakTableViewModel?>(null);
    final selection = useState<BeakTableSelection?>(null);
    final BeakModel model = resource.model;
    final tableScreen = switch (resource.screenFor(BeakScreenRole.list)) {
      final BeakTableScreen screen => screen,
      _ => null,
    };
    final definition = tableScreen?.definition;
    final filters = definition != null && definition.filters.isNotEmpty
        ? definition.filters
        : resource.effectiveFilters;
    final sharedQuery = useMemoized(
      () => definition == null
          ? null
          : BeakQueryController(
              model: model,
              base: tableScreen?.query,
              presets: definition.presets,
              columns: definition.columns.isNotEmpty
                  ? definition.columns
                  : [
                      for (final field
                          in tableScreen?.fields ??
                              const <BeakScalarField<Object>>[])
                        BeakTableColumn.field(field),
                    ],
              searchFields: resource.globalSearchSources,
              initial: BeakQueryState(
                preset: definition.initialPreset?.key,
                showHeader: definition.headerInitiallyVisible,
                sorts: tableScreen?.query?.sorts ?? const [],
                perPage:
                    tableScreen?.query?.pagination.perPage ??
                    definition.pageSize,
              ),
            ),
      [model, dataSource, definition, tableScreen?.query],
    );
    useEffect(() => sharedQuery?.dispose, [sharedQuery]);
    final access = useBeakTableCapabilities(dataSource, model.table);
    final GoRouter router = GoRouter.of(context);
    final actionContext = BeakActionContext(
      buildContext: context,
      model: model,
      dataSource: dataSource,
      router: router,
      refresh: () async => generation.value += 1,
      stageRemoval: (id) {
        final viewModel = tableViewModel.value;
        final removed = viewModel == null || viewModel.isDisposed
            ? null
            : viewModel.removeLocally(id);
        return () {
          if (removed != null && viewModel != null && !viewModel.isDisposed) {
            viewModel.insertLocally(removed.record, removed.index);
          }
        };
      },
      onError: resource.onActionError,
      canExecute: (action) => resource.allowsActionTo(panelAccess, action),
    );

    final repository = BeakResourceRepository(dataSource);

    Future<List<BeakRecord>?> recordsOf(List<Object> ids) async {
      final result = ids.length == 1
          ? (await repository.getOne(
              model.table,
              ids.single,
            )).map((record) => [record])
          : await repository.batchGet(model.table, ids);
      return switch (result) {
        BeakOk(:final value) => value,
        BeakErr(:final error) => () {
          actionContext.reportError(error);
          return null;
        }(),
      };
    }

    BeakTableAction rowAction(BeakRecordAction action) => BeakTableAction(
      id: action.key,
      label: beakActionLabel(action, context),
      icon: action.icon,
      destructive: action.color == BeakColor.error,
      visibleWhen: switch (action) {
        BeakEditAction() => model.behavior.editableWhen,
        BeakDeleteAction() ||
        BeakArchiveAction() => model.behavior.deletableWhen,
        _ => null,
      },
      onRun: (ids) async {
        if (!actionContext.checkPermission(action)) return;
        // The built-in view/edit actions only navigate by id — the row
        // already rendered from the full record, so re-fetching it before
        // dispatch would be a wasted round-trip.
        switch (action) {
          case BeakViewAction():
            for (final id in ids) {
              router.go(
                _withReturnTo(router, BeakRoutes.show(model.table, id)),
              );
            }
          case BeakEditAction():
            for (final id in ids) {
              router.go(
                _withReturnTo(router, BeakRoutes.edit(model.table, id)),
              );
            }
          case BeakDeleteAction() || BeakArchiveAction():
            // These built-ins confirm and mutate by identity only. The server
            // validates current state during the write; a preflight GET would
            // add latency without making that decision atomic.
            for (final id in ids) {
              await executeBeakAction(
                action: action,
                context: actionContext,
                record: BeakRecord(
                  values: {model.primaryKey.key: BeakValue.of(id)},
                ),
              );
            }
          default:
            for (final record in await recordsOf(ids) ?? const <BeakRecord>[]) {
              await executeBeakAction(
                action: action,
                context: actionContext,
                record: record,
              );
            }
        }
      },
    );

    BeakTableAction bulkAction(BeakBulkAction action) => BeakTableAction(
      id: action.key,
      label: action.label,
      icon: action.icon,
      destructive: action.color == BeakColor.error,
      onRun: (ids) async {
        if (!actionContext.checkPermission(action)) return;
        final records = await recordsOf(ids);
        if (records == null) return;
        await executeBeakAction(
          action: action,
          context: actionContext,
          records: records,
        );
      },
    );

    Widget content() {
      final listDefaults =
          beakDependencies(context).isRegistered<BeakPanelConfig>()
          ? beakDependencies(context)<BeakPanelConfig>().defaults
          : null;
      var spec =
          sharedQuery?.query ??
          tableScreen?.query ??
          BeakQuerySpec(
            table: model.table,
          ).paginate(perPage: listDefaults?.pageSize);
      final base = spec.filter;
      final combined = switch ((base, filter.value)) {
        (final BeakFilter a, final BeakFilter b) => BeakAndFilter([a, b]),
        (_, final BeakFilter b) => b,
        _ => base,
      };
      if (combined case final BeakFilter active) {
        spec = BeakQuerySpec(
          table: spec.table,
          filter: active,
          sorts: spec.sorts,
          search: spec.search,
          relationLoads: spec.relationLoads,
          pagination: spec.pagination,
          withTrashed: spec.withTrashed,
        );
      }

      final availableBulkActions = <BeakTableAction>[
        for (final action in resource.bulkActions) bulkAction(action),
        // A model command writes, so a resource that cannot be edited offers
        // none of them on a selection.
        if (resource.allowsEditTo(panelAccess))
          for (final commanded in {
            ...?definition?.bulkModelActions,
            for (final presentation
                in definition?.bulkActions ?? const <BeakActionPresentation>[])
              ?presentation.modelAction,
          })
            if (panelAccess.canAction(model, commanded))
              BeakTableAction(
                id: BeakActionPresentation.keyOfModelAction(commanded),
                label: model.actionLabelOf(commanded),
                icon: OiIcons.play,
                onRun: (ids) async {
                  final action = model.behavior.action(commanded.name);
                  final label = model.actionLabelOf(action);
                  final confirmed = await showOiDialog<bool>(
                    context,
                    builder: (context, close) => OiDialog.confirm(
                      label: label,
                      title: label,
                      content: OiLabel.body(
                        BeakLocalizations.of(
                          context,
                        ).applyToSelection(label, ids.length),
                      ),
                      actions: [
                        OiButton.ghost(
                          label: BeakLocalizations.of(context).cancel,
                          onTap: () => close(false),
                        ),
                        OiButton.primary(
                          label: label,
                          onTap: () => close(true),
                        ),
                      ],
                      onClose: () => close(false),
                    ),
                  );
                  if (confirmed != true || !context.mounted) return;
                  BeakRecord? arguments = action.inputModel == null
                      ? const BeakRecord(values: {})
                      : null;
                  var cancelled = false;
                  var changed = false;
                  final failures = <String>[];
                  for (final id in ids) {
                    if (!context.mounted || cancelled) break;
                    await _executeModelAction(
                      context: context,
                      model: model,
                      source: dataSource,
                      recordId: id,
                      action: action,
                      onError: (error) => failures.add(
                        '$id: ${BeakLocalizations.of(context).errorMessage(error)}',
                      ),
                      onComplete: () => changed = true,
                      prepare: (session) async {
                        if (arguments != null) return arguments;
                        arguments = await showBeakActionInput(
                          context,
                          session,
                          action,
                        );
                        cancelled = arguments == null;
                        return arguments;
                      },
                    );
                  }
                  if (!context.mounted) return;
                  if (changed) generation.value++;
                  if (failures.isNotEmpty) {
                    actionContext.reportError(
                      BeakValidationException(failures.join('\n')),
                    );
                  }
                },
              ),
      ];
      if (definition?.export case final export?) {
        availableBulkActions.add(
          BeakTableAction(
            id: 'export',
            label: export.label,
            icon: OiIcons.download,
            onRun: (ids) async {
              final query = sharedQuery?.query ?? spec;
              final selected = BeakOrFilter([
                for (final id in ids)
                  BeakFieldFilter(
                    column: model.primaryKey,
                    operator: BeakOperator.eq,
                    value: BeakValue.of(id),
                  ),
              ]);
              final result = await repository.run(
                () => export.download(
                  query: query.withFilter(selected),
                  model: model,
                  source: dataSource,
                  formatting: BeakFormatting.of(context),
                ),
              );
              if (result case BeakErr(:final error)) {
                actionContext.reportError(error);
              }
            },
          ),
        );
      }
      final configuredBulkActions = definition?.bulkActions == null
          ? availableBulkActions
          : _configureActionPresentations(
              definition!.bulkActions!,
              availableBulkActions,
            );
      final Widget table = BeakDataTable(
        rowHeightInPixels: sharedQuery?.presets
            .where((preset) => preset.key == sharedQuery.state.value.preset)
            .firstOrNull
            ?.rowHeightInPixels,
        key: ValueKey((filter.value, generation.value)),
        model: model,
        dataSource: dataSource,
        enableDelete: false,
        onViewModel: (viewModel) => tableViewModel.value = viewModel,
        initialSpec: spec,
        baseFilter: sharedQuery == null ? combined : null,
        fields: tableScreen?.fields,
        queryController: sharedQuery,
        presentations: sharedQuery == null || sharedQuery.currentColumns.isEmpty
            ? null
            : sharedQuery.currentColumns,
        showHeaderFilters: filters.isEmpty,
        onRowTap: (record) {
          final Object? id = model.primaryKeyOf(record);
          if (id != null) {
            router.go(_withReturnTo(router, BeakRoutes.show(model.table, id)));
          }
        },
        onOpenRelation: (relation, related) {
          final Object? id = related['id']?.raw;
          if (id != null) {
            router.go(BeakRoutes.show(relation.relatedTable, id));
          }
        },
        actions: _presentActions(definition, [
          rowAction(const BeakViewAction()),
          if (resource.allowsEditTo(panelAccess))
            rowAction(const BeakEditAction()),
          if (resource.allowsDeleteTo(panelAccess) && access.canDelete)
            rowAction(resource.deleteAction),
          for (final action in resource.recordActions)
            if (action.roles.contains(BeakScreenRole.list) &&
                resource.allowsActionTo(panelAccess, action))
              rowAction(action),
          if (resource.allowsCreateTo(panelAccess) &&
              access.canCreate &&
              resource.duplication != null)
            BeakTableAction(
              id: 'duplicate',
              label: BeakLocalizations.of(context).duplicate,
              icon: OiIcons.copy,
              onRun: (ids) async {
                if (ids.isEmpty) return;
                final registry =
                    beakDependencies(context).isRegistered<BeakModelRegistry>()
                    ? beakDependencies(context)<BeakModelRegistry>()
                    : BeakModelRegistry();
                if (registry.byTable(model.table) == null) {
                  registry.register(model);
                }
                final result = await repository.run(
                  () =>
                      BeakRecordDuplicator(
                        source: dataSource,
                        registry: registry,
                      ).duplicate(
                        model,
                        BeakRecord(
                          values: {
                            model.primaryKey.key: BeakValue.of(ids.single),
                          },
                        ),
                        saveId:
                            'duplicate-${DateTime.now().microsecondsSinceEpoch}',
                        spec: resource.duplication!,
                      ),
                );
                if (!context.mounted) return;
                switch (result) {
                  case BeakOk(:final value):
                    router.go(
                      BeakRoutes.create(model.table),
                      extra: value.record,
                    );
                  case BeakErr(:final error):
                    actionContext.reportError(error);
                }
              },
            ),
          if (resource.allowsEditTo(panelAccess))
            for (final action in model.behavior.actions)
              if (panelAccess.canAction(model, action))
                BeakTableAction(
                  id: BeakActionPresentation.keyOfModelAction(action),
                  label: model.actionLabelOf(action),
                  icon: OiIcons.play,
                  visibleWhen: action.isAvailable,
                  onRun: (ids) async {
                    for (final id in ids) {
                      if (!context.mounted) return;
                      await _executeModelAction(
                        context: context,
                        model: model,
                        source: dataSource,
                        recordId: id,
                        action: action,
                        onError: actionContext.reportError,
                        onComplete: () => generation.value++,
                      );
                    }
                  },
                ),
        ]),
        showStatusBar: definition?.showTableStatusBar ?? true,
        pageSizeOptions: definition?.pageSizeOptions ?? const [10, 25, 50, 100],
        bulkActions: configuredBulkActions,
        shrinkWrap:
            definition?.scrollMode == BeakListScrollMode.page ||
            (definition?.fitTableToRows ?? false),
        showBulkActionBar: !(definition?.floatingBulkActions ?? false),
        onSelectionChanged: (value) => selection.value = value,
      );

      final pageActions = <Widget>[
        if (definition?.export case final BeakListExport export)
          BeakListExportButton(
            definition: export,
            controller: sharedQuery!,
            source: dataSource,
          ),
        // More than a few become one labelled menu, so every entry keeps its
        // name instead of shrinking to an unlabelled icon.
        if (resource.globalActions.length > 3)
          BeakActionMenu(
            actions: resource.globalActions,
            actionContext: actionContext,
          )
        else
          for (final action in resource.globalActions)
            BeakActionButton(action: action, actionContext: actionContext),
        if (resource.allowsCreateTo(panelAccess) && access.canCreate)
          if (definition?.createLabel case final String label)
            OiButton.primary(
              label: label,
              icon: OiIcons.plus,
              onTap: () => router.go(
                _withReturnTo(router, BeakRoutes.create(model.table)),
              ),
            )
          else
            BeakActionButton(
              action: const BeakCreateAction(),
              actionContext: actionContext,
            ),
      ];
      if (sharedQuery != null && definition != null) {
        final overview =
            (sharedQuery.state.value.showHeader ??
                definition.headerInitiallyVisible)
            ? definition.header
            : definition.collapsedHeader;
        final pageScroll = definition.scrollMode == BeakListScrollMode.page;
        final page = OiPageLayout(
          asideLabel: BeakLocalizations.of(context).summary,
          scrollable: pageScroll,
          scrollHeaderWhenCompact: pageScroll,
          padding: EdgeInsets.fromLTRB(
            MediaQuery.sizeOf(context).width < 700 ? 16 : 32,
            8,
            MediaQuery.sizeOf(context).width < 700 ? 16 : 32,
            24,
          ),
          header: OiPageHeader(
            title: definition.title ?? resource.effectiveLabel,
            subtitle:
                definition.subtitleBuilder?.call(
                  sharedQuery.presetCounts.value,
                ) ??
                definition.subtitle,
            titleVariant: OiLabelVariant.h1,
            padding: EdgeInsets.zero,
            actionAlignment: CrossAxisAlignment.end,
            actions: pageActions,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 700;
              final tableSurface = OiCard(
                padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
                child: Column(
                  mainAxisSize:
                      compact || pageScroll || definition.fitTableToRows
                      ? MainAxisSize.min
                      : MainAxisSize.max,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: BeakListToolbar(
                        region: BeakListToolbarRegion.controls,
                        controller: sharedQuery,
                        definition: definition,
                        source: dataSource,
                        filters: filters,
                      ),
                    ),
                    if (pageScroll)
                      table
                    else if (compact)
                      // Keep a useful row viewport when wrapping filters and
                      // overview cards exceed the available page height.
                      SizedBox(
                        height: constraints.maxHeight.clamp(360.0, 560.0),
                        child: table,
                      )
                    else
                      Flexible(
                        fit: definition.fitTableToRows
                            ? FlexFit.loose
                            : FlexFit.tight,
                        child: table,
                      ),
                  ],
                ),
              );
              final body = Column(
                mainAxisSize: compact || pageScroll
                    ? MainAxisSize.min
                    : MainAxisSize.max,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BeakListToolbar(
                    region: BeakListToolbarRegion.presets,
                    controller: sharedQuery,
                    definition: definition,
                    source: dataSource,
                    filters: filters,
                    headerVisible:
                        sharedQuery.state.value.showHeader ??
                        definition.headerInitiallyVisible,
                    onHeaderVisibleChanged: sharedQuery.setHeaderVisible,
                  ),
                  if (overview != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 24),
                      child: BeakBlockHost(block: overview),
                    ),
                  if (compact || pageScroll)
                    tableSurface
                  else
                    Flexible(
                      fit: definition.fitTableToRows
                          ? FlexFit.loose
                          : FlexFit.tight,
                      child: tableSurface,
                    ),
                ],
              );
              return compact && !pageScroll
                  ? SingleChildScrollView(child: body)
                  : body;
            },
          ),
        );
        if (!definition.floatingBulkActions) return page;
        return Stack(
          fit: StackFit.expand,
          children: [
            page,
            if (selection.value case final BeakTableSelection selected)
              if (selected.ids.isNotEmpty)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 32,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: _FloatingSelectionBar(
                      recordNoun:
                          definition.recordNoun ?? resource.model.pluralLabel,
                      actions: configuredBulkActions,
                      selection: selected,
                    ),
                  ),
                ),
          ],
        );
      }
      return BeakPageScaffold(
        resource: resource,
        variant: OiResourcePageVariant.list,
        actions: pageActions,
        filters: sharedQuery != null
            ? null
            : switch (filters) {
                [] => null,
                final List<BeakFilterDef> active => BeakFilterBar(
                  filters: active,
                  dataSource: dataSource,
                  onChanged: (combined) => filter.value = combined,
                ),
              },
        child: sharedQuery != null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (definition!.header case final BeakBlock header)
                    BeakBlockHost(block: header),
                  BeakListToolbar(
                    controller: sharedQuery,
                    definition: definition,
                    source: dataSource,
                    filters: filters,
                  ),
                  Expanded(child: table),
                ],
              )
            : table,
      );
    }

    return sharedQuery == null
        ? content()
        : BeakQueryScope(
            controller: sharedQuery,
            persistInUrl: definition!.persistQueryInUrl,
            child: SignalBuilder(builder: (_) => content()),
          );
  }
}

/// The generated show page: the record rendered read-only, with edit and
/// delete actions.
///
/// A resource that configures a read screen gets that screen's layout;
/// otherwise the page is a read-mode [BeakConfiguredForm] over the layout the
/// model implies (see [beakDefaultShowLayout]), whose to-many relationships
/// arrive in the same query as the record.
class BeakResourceShowPage extends HookWidget {
  /// Creates the show page for [recordId] of [resource].
  const BeakResourceShowPage({
    required this.resource,
    required this.dataSource,
    required this.recordId,
    super.key,
  });

  /// The resource this page shows a record of.
  final BeakResource resource;

  /// The source the record loads from.
  final BeakDataSource dataSource;

  /// Primary key of the record on display.
  final Object recordId;

  @override
  Widget build(BuildContext context) {
    final panelAccess = BeakPanelAccess.of(context);
    final screen = resource.screenFor(BeakScreenRole.read);
    final registry = beakDependencies(context).isRegistered<BeakModelRegistry>()
        ? beakDependencies(context)<BeakModelRegistry>()
        : null;
    final layout = useMemoized(
      () => screen is BeakFormScreen
          ? null
          : beakDefaultShowLayout(resource.model, registry: registry),
      [screen, resource.model, registry],
    );
    final dataRevision = useBeakDataRevision(
      dataSource,
      table: resource.model.table,
    );
    if (screen is BeakFormScreen) {
      return _formScaffold(
        form: screen,
        resource: resource,
        variant: OiResourcePageVariant.show,
        child: BeakConfiguredForm(
          frameBuilder: _pageFrame(
            screen,
            resource,
            OiResourcePageVariant.show,
          ),
          onClose: () => context.go(
            BeakBackButton.destination(
              GoRouterState.of(context).uri,
              resource.route,
            ),
          ),
          filePicker: resource.filePicker,
          uploader: resource.uploader,
          registry: registry,
          model: resource.model,
          dataSource: dataSource,
          recordId: recordId,
          mode: BeakFormMode.read,
          canEdit: resource.allowsEditTo(panelAccess),
          submitAction: screen.submitAction,
          submitLabel: screen.submitLabel,
          submitIcon: screen.submitIcon,
          outlinedCancel: screen.outlinedCancel,
          showActionsWhileEditing: screen.showActionsWhileEditing,
          editLabel: screen.editLabel,
          prominentEdit: screen.prominentEdit,
          compactActions: screen.compactActions,
          showChangeBar: screen.showChangeBar,
          header: screen.header,
          recordHeader: screen.recordHeader,
          aside:
              screen.aside ??
              (screen.showMetadataAside
                  ? beakMetadataAside(context, resource.model)
                  : null),
          asideWidthInPixels: screen.asideWidthInPixels,
          asideFraction: screen.asideFraction,
          asideFooter: screen.asideFooter,
          footer: screen.footer,
          navigation: screen.navigation,
          navigationDescription: screen.navigationDescription,
          layout: screen.layout,
          steps: screen.steps,
          drafts: screen.drafts,
          reviewBeforeSave: screen.reviewBeforeSave,
          showInspector: screen.showInspector,
        ),
      );
    }
    return BeakConfiguredForm(
      // A change to the table remounts the form so the page reloads the record.
      key: ValueKey((recordId, dataRevision)),
      frameBuilder: _defaultShowFrame(resource, recordId),
      filePicker: resource.filePicker,
      uploader: resource.uploader,
      registry: registry,
      model: resource.model,
      dataSource: dataSource,
      recordId: recordId,
      mode: BeakFormMode.read,
      canEdit: false,
      layout: layout,
    );
  }
}

/// The show page chrome of a resource without a read screen: the resource's
/// Edit and Delete actions and record actions above the read-only form.
Widget Function(BuildContext, BeakFormSession, BeakFormMode, Widget, Widget)
_defaultShowFrame(BeakResource resource, Object recordId) =>
    (context, session, _, _, child) {
      final panelAccess = BeakPanelAccess.of(context);
      final BeakModel model = resource.model;
      final BeakRecord loaded = session.root.snapshot;
      final actionContext = BeakActionContext(
        buildContext: context,
        model: model,
        dataSource: session.repository.dataSource,
        router: GoRouter.of(context),
        refresh: session.load,
        onError: resource.onActionError,
        canExecute: (action) => resource.allowsActionTo(panelAccess, action),
      );
      return BeakPageScaffold(
        resource: resource,
        variant: OiResourcePageVariant.show,
        surface: false,
        title: '${resource.effectiveLabel} $recordId',
        actions: [
          if (resource.allowsEditTo(panelAccess) &&
              (model.behavior.editableWhen?.call(loaded) ?? true))
            BeakActionButton(
              action: const BeakEditAction(),
              actionContext: actionContext,
              record: loaded,
            ),
          if (resource.allowsDeleteTo(panelAccess) &&
              session.root.capabilities.canDelete &&
              (model.behavior.deletableWhen?.call(loaded) ?? true))
            BeakActionButton(
              action: resource.deleteAction,
              actionContext: actionContext,
              record: loaded,
            ),
          if (resource.allowsEditTo(panelAccess))
            for (final action in model.behavior.actions)
              if (action.isAvailable(loaded) &&
                  panelAccess.canAction(model, action))
                _ModelActionButton(
                  action: action,
                  onRun: () => _executeModelAction(
                    context: context,
                    model: model,
                    source: session.repository.dataSource,
                    recordId: recordId,
                    action: action,
                    onError: actionContext.reportError,
                    onComplete: session.load,
                  ),
                ),
          for (final action in resource.recordActions)
            if (action.roles.contains(BeakScreenRole.read) &&
                resource.allowsActionTo(panelAccess, action))
              BeakActionButton(
                action: action,
                actionContext: actionContext,
                record: loaded,
              ),
        ],
        child: child,
      );
    };

/// The generated create page: a [BeakConfiguredForm] in create mode that
/// navigates back to the list after saving.
class BeakResourceCreatePage extends HookWidget {
  /// Creates the create page for [resource].
  const BeakResourceCreatePage({
    required this.resource,
    required this.dataSource,
    super.key,
  });

  /// The resource this page creates records of.
  final BeakResource resource;

  /// The source the form submits through.
  final BeakDataSource dataSource;

  @override
  Widget build(BuildContext context) {
    final GoRouter router = GoRouter.of(context);
    // Read once: `GoRouterState.of` spins forever from a page that is leaving
    // (go_router 18.1.1 and later), and this page is rebuilt while its exit
    // confirmation is open.
    final Object? extra = useMemoized(() => GoRouterState.of(context).extra);
    final screen = resource.screenFor(BeakScreenRole.create);
    final form = screen is BeakFormScreen ? screen : null;
    return _formScaffold(
      form: form,
      resource: resource,
      variant: OiResourcePageVariant.create,
      title: BeakLocalizations.of(context).createTitle(resource.effectiveLabel),
      child: BeakConfiguredForm(
        frameBuilder: _pageFrame(form, resource, OiResourcePageVariant.create),
        onClose: () => router.go(
          BeakBackButton.destination(
            GoRouterState.of(context).uri,
            resource.route,
          ),
        ),
        filePicker: resource.filePicker,
        uploader: resource.uploader,
        registry: beakDependencies(context).isRegistered<BeakModelRegistry>()
            ? beakDependencies(context)<BeakModelRegistry>()
            : null,
        model: resource.model.createModel ?? resource.model,
        dataSource: dataSource,
        mode: BeakFormMode.create,
        initialValues: switch (extra) {
          final BeakRecord record => record,
          _ => null,
        },
        submitAction: form?.submitAction,
        submitLabel: form?.submitLabel,
        submitIcon: form?.submitIcon,
        outlinedCancel: form?.outlinedCancel ?? false,
        showActionsWhileEditing: form?.showActionsWhileEditing ?? true,
        editLabel: form?.editLabel,
        prominentEdit: form?.prominentEdit ?? false,
        compactActions: form?.compactActions ?? false,
        showChangeBar: form?.showChangeBar ?? false,
        header: form?.header,
        recordHeader: form?.recordHeader,
        aside:
            form?.aside ??
            ((form?.showMetadataAside ?? true)
                ? beakMetadataAside(context, resource.model)
                : null),
        asideWidthInPixels: form?.asideWidthInPixels ?? 360,
        asideFraction: form?.asideFraction,
        asideFooter: form?.asideFooter,
        footer: form?.footer,
        navigation: form?.navigation ?? BeakWizardNavigation.inline,
        navigationDescription: form?.navigationDescription,
        layout: form?.layout,
        steps: form?.steps ?? const [],
        drafts: form?.drafts,
        reviewBeforeSave: form?.reviewBeforeSave ?? false,
        showInspector: form?.showInspector ?? false,
        valueMode: _valueModeOf(resource.model),
        onSaved: (_) => router.go(
          BeakBackButton.destination(
            GoRouterState.of(context).uri,
            resource.route,
          ),
        ),
      ),
    );
  }
}

/// The generated edit page: a [BeakConfiguredForm] prefilled from `getOne` that
/// navigates to the record's show page after saving.
class BeakResourceEditPage extends HookWidget {
  /// Creates the edit page for [recordId] of [resource].
  const BeakResourceEditPage({
    required this.resource,
    required this.dataSource,
    required this.recordId,
    super.key,
  });

  /// The resource this page edits a record of.
  final BeakResource resource;

  /// The source the form loads and submits through.
  final BeakDataSource dataSource;

  /// Primary key of the record under edit.
  final Object recordId;

  @override
  Widget build(BuildContext context) {
    final GoRouter router = GoRouter.of(context);
    final editSource = switch (dataSource) {
      final BeakEditDataSource source => source,
      _ => null,
    };
    final editLoader = useMemoized(
      () => resource.model.editModel != null && editSource != null
          ? (Object id) => editSource.loadEditValues(resource.model.table, id)
          : null,
      [resource.model, editSource],
    );
    final screen = resource.screenFor(BeakScreenRole.edit);
    final form = screen is BeakFormScreen ? screen : null;
    return _formScaffold(
      form: form,
      resource: resource,
      variant: OiResourcePageVariant.edit,
      child: BeakConfiguredForm(
        frameBuilder: _pageFrame(form, resource, OiResourcePageVariant.edit),
        onClose: () => router.go(
          BeakBackButton.destination(
            GoRouterState.of(context).uri,
            resource.route,
          ),
        ),
        filePicker: resource.filePicker,
        uploader: resource.uploader,
        registry: beakDependencies(context).isRegistered<BeakModelRegistry>()
            ? beakDependencies(context)<BeakModelRegistry>()
            : null,
        model: resource.model.editModel ?? resource.model,
        dataSource: dataSource,
        recordId: recordId,
        mode: BeakFormMode.edit,
        submitAction: form?.submitAction,
        submitLabel: form?.submitLabel,
        submitIcon: form?.submitIcon,
        outlinedCancel: form?.outlinedCancel ?? false,
        showActionsWhileEditing: form?.showActionsWhileEditing ?? true,
        editLabel: form?.editLabel,
        prominentEdit: form?.prominentEdit ?? false,
        compactActions: form?.compactActions ?? false,
        showChangeBar: form?.showChangeBar ?? false,
        header: form?.header,
        recordHeader: form?.recordHeader,
        aside:
            form?.aside ??
            ((form?.showMetadataAside ?? true)
                ? beakMetadataAside(context, resource.model)
                : null),
        asideWidthInPixels: form?.asideWidthInPixels ?? 360,
        asideFraction: form?.asideFraction,
        asideFooter: form?.asideFooter,
        footer: form?.footer,
        navigation: form?.navigation ?? BeakWizardNavigation.inline,
        navigationDescription: form?.navigationDescription,
        layout: form?.layout,
        steps: form?.steps ?? const [],
        drafts: form?.drafts,
        reviewBeforeSave: form?.reviewBeforeSave ?? false,
        showInspector: form?.showInspector ?? false,
        valueMode: _valueModeOf(resource.model),
        editValues: editLoader,
        onSaved: (_) => router.go(
          BeakBackButton.keep(
            router.routeInformationProvider.value.uri,
            BeakRoutes.show(resource.model.table, recordId),
          ),
        ),
      ),
    );
  }
}

/// Command models submit every field; a plain model submits what is populated.
BeakFormValueMode _valueModeOf(BeakModel model) =>
    model.createModel != null || model.editModel != null
    ? BeakFormValueMode.complete
    : BeakFormValueMode.populated;

/// Reuses the form transaction for commands from any generated record surface.
Future<void> _executeModelAction({
  required BuildContext context,
  required BeakModel model,
  required BeakDataSource source,
  required Object recordId,
  required BeakModelAction action,
  required void Function(BeakException) onError,
  required VoidCallback onComplete,
  Future<BeakRecord?> Function(BeakFormSession)? prepare,
}) async {
  final dependencies = beakDependencies(context);
  final config = dependencies<BeakPanelConfig>();
  final auth =
      config.auth?.adapter ??
      (dependencies.isRegistered<BeakSessionStore>()
          ? dependencies<BeakSessionStore>()
          : null);
  final principal = switch (auth?.state.value) {
    BeakAuthAuthenticated(:final identity) => identity.id,
    _ => null,
  };
  final outcome = await dependencies<BeakModelActionRunner>().execute(
    model: model,
    source: source,
    recordId: recordId,
    action: action,
    principal: principal,
    registry: dependencies.isRegistered<BeakModelRegistry>()
        ? dependencies<BeakModelRegistry>()
        : null,
    prepare: (session) async {
      if (!context.mounted) return null;
      final arguments =
          await (prepare?.call(session) ??
              showBeakActionInput(context, session, action));
      final currentPrincipal = switch (auth?.state.value) {
        BeakAuthAuthenticated(:final identity) => identity.id,
        _ => null,
      };
      return context.mounted && currentPrincipal == principal
          ? arguments
          : null;
    },
  );
  if (!context.mounted) return;
  if (outcome.complete) {
    onComplete();
  } else if (outcome.error case final BeakException error) {
    onError(error);
  }
}

final class _ModelActionButton extends HookWidget {
  const _ModelActionButton({required this.action, required this.onRun});

  final BeakModelAction action;
  final Future<void> Function() onRun;

  @override
  Widget build(BuildContext context) {
    final pending = useState(false);
    return OiButton.secondary(
      label: action.label,
      onTap: pending.value
          ? null
          : () async {
              pending.value = true;
              try {
                await onRun();
              } finally {
                if (context.mounted) pending.value = false;
              }
            },
    );
  }
}

Widget _formScaffold({
  required BeakFormScreen? form,
  required BeakResource resource,
  required OiResourcePageVariant variant,
  required Widget child,
  String? title,
}) => form?.fullScreen == true || (form?.steps.isEmpty ?? true)
    ? child
    : BeakPageScaffold(
        resource: resource,
        variant: variant,
        title: title,
        surface: false,
        showBack: form?.showBack ?? true,
        padding: form?.pagePadding,
        gapInPixels: form?.pageGapInPixels,
        child: child,
      );

Widget Function(BuildContext, BeakFormSession, BeakFormMode, Widget, Widget)?
_pageFrame(
  BeakFormScreen? form,
  BeakResource resource,
  OiResourcePageVariant variant,
) {
  if (form?.fullScreen == true || (form?.steps.isNotEmpty ?? false)) {
    return null;
  }
  return (context, session, mode, actions, child) {
    final panelAccess = BeakPanelAccess.of(context);
    return BeakPageScaffold(
      resource: resource,
      variant: variant,
      surface: false,
      showBack: form?.showBack ?? true,
      padding: form?.pagePadding,
      gapInPixels: form?.pageGapInPixels,
      title: variant == OiResourcePageVariant.create
          ? BeakLocalizations.of(context).createTitle(resource.effectiveLabel)
          : session.root.snapshot[resource.model.displayColumnKey]?.raw
                    ?.toString() ??
                resource.effectiveLabel,
      actions: [
        if (session.recordId != null)
          for (final action in resource.recordActions)
            if (resource.allowsActionTo(panelAccess, action) &&
                action.roles.contains(switch (mode) {
                  BeakFormMode.read => BeakScreenRole.read,
                  BeakFormMode.create => BeakScreenRole.create,
                  BeakFormMode.edit => BeakScreenRole.edit,
                }))
              BeakActionButton(
                action: action,
                record: session.root.snapshot,
                actionContext: BeakActionContext(
                  buildContext: context,
                  model: resource.model,
                  dataSource: session.repository.dataSource,
                  router: GoRouter.of(context),
                  refresh: session.load,
                  onError: resource.onActionError,
                  canExecute: (action) =>
                      resource.allowsActionTo(panelAccess, action),
                ),
              ),
        actions,
      ],
      heading: form?.recordHeader == null
          ? null
          : BeakRecordTemplateView(
              template: form!.recordHeader!,
              draft: session.root,
              titleVariant: OiLabelVariant.h1,
              subtitleVariant: OiLabelVariant.body,
              inlineBadges: true,
              inlineSubtitle: true,
              titleTrailing:
                  mode == BeakFormMode.edit && form.editingLabel != null
                  ? OiBadge.soft(
                      label: form.editingLabel!,
                      icon: OiIcons.pencil,
                      color: OiBadgeColor.neutral,
                    )
                  : null,
            ),
      child: child,
    );
  };
}

List<BeakTableAction> _presentActions(
  BeakListDefinition? definition,
  List<BeakTableAction> available,
) {
  if (definition == null) return available;
  final presentations =
      definition.rowActions ??
      [for (final action in available) BeakActionPresentation(key: action.id)];
  return [
    ..._configureActionPresentations(presentations, available),
    for (final action in available)
      if (!presentations.any((presentation) => presentation.key == action.id))
        BeakTableAction(
          id: action.id,
          label: action.label,
          semanticLabel: action.semanticLabel,
          placement: BeakActionPlacement.column,
          icon: action.icon,
          destructive: action.destructive,
          visibleWhen: action.visibleWhen,
          onRun: action.onRun,
        ),
  ];
}

List<BeakTableAction> _configureActionPresentations(
  List<BeakActionPresentation> presentations,
  List<BeakTableAction> available,
) => [
  for (final presentation in presentations)
    for (final action in available.where(
      (action) => action.id == presentation.key,
    ))
      BeakTableAction(
        id: action.id,
        label: presentation.label ?? action.label,
        labelValue: presentation.labelValue ?? action.labelValue,
        selectionLabel: presentation.selectionLabel ?? action.selectionLabel,
        semanticLabel: action.semanticLabel ?? action.label,
        placement: presentation.placement,
        icon: presentation.icon ?? action.icon,
        destructive: presentation.destructive ?? action.destructive,
        group: presentation.group ?? action.group,
        visibleWhen: action.visibleWhen,
        onRun: action.onRun,
      ),
];

String _withReturnTo(GoRouter router, String destination) =>
    BeakBackButton.carry(
      router.routeInformationProvider.value.uri,
      destination,
    );

/// Adapts the same authorized commands to the shared floating selection surface.
class _FloatingSelectionBar extends HookWidget {
  const _FloatingSelectionBar({
    required this.actions,
    required this.selection,
    required this.recordNoun,
  });
  final String recordNoun;
  final List<BeakTableAction> actions;
  final BeakTableSelection selection;
  @override
  Widget build(BuildContext context) {
    final pending = useState<String?>(null);
    return OiBulkBar(
      selectedCount: selection.ids.length,
      totalCount: selection.total,
      label: recordNoun,
      compact: true,
      inverse: true,
      showSelectAll: false,
      onDismiss: pending.value == null ? selection.clear : null,
      labels: OiBulkBarLabels(
        selectionCount: (count, _, _) => '$count $recordNoun selected',
      ),
      actions: [
        for (final action in actions)
          OiBulkAction(
            label:
                action.selectionLabel?.call(selection.ids.length) ??
                action.label,
            icon: action.icon ?? OiIcons.play,
            variant: action.destructive
                ? OiBulkActionVariant.destructive
                : OiBulkActionVariant.ghost,
            loading: pending.value == action.id,
            onTap: () async {
              if (pending.value != null) return;
              pending.value = action.id;
              try {
                await action.onRun([...selection.ids]);
              } finally {
                if (context.mounted) pending.value = null;
              }
            },
          ),
      ],
    );
  }
}
