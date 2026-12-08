part of '../beak_configured_form.dart';

/// The page footer of an unframed form, composed the same way by every
/// layout: the configured `footer` region, the action bar, and the change
/// bar while it is pinned.
class _FormFooter extends StatelessWidget {
  const _FormFooter({required this.flow, required this.region});

  final _FormFlow flow;

  /// The configured `footer` region, already bound to the draft.
  final Widget? region;

  @override
  Widget build(BuildContext context) => OiColumn(
    breakpoint: context.breakpoint,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    gap: const OiResponsive<double>(12),
    children: [
      ?region,
      _FormActionBar(flow: flow),
      if (flow.showsChangeBar) _ChangeBar(flow: flow),
    ],
  );
}

/// Model commands, review and inspector shortcuts, and the edit or submit
/// controls, in a column for a page footer or a wrap for a frame heading.
class _FormActionBar extends StatelessWidget {
  const _FormActionBar({required this.flow, this.inline = false});

  final _FormFlow flow;

  /// Lays the controls out in one wrapping row, as a frame heading does.
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final form = flow.form;
    final strings = BeakLocalizations.of(context);
    final commands = flow.showsCommands
        ? _ModelActions(
            draft: flow.root,
            compact: flow.externalFrame || form.compactActions,
            iconOnly: form.compactActions,
            actions: flow.commandActions,
          )
        : null;
    final children = <Widget>[
      if (!form.compactActions) ?commands,
      if (!form.showChangeBar &&
          !flow.readOnly &&
          flow.session.isDirty &&
          !flow.rail)
        OiButton.ghost(
          label: strings.formReviewChanges,
          onTap: () => showBeakFormReview(context, flow.session),
        ),
      if (form.showInspector)
        OiButton.ghost(
          label: strings.formInspect,
          onTap: () => showBeakFormInspector(context, flow.session),
        ),
      if (flow.readOnly && flow.canEdit)
        _EditControl(flow: flow)
      else if (!flow.readOnly)
        _FormControls(flow: flow),
      if (form.compactActions) ?commands,
    ];
    return inline
        ? Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: children,
          )
        : OiColumn(
            breakpoint: context.breakpoint,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            gap: const OiResponsive<double>(12),
            children: children,
          );
  }
}

/// Switches the read view into editing.
class _EditControl extends StatelessWidget {
  const _EditControl({required this.flow});

  final _FormFlow flow;

  @override
  Widget build(BuildContext context) {
    final label = flow.form.editLabel ?? BeakLocalizations.of(context).edit;
    return flow.form.prominentEdit
        ? OiButton.primary(label: label, icon: OiIcons.pencil, onTap: flow.edit)
        : OiButton.secondary(label: label, onTap: flow.edit);
  }
}

/// The editing controls: Cancel, the wizard's Back, step hint and Next, and
/// the primary submission. While the change bar owns Save and Discard, the
/// controls keep only the step navigation.
class _FormControls extends StatelessWidget {
  const _FormControls({required this.flow});

  final _FormFlow flow;

  @override
  Widget build(BuildContext context) {
    final form = flow.form;
    final strings = BeakLocalizations.of(context);
    final session = flow.session;
    final step = flow.step;
    final cancel = form.outlinedCancel ? OiButton.outline : OiButton.ghost;
    final children = <Widget>[
      if (!flow.isWizard && flow.root.id != null && !flow.submitsFromChangeBar)
        cancel(
          label: strings.cancel,
          onTap: flow.busy || session.hasStoredDraft ? null : flow.discard,
        ),
      if (flow.isWizard && flow.onFirstStep && form.onClose != null)
        cancel(label: strings.cancel, onTap: flow.busy ? null : flow.close),
      if (flow.isWizard && !flow.onFirstStep)
        OiButton.secondary(
          icon: flow.rail ? OiIcons.arrowLeft : null,
          label: flow.rail ? strings.back : strings.formPrevious,
          onTap: flow.busy
              ? null
              : () => session.goToStep(flow.currentStep - 1),
        ),
      if (step != null && flow.rail) Expanded(child: _StepHint(flow: flow)),
      if (step != null && !flow.onLastStep)
        OiButton.primary(
          icon: flow.rail ? OiIcons.arrowRight : null,
          iconPosition: OiIconPosition.trailing,
          label:
              step.continueLabel ??
              (flow.rail ? strings.formContinue : strings.formNext),
          onTap: flow.busy || session.hasStoredDraft ? null : flow.next,
        )
      else if (!flow.submitsFromChangeBar)
        OiButton.primary(
          label: flow.busy
              ? strings.saving
              : session.saveResult.value?.complete == false
              ? strings.formSaveRemaining
              : form.submitLabel ??
                    flow.primaryAction?.label ??
                    (flow.isWizard ? strings.formFinish : strings.save),
          icon: form.submitIcon ?? (flow.rail ? OiIcons.check : null),
          onTap: flow.canSubmit ? flow.finish : null,
        ),
    ];
    return flow.rail
        ? OiRow(
            breakpoint: context.breakpoint,
            mainAxisSize: MainAxisSize.max,
            children: children,
          )
        : Wrap(spacing: 8, runSpacing: 8, children: children);
  }
}

/// The rail wizard's hint between Back and Continue, hidden when too narrow.
class _StepHint extends StatelessWidget {
  const _StepHint({required this.flow});

  final _FormFlow flow;

  @override
  Widget build(BuildContext context) {
    final step = flow.steps[flow.currentStep];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth < 85
            ? const SizedBox.shrink()
            : Align(
                alignment: AlignmentDirectional.centerEnd,
                child: OiLabel.caption(
                  step.footerHintBuilder?.call(
                        BeakFormReader(flow.root),
                        BeakFormatting.of(context),
                      ) ??
                      step.footerHint ??
                      BeakLocalizations.of(
                        context,
                      ).formStepOf(flow.currentStep + 1, flow.steps.length),
                ),
              ),
      ),
    );
  }
}
