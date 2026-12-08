import 'dart:async';
import 'dart:math' as math;

import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:obers_ui/obers_ui.dart';
import 'package:obers_ui_autoforms/obers_ui_autoforms.dart';
import 'package:signals/signals_flutter.dart';

import '../common/beak_color_theme.dart';
import '../common/beak_link_opener.dart';
import '../data/beak_data_changes.dart';
import '../di/beak_locator.dart';
import '../formatting/beak_formatting.dart';
import '../localization/beak_localizations.dart';
import '../overlays/beak_overlays.dart';
import '../panel/beak_panel_config.dart';
import '../panel/beak_resource_screen.dart';
import '../panel/beak_shell_page_scope.dart';
import '../presentation/beak_record_template.dart';
import '../presentation/beak_record_timeline.dart';
import '../table/beak_cell_renderer.dart';
import 'beak_attribute_input.dart';
import 'beak_currency_field.dart';
import 'beak_draft_review.dart';
import 'beak_field_widget_mapper.dart';
import 'beak_form_controller.dart';
import 'beak_form_drafts.dart';
import 'beak_form_layout.dart';
import 'beak_form_session.dart';
import 'beak_gallery.dart';
import 'beak_input_presentation.dart';
import 'beak_object_view.dart';
import 'beak_stored_image.dart';
import 'beak_upload_field.dart';
import 'beak_value_input.dart';

part 'configured/catalog_picker.dart';
part 'configured/change_bar.dart';
part 'configured/commands.dart';
part 'configured/containers.dart';
part 'configured/dialogs.dart';
part 'configured/displays.dart';
part 'configured/error_anchors.dart';
part 'configured/form_body.dart';
part 'configured/form_controls.dart';
part 'configured/form_flow.dart';
part 'configured/form_frame.dart';
part 'configured/node_view.dart';
part 'configured/relation_inputs.dart';
part 'configured/relation_tables.dart';
part 'configured/scalar_input.dart';

/// A form/detail/wizard host with automatic loading, state, validation and saves.
///
/// The form owns one session for the model, data source, layout or steps, regions
/// and record it is given. Pass the same [layout] and [steps] objects on every
/// build (a constant, a field, or built once with `useMemoized`): a new instance,
/// even one equal in content, starts a new session and drops what was typed.
class BeakConfiguredForm extends HookWidget {
  /// Renders one configured form, detail view or wizard.
  const BeakConfiguredForm({
    required this.model,
    required this.dataSource,
    this.layout,
    this.steps = const [],
    this.recordId,
    this.initialValues,
    this.mode = BeakFormMode.edit,
    this.registry,
    this.onSaved,
    this.onClose,
    this.frameBuilder,
    this.recordHeader,
    this.editValues,
    this.valueMode = BeakFormValueMode.populated,
    this.onSession,
    this.uploader,
    this.filePicker,
    this.canEdit = true,
    this.drafts,
    this.reviewBeforeSave = false,
    this.showInspector = false,
    this.header,
    this.aside,
    this.asideFooter,
    this.asideWidthInPixels = 360,
    this.asideFraction,
    this.footer,
    this.navigation = BeakWizardNavigation.inline,
    this.navigationDescription,
    this.submitAction,
    this.submitLabel,
    this.submitIcon,
    this.outlinedCancel = false,
    this.showActionsWhileEditing = true,
    this.editLabel,
    this.prominentEdit = false,
    this.compactActions = false,
    this.showChangeBar = false,
    super.key,
  });

  /// Typed page identity whose dependencies load through this same session.
  /// The enclosing page frame owns its placement.
  final BeakRecordTemplate? recordHeader;

  /// Optional nonwizard frame, using this session's existing controls and body.
  /// The current mode follows in-place Edit/Cancel transitions. The child
  /// retains configured regions; actions must be placed exactly once.
  final Widget Function(
    BuildContext context,
    BeakFormSession session,
    BeakFormMode mode,
    Widget actions,
    Widget child,
  )?
  frameBuilder;

