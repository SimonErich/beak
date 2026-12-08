part of '../beak_configured_form.dart';

/// The form's main column: session status, the inline step heading and the
/// layout or current step.
class _FormBody extends StatelessWidget {
  const _FormBody({required this.flow});

  final _FormFlow flow;

  @override
  Widget build(BuildContext context) => OiColumn(
    breakpoint: context.breakpoint,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    gap: OiResponsive<double>(flow.rail ? 4 : 16),
    children: [
      ..._statusLines(context),
      if (flow.isWizard && !flow.rail) _InlineStepHeading(flow: flow),
      // Keep transient validation/status siblings outside the editable
      // semantics group. On web, reordering focused input DOM nodes can
      // interrupt typing even while their Flutter FocusNode survives.
      Semantics(
        container: true,
        explicitChildNodes: true,
        child: _FormNodeView(
          node: flow.content,
          draft: flow.root,
          readOnly: flow.readOnly,
          sharedTabs: flow.sharedTabs,
          sharedTabIndex: flow.sharedTabIndex,
        ),
      ),
    ],
  );

  /// The session's status lines above the form, in reading order: server
  /// checks, a failed save, a stored draft, merge conflicts and an
  /// incomplete save.
  List<Widget> _statusLines(BuildContext context) {
    final session = flow.session;
    final strings = BeakLocalizations.of(context);
    return [
      if (flow.root.validating) OiLabel.caption(strings.formChecking),
      if (session.error.value case final BeakException error) ...[
        OiBanner.error(message: error.message, dismissible: false),
        if (flow.root.id != null && !session.hasUnknown)
          OiButton.secondary(
            label: strings.formCompareLatest,
            onTap: flow.busy ? null : session.refreshForConflicts,
          ),
      ],
      if (session.draftNotice case final String notice)
        OiBanner.info(message: notice, dismissible: false),
      if (session.hasStoredDraft) _StoredDraftCard(session: session),
      for (final conflict in session.conflicts)
        _ConflictCard(session: session, conflict: conflict),
      if (session.saveResult.value case final BeakSaveResult receipt
          when !receipt.complete)
        _IncompleteSaveNotice(flow: flow, receipt: receipt),
    ];
  }
}

/// Offers resuming or discarding a stored draft.
class _StoredDraftCard extends StatelessWidget {
  const _StoredDraftCard({required this.session});

  final BeakFormSession session;

  @override
  Widget build(BuildContext context) {
    final strings = BeakLocalizations.of(context);
    return OiCard(
      title: OiLabel.h4(strings.formDraftAvailable),
      child: Wrap(
        spacing: context.spacing.sm,
        runSpacing: context.spacing.sm,
        children: [
          OiButton.secondary(
            label: strings.formResumeDraft,
            onTap: session.resumeDraft,
          ),
          OiButton.ghost(
            label: strings.formDiscardStoredDraft,
            onTap: session.discardStoredDraft,
          ),
        ],
      ),
    );
  }
}

/// One field both this draft and another editor changed, with its choices.
class _ConflictCard extends StatelessWidget {
  const _ConflictCard({required this.session, required this.conflict});

  final BeakFormSession session;
  final BeakDraftConflict conflict;

  @override
  Widget build(BuildContext context) {
    final strings = BeakLocalizations.of(context);
    return OiCard(
      title: OiLabel.h4(conflict.label),
      child: OiColumn(
        breakpoint: context.breakpoint,
        children: [
          OiLabel.body(
            strings.formYourValue(
              _reviewValue(context, conflict.column, conflict.local),
            ),
          ),
          OiLabel.body(
            strings.formLatestValue(
              _reviewValue(context, conflict.column, conflict.remote),
            ),
          ),
          OiRow(
            breakpoint: context.breakpoint,
            children: [
              OiButton.secondary(
                label: strings.formKeepDraft,
                onTap: () =>
                    session.resolveConflict(conflict.path, useRemote: false),
              ),
              OiButton.secondary(
                label: strings.formUseLatest,
                onTap: () =>
                    session.resolveConflict(conflict.path, useRemote: true),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Explains a save that applied only part of the graph, or whose outcome is
/// unknown, and offers the recovery that applies.
class _IncompleteSaveNotice extends StatelessWidget {
  const _IncompleteSaveNotice({required this.flow, required this.receipt});

  final _FormFlow flow;
  final BeakSaveResult receipt;

  @override
  Widget build(BuildContext context) {
    final session = flow.session;
    final strings = BeakLocalizations.of(context);
    final failures = {
      for (final outcome in receipt.outcomes)
        if (outcome.status != BeakWriteOutcome.applied) ?outcome.error?.message,
    };
    final applied = receipt.outcomes
        .where((outcome) => outcome.status == BeakWriteOutcome.applied)
        .length;
    return OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      gap: OiResponsive<double>(flow.rail ? 4 : 16),
      children: [
        OiBanner.warning(
          message: session.hasUnknown
              ? strings.formSaveUnknown
              : strings.formPartlySaved(applied),
          dismissible: false,
        ),
        for (final message in failures) OiLabel.body(message),
        if (session.hasUnknown)
          OiButton.secondary(
            label: strings.formCheckSaveStatus,
            onTap: flow.busy ? null : session.recover,
          ),
        if (session.receiptLost)
          OiButton.secondary(
            label: strings.formDiscardChanges,
            onTap: flow.busy ? null : session.discardChanges,
          ),
        if (session.refusedAsConflict)
          OiButton.secondary(
            label: strings.formCompareLatest,
            onTap: flow.busy ? null : session.refreshForConflicts,
          ),
      ],
    );
  }
}

/// The inline wizard's position and the current step's title and description.
class _InlineStepHeading extends StatelessWidget {
  const _InlineStepHeading({required this.flow});

  final _FormFlow flow;

  @override
  Widget build(BuildContext context) {
    final step = flow.steps[flow.currentStep];
    return OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      gap: const OiResponsive<double>(16),
      children: [
        OiLabel.h4(
          BeakLocalizations.of(context).formStepHeading(
            flow.currentStep + 1,
            flow.steps.length,
            step.title,
          ),
        ),
        if (step.description case final String description)
          OiLabel.body(description),
      ],
    );
  }
}

/// The rail wizard's step header: position, heading and introduction.
class _RailStepHeader extends StatelessWidget {
  const _RailStepHeader({required this.flow});

  final _FormFlow flow;

  @override
  Widget build(BuildContext context) {
    final step = flow.steps[flow.currentStep];
    final introduction =
        step.introductionBuilder?.call(
          BeakFormReader(flow.root),
          BeakFormatting.of(context),
        ) ??
        step.introduction ??
        step.description;
    return OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.start,
      gap: const OiResponsive<double>(4),
      children: [
        OiLabel.caption(
          BeakLocalizations.of(
            context,
          ).formStepOf(flow.currentStep + 1, flow.steps.length),
        ),
        OiLabel.h2(step.heading ?? step.title),
        if (introduction != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: OiLabel.body(
              introduction,
              color: context.colors.textMuted,
              style: const TextStyle(fontSize: 16, height: 1.5),
            ),
          ),
      ],
    );
  }
}
