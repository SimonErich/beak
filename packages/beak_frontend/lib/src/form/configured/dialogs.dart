part of '../beak_configured_form.dart';

Future<bool?> _editModal(
  BuildContext context,
  BeakDraftRecord draft,
  BeakFormLayout layout, {
  required String title,
  String? description,
}) => showOiDialog<bool>(
  context,
  builder: (context, close) => OiDialog.form(
    label: title,
    title: title,
    content: SignalBuilder(
      builder: (context) {
        draft.session.revision.value;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (description != null) ...[
              OiLabel.body(description),
              const SizedBox(height: 16),
            ],
            _FormNodeView(node: layout, draft: draft, readOnly: false),
          ],
        );
      },
    ),
    actions: [
      OiButton.ghost(
        label: BeakLocalizations.of(context).cancel,
        onTap: () => close(false),
      ),
      OiButton.primary(
        label: BeakLocalizations.of(context).apply,
        onTap: () async {
          if (await draft.validate()) close(true);
        },
      ),
    ],
    onClose: () => close(false),
  ),
);

// Mounted forms are scoped to their router and removed on unmount. This registry
// contains no persistence store and never mixes independent panel navigators.
final Map<GoRouter, Set<BeakFormSession>> _mountedForms = {};

/// Confirms abandoning an active draft when a resource route is replaced.
Future<bool> beakConfirmFormExit(
  BuildContext context, {
  BeakFormSession? session,
}) async {
  final sessions = <BeakFormSession>{
    ...?_mountedForms[GoRouter.maybeOf(context)],
    ?session,
  }.where((session) => !session.canLeave).toList();
  if (sessions.isEmpty) return true;
  final strings = BeakLocalizations.of(context);
  if (sessions.any((session) => session.submitting.value)) {
    await showOiDialog<void>(
      context,
      builder: (context, close) => OiDialog.standard(
        label: strings.formSaveInProgress,
        title: strings.formSaveInProgress,
        content: OiLabel.body(strings.formWaitForSave),
        actions: [
          OiButton.primary(label: strings.formStay, onTap: () => close(null)),
        ],
        onClose: () => close(null),
      ),
    );
    return false;
  }
  var stored = true;
  for (final session in sessions) {
    final persisted = session.drafts != null && await session.persistDraft();
    stored = stored && persisted;
  }
  if (!context.mounted) return false;
  final partial = sessions.any((session) => session.saveResult.value != null);
  final unknown = sessions.any((session) => session.hasUnknown);
  final accepted = await showOiDialog<bool>(
    context,
    builder: (context, close) => OiDialog.confirm(
      label: strings.formUnsavedChangesLabel,
      title: strings.formLeaveQuestion,
      content: OiLabel.body(
        unknown
            ? strings.formLeaveUnknown
            : partial
            ? strings.formLeavePartial
            : stored
            ? strings.formLeaveStored
            : strings.formLeaveDiscard,
      ),
      actions: [
        OiButton.secondary(label: strings.formStay, onTap: () => close(false)),
        OiButton.destructive(
          label: unknown || stored
              ? strings.formLeave
              : strings.formDiscardChanges,
          onTap: () => close(true),
        ),
      ],
      onClose: () => close(false),
    ),
  );
  if (accepted == true) {
    for (final session in sessions) {
      session.allowExit();
    }
  }
  return accepted == true;
}

/// Opens a graph-change review without persisting anything.
Future<bool?> showBeakFormReview(
  BuildContext context,
  BeakFormSession session,
) => showOiDialog<bool>(
  context,
  builder: (context, close) => OiDialog.standard(
    label: BeakLocalizations.of(context).formReviewChanges,
    title: BeakLocalizations.of(context).formReviewChanges,
    content: SingleChildScrollView(
      child: OiColumn(
        breakpoint: context.breakpoint,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        gap: const OiResponsive<double>(12),
        children: [
          if (session.reviewChanges.isEmpty)
            OiLabel.body(BeakLocalizations.of(context).formNoChanges),
          for (final change in session.reviewChanges)
            OiColumn(
              breakpoint: context.breakpoint,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OiLabel.bodyStrong(
                  '${change.label}: ${_changeKindLabel(BeakLocalizations.of(context), change.kind)}',
                ),
                if (change.kind == BeakDraftChangeKind.update)
                  OiLabel.body(
                    '${_reviewValue(context, change.column, change.before)} → ${_reviewValue(context, change.column, change.after)}',
                  ),
              ],
            ),
        ],
      ),
    ),
    actions: [
      OiButton.ghost(
        label: BeakLocalizations.of(context).back,
        onTap: () => close(false),
      ),
      OiButton.primary(
        label: BeakLocalizations.of(context).formContinue,
        onTap: () => close(true),
      ),
    ],
    onClose: () => close(false),
  ),
);

