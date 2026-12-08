part of '../beak_configured_form.dart';

/// Shown while the form's record loads.
class _FormLoading extends StatelessWidget {
  const _FormLoading();

  @override
  Widget build(BuildContext context) => Center(
    child: OiProgress.circular(
      indeterminate: true,
      label: BeakLocalizations.of(context).loading,
    ),
  );
}

/// Shown instead of a form whose record could not be loaded, with a retry.
class _FormLoadFailed extends StatelessWidget {
  const _FormLoadFailed({required this.session});

  final BeakFormSession session;

  @override
  Widget build(BuildContext context) {
    final strings = BeakLocalizations.of(context);
    return OiColumn(
      breakpoint: context.breakpoint,
      children: [
        OiEmptyState.error(
          description: session.error.value?.message ?? strings.formLoadFailed,
        ),
        OiButton.secondary(label: strings.retry, onTap: session.load),
      ],
    );
  }
}

/// A configured region (header, aside, footer) bound to the root draft.
///
/// A compact region may live in an overlay after the page builds; it keeps
/// observing the same draft while that sheet is open.
class _FormRegion extends StatelessWidget {
  const _FormRegion({
    required this.flow,
    required this.node,
    this.compact = false,
  });

  final _FormFlow flow;
  final BeakFormNode node;

  /// Renders section headings at the smaller size used in side columns.
  final bool compact;

  @override
  Widget build(BuildContext context) => SignalBuilder(
    builder: (context) {
      flow.session.revision.value;
      return _FormRegionScope(
        compactHeadings: compact,
        child: _FormNodeView(
          node: node,
          draft: flow.root,
          readOnly: flow.readOnly,
        ),
      );
    },
  );
}

/// A loaded form: the command scope, the back-navigation guard, and the page
/// layout that fits the configuration and the available height.
class _LoadedForm extends StatelessWidget {
  const _LoadedForm({required this.flow});

  final _FormFlow flow;

  @override
  Widget build(BuildContext context) {
    final leave = flow.leave;
    return _FormCommandScope(
      errorAnchors: flow.errorAnchors,
      onEdit: flow.canEdit ? flow.edit : null,
      onClose: leave,
      onSaved: flow.saved,
      child: PopScope(
        canPop: flow.session.canLeave,
        // The system back gesture and the browser's back button arrive here.
        // Without this they would do nothing and say nothing.
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop || leave == null) return;
          if (await beakConfirmFormExit(context, session: flow.session) &&
              context.mounted) {
            leave();
          }
        },
        child: LayoutBuilder(
          builder: (context, constraints) => switch ((
            flow.externalFrame,
            constraints.hasBoundedHeight,
          )) {
            (true, _) => _framed(
              context,
              bounded: constraints.hasBoundedHeight,
            ),
            (false, true) when flow.isWizard && flow.rail => _wizard(context),
            (false, true) when _hasRegions => _page(context),
            _ => _column(context),
          },
        ),
      ),
    );
  }

  BeakConfiguredForm get _form => flow.form;

  bool get _hasRegions =>
      _form.header != null ||
      _form.aside != null ||
      _form.asideFooter != null ||
      _form.footer != null ||
      flow.showsChangeBar;

  Widget? _region(BeakFormNode? node, {bool compact = false}) => node == null
      ? null
      : _FormRegion(flow: flow, node: node, compact: compact);

  Widget get _footer => _FormFooter(flow: flow, region: _region(_form.footer));

  /// A caller's page frame around the body; it places [_FormActionBar].
  Widget _framed(BuildContext context, {required bool bounded}) {
    final changeBar = flow.showsChangeBar ? _ChangeBar(flow: flow) : null;
    final footer = _region(_form.footer);
    final body = bounded
        ? OiPageLayout(
            asideLabel: BeakLocalizations.of(context).summary,
            padding: EdgeInsets.zero,
            gap: flow.sharedTabs == null ? 16 : 24,
            footerGap: changeBar == null ? null : 0,
            asideWidth: _form.asideWidthInPixels,
            asideFraction: _form.asideFraction,
            header: _region(_form.header),
            navigation: switch (flow.sharedTabs) {
              final BeakTabs tabs => _FormTabs(
                tabs: tabs,
                draft: flow.root,
                readOnly: flow.readOnly,
                sharedIndex: flow.sharedTabIndex,
                headerOnly: true,
              ),
              null => null,
            },
            aside: _region(_form.aside, compact: true),
            asideFooter: _region(_form.asideFooter, compact: true),
            footer: footer == null && changeBar == null
                ? null
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [?footer, ?changeBar],
                  ),
            scrollable: true,
            scrollHeaderWhenCompact: true,
            child: _FormBody(flow: flow),
          )
        : SingleChildScrollView(
            child: OiColumn(
              breakpoint: context.breakpoint,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ?_region(_form.header),
                _FormBody(flow: flow),
                ?_region(_form.aside, compact: true),
                ?_region(_form.asideFooter, compact: true),
                ?footer,
                ?changeBar,
              ],
            ),
          );
    return _form.frameBuilder!(
      context,
      flow.session,
      flow.displayMode.value,
      _FormActionBar(flow: flow, inline: true),
      body,
    );
  }

  /// The rail wizard: step navigation beside the body.
  Widget _wizard(BuildContext context) {
    final reader = BeakFormReader(flow.root);
    final formatting = BeakFormatting.of(context);
    final steps = flow.steps;
    return OiWizardLayout(
      asideWidth: _form.asideWidthInPixels,
      navigationFooter: switch (_form.navigationDescription) {
        final String description => OiLabel.caption(
          description,
          color: context.colors.textMuted,
        ),
        null => null,
      },
      steps: [
        for (var index = 0; index < steps.length; index++)
          OiWizardStepPresentation(
            title: steps[index].title,
            description: flow.completedSteps.value.contains(index)
                ? steps[index].completedDescription?.call(reader, formatting) ??
                      steps[index].description
                : steps[index].description,
          ),
      ],
      currentStep: flow.currentStep,
      completedSteps: flow.completedSteps.value,
      enabledSteps: {
        for (var i = 0; i <= flow.currentStep + 1 && i < steps.length; i++) i,
      },
      onStepTap: flow.idle ? flow.navigate : null,
      header: _region(_form.header),
      stepHeader: _RailStepHeader(flow: flow),
      aside: _region(_form.aside, compact: true),
      asideFooter: _region(_form.asideFooter, compact: true),
      footer: _footer,
      scrollable: true,
      child: _FormBody(flow: flow),
    );
  }

  /// A single page with header, aside and footer regions.
  Widget _page(BuildContext context) => OiPageLayout(
    asideLabel: BeakLocalizations.of(context).summary,
    asideWidth: _form.asideWidthInPixels,
    asideFraction: _form.asideFraction,
    header: _region(_form.header),
    aside: _region(_form.aside, compact: true),
    asideFooter: _region(_form.asideFooter, compact: true),
    footer: _footer,
    scrollable: true,
    scrollHeaderWhenCompact: true,
    child: _FormBody(flow: flow),
  );

  /// Everything stacked in one scrolling column, for unbounded heights and
  /// forms without regions.
  Widget _column(BuildContext context) => SingleChildScrollView(
    child: OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      gap: const OiResponsive<double>(16),
      children: [
        ?_region(_form.header),
        if (flow.isWizard && flow.rail) _RailStepHeader(flow: flow),
        _FormBody(flow: flow),
        ?_region(_form.aside),
        ?_region(_form.asideFooter),
        _footer,
      ],
    ),
  );
}