  /// Model command executed by the final primary action, or ordinary save.
  final BeakModelAction? submitAction;

  /// Optional primary button label.
  final String? submitLabel;

  /// Optional icon for the primary submission control, a wizard's Finish
  /// included.
  final IconData? submitIcon;

  /// Draws an outline around the Cancel control of an existing record or of a
  /// wizard's first step.
  final bool outlinedCancel;

  /// Whether model commands remain available in an existing-record edit.
  final bool showActionsWhileEditing;

  /// Supporting guidance below the rail wizard's desktop navigation.
  final String? navigationDescription;

  /// Label and visual emphasis of the read view's Edit control.
  final String? editLabel;

  /// Promotes the read view Edit control to the primary visual action.
  final bool prominentEdit;

  /// Moves secondary commands into a named icon menu after the primary action.
  final bool compactActions;

  /// Pins a draft change count, validation feedback and save/discard controls.
  final bool showChangeBar;

  /// Declarative regions rendered against the same automatic draft.
  final BeakFormNode? header, aside, footer;

  /// Supporting content pinned below the aside's independent scroll region.
  final BeakFormNode? asideFooter;

  /// Width of the supporting column before it collapses into a sheet.
  final double asideWidthInPixels;

  /// Optional share of desktop content width after the gap; compact sheets use
  /// [asideWidthInPixels]. For example, one third yields a two-to-one page layout.
  final double? asideFraction;

  /// Controlled step navigation presentation.
  final BeakWizardNavigation navigation;

  /// Optional scoped storage for resuming unfinished forms.
  final BeakFormDrafts? drafts;

  /// Requires reviewing the proposed graph changes before submission.
  final bool reviewBeforeSave;

  /// Shows configuration diagnostics intended for development environments.
  final bool showInspector;

  /// Upload transport; defaults to the data source when supported.
  final BeakUploadClient? uploader;

  /// Optional platform file picker for upload inputs.
  final BeakFilePicker? filePicker;

  /// Whether the read view offers an Edit action.
  final bool canEdit;

  /// Model metadata defining fields, rules and relationships.
  final BeakModel model;

  /// Transport used automatically for loading, searching and saving.
  final BeakDataSource dataSource;

  /// Reusable layout declaring the visible inputs and sections.
  final BeakFormLayout? layout;

  /// Ordered wizard steps; empty for a single-page form.
  final List<BeakWizardStep> steps;

  /// Existing record identity to load, or null when creating.
  final Object? recordId;

  /// Initial graph for creation, including a configured record duplication.
  final BeakRecord? initialValues;

  /// Initial presentation mode of this form.
  final BeakFormMode mode;

  /// Model registry used to resolve related drafts and save operations.
  final BeakModelRegistry? registry;

  /// Called only after every operation in the graph has been confirmed applied.
  final void Function(BeakRecord record)? onSaved;

  /// Resource navigation invoked after the ordinary unsaved-change guard.
  final VoidCallback? onClose;

  /// Optional source-specific edit command loader.
  final Future<BeakRecord> Function(Object id)? editValues;

  /// Whether submitted scalar commands contain populated, changed or all fields.
  final BeakFormValueMode valueMode;

  /// Optional escape hatch exposing the mounted automatic form session.
  final void Function(BeakFormSession session)? onSession;

