part of '../beak_configured_form.dart';

/// One build of a loaded form: its configuration, session and local
/// presentation state, and the intents its controls forward.
///
/// Every predicate a control needs (can it submit, can it edit, are model
/// commands shown) is answered here once, so the change bar, the controls and
/// the page frame cannot disagree.
final class _FormFlow {
  _FormFlow({
    required this.context,
    required this.form,
    required this.session,
    required this.displayMode,
    required this.completedSteps,
    required this.errorAnchors,
    required this.sharedTabs,
    required this.sharedTabIndex,
  });

  final BuildContext context;
  final BeakConfiguredForm form;
  final BeakFormSession session;
  final ValueNotifier<BeakFormMode> displayMode;
  final ValueNotifier<Set<int>> completedSteps;
  final _FormErrorRegistry errorAnchors;
  final BeakTabs? sharedTabs;
  final ValueNotifier<int> sharedTabIndex;

  BeakDraftRecord get root => session.root;

  List<BeakWizardStep> get steps => form.steps;

  bool get isWizard => steps.isNotEmpty;

  bool get rail => form.navigation == BeakWizardNavigation.rail;

  bool get readOnly => displayMode.value == BeakFormMode.read;

  bool get busy => session.submitting.value;

  /// Whether the form accepts input: no save is running and no earlier save
  /// has an unknown outcome.
  bool get idle => !busy && !session.hasUnknown;

  /// A caller-supplied page frame places the controls; wizards bring their own.
  bool get externalFrame => !isWizard && form.frameBuilder != null;

  int get currentStep => session.currentStep;

  /// The wizard step on display, or `null` for a single-page form.
  BeakWizardStep? get step => isWizard ? steps[currentStep] : null;

  bool get onFirstStep => currentStep == 0;

  bool get onLastStep => !isWizard || currentStep == steps.length - 1;

  /// The layout the body renders: the current step, or the form's own layout
  /// without the regions the page frame places.
  BeakFormNode get content => isWizard
      ? steps[currentStep.clamp(0, steps.length - 1)]
      : session.regions.isEmpty
      ? root.layout
      : root.layout.children.first;

  /// The registered command run by the primary control instead of a save.
  late final BeakModelAction? primaryAction = switch (form.submitAction) {
    final BeakModelAction action => form.model.behavior.action(action.name),
    null => null,
  };

  /// Whether the read view offers switching into editing.
  bool get canEdit =>
      form.canEdit &&
      (form.model.behavior.editableWhen?.call(root.initialRecord) ?? true);

  /// Whether the primary submission may run now.
  bool get canSubmit =>
      idle &&
      !session.hasStoredDraft &&
      session.conflicts.isEmpty &&
      (primaryAction == null || session.canExecuteAction(primaryAction!));

  /// Whether the pinned change bar is on screen.
  bool get showsChangeBar => form.showChangeBar && !readOnly && session.isDirty;

  /// Whether Save and Discard live in the change bar instead of the controls.
  /// A page frame keeps its own controls in the heading.
  bool get submitsFromChangeBar => showsChangeBar && !externalFrame;

  /// Model commands placed by the page rather than by a layout node.
  late final List<BeakModelAction> commandActions = [
    for (final action in _pagePlacedActions(root.layout, root))
      if (action.name != form.submitAction?.name &&
          session.canExecuteAction(form.model.behavior.action(action.name)))
        action,
    for (final action in form.model.behavior.actions)
      if (action.name != form.submitAction?.name &&
          !_actionPlaced(root.layout, action, root) &&
          session.canExecuteAction(action))
        action,
  ];

  /// Whether [commandActions] are offered in the current mode and step.
  bool get showsCommands =>
      commandActions.isNotEmpty &&
      (readOnly || root.id == null || form.showActionsWhileEditing) &&
      onLastStep;