/// Opens development diagnostics without displaying draft field values.
Future<void> showBeakFormInspector(
  BuildContext context,
  BeakFormSession session,
) => showOiDialog<void>(
  context,
  builder: (context, close) => OiDialog.standard(
    label: BeakLocalizations.of(context).formInspector,
    title: BeakLocalizations.of(context).formInspector,
    content: SingleChildScrollView(
      child: OiColumn(
        breakpoint: context.breakpoint,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        gap: const OiResponsive<double>(12),
        children: [
          for (final field in session.explain())
            OiCard(
              title: OiLabel.h4(field.label),
              child: OiColumn(
                breakpoint: context.breakpoint,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OiLabel.body(field.path),
                  OiLabel.body(
                    [
                      if (field.visible)
                        BeakLocalizations.of(context).formVisible
                      else
                        BeakLocalizations.of(context).formHidden,
                      if (field.enabled)
                        BeakLocalizations.of(context).formEditable
                      else
                        BeakLocalizations.of(context).formReadOnly,
                      _originLabel(BeakLocalizations.of(context), field),
                    ].join(' · '),
                  ),
                  if (field.dependencies.isNotEmpty)
                    OiLabel.body(
                      BeakLocalizations.of(
                        context,
                      ).formDependsOn(field.dependencies.join(', ')),
                    ),
                  for (final rule in field.validation) OiLabel.body(rule),
                ],
              ),
            ),
        ],
      ),
    ),
    actions: [
      OiButton.primary(
        label: BeakLocalizations.of(context).close,
        onTap: () => close(null),
      ),
    ],
    onClose: () => close(null),
  ),
);

/// Uses the declared action input model, or a confirmation for input-free actions.
/// The returned values are arguments to the record's transaction, never a new row.
/// [action] supplies presentation; the registered command supplies eligibility
/// and its input schema.
///
/// The dialog and the input form speak [strings], the ambient
/// [BeakLocalizations] by default.
Future<BeakRecord?> showBeakActionInput(
  BuildContext context,
  BeakFormSession session,
  BeakModelAction action, {
  BeakLocalizations? strings,
}) async {
  final words = strings ?? BeakLocalizations.of(context);
  final canonical = session.model.behavior.action(action.name);
  if (!session.canExecuteAction(canonical)) return null;
  final input = canonical.inputModel;
  final label = session.model.actionLabelOf(action);
  final description =
      session.model.actionDescriptionOf(action) ?? canonical.description;
  if (input == null) {
    final accepted = await showOiDialog<bool>(
      context,
      builder: (context, close) => OiDialog.confirm(
        label: label,
        title: label,
        content: OiLabel.body(description ?? words.confirmAction),
        actions: [
          OiButton.ghost(label: words.cancel, onTap: () => close(false)),
          IntrinsicWidth(
            child: OiButton.primary(
              label: label,
              fullWidth: true,
              tooltip: label,
              onTap: () => close(true),
            ),
          ),
        ],
        onClose: () => close(false),
      ),
    );
    return accepted == true ? const BeakRecord(values: {}) : null;
  }
  final arguments = BeakFormSession(
    model: input,
    dataSource: session.repository.dataSource,
    registry: session.registry,
    validateRule: session.validateRule,
    strings: () => words,
  );
  try {
    final accepted = await _editModal(
      context,
      arguments.root,
      arguments.root.layout,
      title: label,
      description: description,
    );
    return accepted == true ? arguments.root.buildRecord() : null;
  } finally {
    arguments.dispose();
  }
}

String _reviewValue(
  BuildContext context,
  BeakColumn? column,
  BeakValue? value,
) {
  final formatting = BeakFormatting.of(context);
  if (column == null) return value?.raw?.toString() ?? formatting.emptyValue;
  return formatting.formatCell(
    column,
    BeakRecord(values: {column.key: value ?? const BeakNullValue()}),
  );
}

/// How the review dialog names a kind of change.
String _changeKindLabel(BeakLocalizations strings, BeakDraftChangeKind kind) =>
    switch (kind) {
      BeakDraftChangeKind.update => strings.formChangeUpdated,
      BeakDraftChangeKind.create => strings.formChangeCreated,
      BeakDraftChangeKind.detach => strings.formChangeDetached,
      BeakDraftChangeKind.delete => strings.formChangeDeleted,
    };

/// How the inspector names where a field's value comes from.
String _originLabel(BeakLocalizations strings, BeakFieldExplanation field) =>
    switch (field.origin) {
      BeakFieldOrigin.modelValue => [
        ?field.lifecycle?.name,
        if (field.manuallyOverridden) strings.formOriginOverridden,
      ].join(' '),
      BeakFieldOrigin.derived => strings.formOriginDerived,
      BeakFieldOrigin.persisted => strings.formOriginPersisted,
      BeakFieldOrigin.draft => strings.formOriginDraft,
    };