  /// The root tabs shared by the page navigation and the form body, if any.
  BeakTabs? get _sharedTabs => switch (layout?.children) {
    [final BeakTabs tabs] when tabs.acrossRegions => tabs,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final session = _useSession(context);
    final errorAnchors = useMemoized(_FormErrorRegistry.new, [session]);
    final completedSteps = useState(<int>{});
    final sharedTabs = _sharedTabs;
    final sharedTabIndex = useState(sharedTabs?.initialIndex ?? 0);
    final displayMode = useState(mode);
    _usePublishedRecord(context, session);
    return SignalBuilder(
      key: ObjectKey(session),
      builder: (context) {
        session.revision.value;
        if (session.loading.value) return const _FormLoading();
        if (!session.initialized) return _FormLoadFailed(session: session);
        return _LoadedForm(
          flow: _FormFlow(
            context: context,
            form: this,
            session: session,
            displayMode: displayMode,
            completedSteps: completedSteps,
            errorAnchors: errorAnchors,
            sharedTabs: sharedTabs,
            sharedTabIndex: sharedTabIndex,
          ),
        );
      },
    );
  }

  /// Creates, loads and disposes this form's session, rebuilding it when any
  /// input that defines the graph changes.
  BeakFormSession _useSession(BuildContext context) {
    final dependencies = beakDependencies(context);
    final panel = dependencies.isRegistered<BeakPanelConfig>()
        ? dependencies<BeakPanelConfig>()
        : null;
    final relatedLayouts = useMemoized(
      () => <String, BeakFormLayout>{
        for (final resource in panel?.resources ?? const <BeakResource>[])
          if (resource.screenFor(BeakScreenRole.create)
              case final BeakFormScreen screen)
            if (screen.layout != null || screen.steps.isNotEmpty)
              resource.model.table:
                  screen.layout ?? BeakFormLayout(children: screen.steps),
      },
      [panel],
    );
    // The session outlives a locale change, so its messages read the strings
    // of the latest build.
    final strings = useRef(BeakLocalizations.of(context))
      ..value = BeakLocalizations.of(context);
    final session = useMemoized(
      () => BeakFormSession(
        validateRule: (rule, value) => strings.value.validate(rule, value),
        strings: () => strings.value,
        model: model,
        dataSource: dataSource,
        layout: layout,
        steps: steps,
        regions: [
          ?header,
          ?aside,
          ?asideFooter,
          ?footer,
          if (recordHeader case final BeakRecordTemplate template)
            BeakFormTemplate(template: template),
        ],
        recordId: recordId,
        initialValues: initialValues,
        relatedLayouts: relatedLayouts,
        registry: registry,
        valueMode: valueMode,
        editValues: editValues,
        uploader: uploader,
        filePicker: filePicker,
        drafts: drafts,
      ),
      [
        model,
        dataSource,
        layout,
        steps,
        header,
        aside,
        asideFooter,
        footer,
        recordId,
        recordHeader,
        initialValues,
        relatedLayouts,
        registry,
        valueMode,
        editValues,
        uploader,
        filePicker,
        drafts,
      ],
    );
    final router = GoRouter.maybeOf(context);
    useEffect(() {
      session.load();
      onSession?.call(session);
      if (router != null) {
        _mountedForms.putIfAbsent(router, () => {}).add(session);
      }
      return () {
        _mountedForms[router]?.remove(session);
        if (_mountedForms[router]?.isEmpty ?? false) {
          _mountedForms.remove(router);
        }
        session.dispose();
      };
    }, [session, router]);
    return session;
  }

  /// Names the page in the shell after the record, once it has loaded and
  /// again after each save.
  void _usePublishedRecord(BuildContext context, BeakFormSession session) {
    final savedRevision = useBeakDataRevision(dataSource, table: model.table);
    useEffect(() {
      final id = recordId?.toString();
      if (id == null) return null;
      var active = true;
      final stop = effect(() {
        if (session.loading.value) return;
        // After the frame: the shell is an ancestor and must not be marked
        // dirty while this form builds, and a save has settled by then.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final record = session.root.initialRecord;
          if (!active ||
              !context.mounted ||
              model.primaryKeyOf(record)?.toString() != id) {
            return;
          }
          BeakShellPageScope.publishRecord(
            context,
            table: model.table,
            id: id,
            record: record,
          );
        });
      });
      return () {
        active = false;
        stop();
      };
    }, [session, recordId, savedRevision]);
  }
}