  /// Where the system back gesture and the close controls go.
  VoidCallback? get leave {
    final router = GoRouter.maybeOf(context);
    return form.onClose ?? (router?.canPop() == true ? router!.pop : null);
  }

  void edit() => displayMode.value = BeakFormMode.edit;

  /// Reports a confirmed save, or returns to reading when nobody listens.
  void saved(BeakRecord record) {
    if (form.onSaved case final onSaved?) {
      onSaved(record);
    } else {
      displayMode.value = BeakFormMode.read;
    }
  }

  /// Drops the unsaved edits after confirmation and returns to reading.
  Future<void> discard() async {
    if (!await beakConfirmFormExit(context, session: session) ||
        !context.mounted) {
      return;
    }
    await session.discardChanges();
    if (context.mounted) displayMode.value = BeakFormMode.read;
  }

  /// Leaves a wizard from its first step after confirmation.
  Future<void> close() async {
    final onClose = form.onClose;
    if (onClose == null) return;
    if (await beakConfirmFormExit(context, session: session) &&
        context.mounted) {
      onClose();
    }
  }

  /// Moves the reader to what needs fixing: the first invalid field is
  /// scrolled into view and focused, where a screen reader announces it.
  Future<void> revealFirstError() async {
    await WidgetsBinding.instance.endOfFrame;
    if (context.mounted) await errorAnchors.revealFirst();
  }

  /// Validates, then opens the shared tab or wizard step holding the first
  /// invalid field and focuses it.
  Future<void> revealIssues() async {
    // Validation also reveals invalid tabs, cards and advanced rows through
    // their existing epoch hooks.
    await session.validate();
    if (sharedTabs case final tabs?) {
      final visible = tabs.tabs.where(root.visible).toList();
      final first = visible.indexWhere((tab) => _errorsIn(tab, root) > 0);
      if (first >= 0) sharedTabIndex.value = first;
    }
    if (isWizard) {
      final first = steps.indexWhere((step) => _errorsIn(step, root) > 0);
      if (first >= 0) await session.goToStep(first);
    }
    await WidgetsBinding.instance.endOfFrame;
    await errorAnchors.revealFirst();
  }

  /// Saves the draft, or runs [primaryAction] with its arguments, after the
  /// optional review. A failure moves to the first invalid step and field.
  Future<void> finish() async {
    if (form.reviewBeforeSave) {
      if (!await session.validate()) {
        if (context.mounted) await revealFirstError();
        return;
      }
      if (!context.mounted ||
          await showBeakFormReview(context, session) != true ||
          !context.mounted) {
        return;
      }
    }
    final BeakSaveResult? result;
    if (primaryAction case final action?) {
      if (!session.canExecuteAction(action)) return;
      final arguments = action.inputModel == null
          ? const BeakRecord(values: {})
          : session.hasActionInput(action)
          ? await session.actionArguments(action)
          : await showBeakActionInput(context, session, action);
      if (arguments == null || !context.mounted) return;
      result = await session.executeAction(action, arguments: arguments);
    } else {
      result = await session.save();
    }
    if (!context.mounted) return;
    if (result?.complete == true && !session.isDirty) {
      session.allowExit();
      saved(result?.rootRecord ?? root.snapshot);
      return;
    }
    for (var index = 0; index < steps.length; index++) {
      if (!await session.validateStep(index)) {
        await session.goToStep(index);
        break;
      }
    }
    if (context.mounted) await revealFirstError();
  }

  /// Advances one wizard step, marking the one left as completed.
  Future<void> next() async {
    final previous = currentStep;
    if (await session.goToStep(previous + 1) && context.mounted) {
      completedSteps.value = {...completedSteps.value, previous};
    }
  }

  /// Jumps to wizard step [target], marking every step before it completed.
  Future<void> navigate(int target) async {
    if (await session.goToStep(target) && context.mounted) {
      completedSteps.value = {
        ...completedSteps.value,
        for (var index = 0; index < target; index++) index,
      };
    }
  }
}
