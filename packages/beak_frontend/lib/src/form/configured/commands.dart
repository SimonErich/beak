part of '../beak_configured_form.dart';

bool _actionPlaced(
  BeakFormNode node,
  BeakModelAction action,
  BeakDraftRecord draft,
) {
  if (!draft.visible(node)) return false;
  return switch (node) {
    BeakFormActions(:final actions) =>
      actions == null || actions.any((placed) => placed.name == action.name),
    BeakFormActionInput(action: final placed, :final submitWithForm) =>
      placed.name == action.name || submitWithForm?.name == action.name,
    BeakFormLayout(:final children) => children.any(
      (child) => _actionPlaced(child, action, draft),
    ),
    _ => false,
  };
}

List<BeakModelAction> _pagePlacedActions(
  BeakFormNode node,
  BeakDraftRecord draft,
) {
  if (!draft.visible(node)) return const [];
  return switch (node) {
    BeakFormActions(:final actions, page: true) =>
      List<BeakModelAction>.unmodifiable(
        actions ?? draft.session.model.behavior.actions,
      ),
    BeakFormLayout(:final children) => [
      for (final child in children) ..._pagePlacedActions(child, draft),
    ],
    _ => const [],
  };
}

class _FormCommandScope extends InheritedWidget {
  const _FormCommandScope({
    required this.onSaved,
    required this.onClose,
    required this.errorAnchors,
    this.onEdit,
    required super.child,
  });
  final _FormErrorRegistry errorAnchors;
  final void Function(BeakRecord) onSaved;
  final VoidCallback? onClose;
  final VoidCallback? onEdit;
  @override
  bool updateShouldNotify(_FormCommandScope oldWidget) =>
      onSaved != oldWidget.onSaved ||
      onClose != oldWidget.onClose ||
      onEdit != oldWidget.onEdit;
}

class _RelationAddAction extends StatelessWidget {
  const _RelationAddAction({
    required this.node,
    required this.draft,
    required this.readOnly,
  });
  final BeakRelationAdd node;
  final BeakDraftRecord draft;
  final bool readOnly;
  @override
  Widget build(BuildContext context) {
    final table = draft.relationTable(node.field);
    final scope = context
        .dependOnInheritedWidgetOfExactType<_FormCommandScope>();
    if (!table.allowAdding ||
        table.readOnly ||
        !draft.visible(table) ||
        (readOnly && scope?.onEdit == null)) {
      return const SizedBox.shrink();
    }
    final enabled = draft.enabled(node) && draft.isInteractive(table);
    final label =
        node.label ??
        BeakLocalizations.of(
          context,
        ).formAddRow(table.label ?? table.field.label);
    return OiAddAction(
      label: label,
      caption: node.caption,
      presentation: node.presentation == BeakRelationAddPresentation.search
          ? OiAddActionPresentation.search
          : OiAddActionPresentation.dashed,
      placeholder: node.placeholder,
      onTap: !enabled
          ? null
          : () async {
              if (readOnly) {
                scope?.onEdit?.call();
              }
              final checkpoint = draft.checkpoint();
              final row = draft.addRow(table.field);
              final accepted = await _editModal(
                context,
                row,
                table.rowLayout,
                title: label,
              );
              if (accepted != true && context.mounted) {
                draft.restore(checkpoint);
              }
            },
    );
  }
}

class _FormLinks extends StatelessWidget {
  const _FormLinks({required this.node, required this.draft});
  final BeakFormLinks node;
  final BeakDraftRecord draft;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final link in node.links)
        if (draft.canRead(link.destination))
          if (link.destination.read(draft) case final String destination
              when destination.isNotEmpty)
            OiButton.secondary(
              label: link.label,
              icon: link.icon,
              size: OiButtonSize.small,
              onTap: draft.enabled(node)
                  ? () => _open(context, link.destination)
                  : null,
            ),
    ],
  );

  /// Opens [destination] as it reads now: permissions and the value are
  /// checked again at activation, not only when the button was built.
  Future<void> _open(
    BuildContext context,
    BeakValueBinding<String> destination,
  ) async {
    if (!draft.canRead(destination)) return;
    final current = destination.read(draft);
    if (current == null || current.isEmpty) return;
    final result = await openBeakLink(
      current,
      strings: BeakLocalizations.of(context),
    );
    if (result case BeakErr(:final error) when context.mounted) {
      BeakOverlays(context).toast(error.message, level: OiToastLevel.error);
    }
  }
}

class _InlineActionInput extends StatelessWidget {
  const _InlineActionInput({
    required this.input,
    required this.draft,
    required this.readOnly,
  });
  final BeakFormActionInput input;
  final BeakDraftRecord draft;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final session = draft.session;
    final action = session.model.behavior.action(input.action.name);
    final primary = !readOnly && input.submitWithForm != null;
    final effective = switch (input.submitWithForm) {
      final BeakModelAction submitWithForm when primary =>
        session.model.behavior.action(submitWithForm.name),
      _ => action,
    };
    if (!session.canExecuteAction(effective)) return const SizedBox.shrink();
    final arguments = session.actionInput(input.action);
    return SignalBuilder(
      builder: (context) {
        arguments.revision.value;
        final busy = !draft.isInteractive(input);
        final description =
            (primary ? input.editDescription : null) ??
            input.description ??
            input.action.description ??
            action.description;
        Future<void> execute() async {
          final values = await session.actionArguments(input.action);
          if (values == null || !context.mounted) return;
          await session.executeAction(action, arguments: values);
        }

        final button = input.inlineFooter
            ? OiButton.primary(
                label: input.action.label,
                size: OiButtonSize.small,
                onTap: busy ? null : execute,
              )
            : OiButton.secondary(
                label: input.action.label,
                onTap: busy ? null : execute,
              );
        return OiColumn(
          breakpoint: context.breakpoint,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          gap: OiResponsive<double>(input.inlineFooter ? 6 : 8),
          children: [
            ExcludeFocus(
              excluding: busy,
              child: IgnorePointer(
                ignoring: busy,
                child: _FormNodeView(
                  node: arguments.root.layout,
                  draft: arguments.root,
                  readOnly: false,
                ),
              ),
            ),
            if (input.inlineFooter)
              ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: input.footerMinHeightInPixels,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: description == null
                          ? const SizedBox.shrink()
                          : OiLabel.caption(
                              description,
                              color: context.colors.textMuted,
                            ),
                    ),
                    if (!primary) ...[const SizedBox(width: 8), button],
                  ],
                ),
              )
            else ...[
              if (description != null) OiLabel.caption(description),
              if (!primary)
                Align(alignment: AlignmentDirectional.centerEnd, child: button),
            ],
          ],
        );
      },
    );
  }
}

class _ModelActions extends HookWidget {
  const _ModelActions({
    required this.draft,
    this.actions,
    this.enabled = true,
    this.compact = false,
    this.iconOnly = false,
  });
  final bool compact, iconOnly;
  final BeakDraftRecord draft;
  final List<BeakModelAction>? actions;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final session = draft.session;
    if (!identical(draft, session.root)) {
      throw const BeakConfigurationException(
        'Model commands belong to the root form.',
      );
    }
    final behavior = session.model.behavior;
    final commands = actions ?? behavior.actions;
    final scope = context
        .dependOnInheritedWidgetOfExactType<_FormCommandScope>();
    final open = useState(false);
    final available = commands
        .where(
          (action) => session.canExecuteAction(behavior.action(action.name)),
        )
        .toList();
    if (available.isEmpty) return const SizedBox.shrink();
    Future<void> execute(BeakModelAction action) async {
      if (compact) {
        open.value = false;
        await WidgetsBinding.instance.endOfFrame;
        if (!context.mounted) return;
      }
      final arguments = await showBeakActionInput(context, session, action);
      if (arguments == null || !context.mounted) return;
      final result = await session.executeAction(
        behavior.action(action.name),
        arguments: arguments,
      );
      if (result?.complete == true && !session.isDirty && context.mounted) {
        scope?.onSaved(result?.rootRecord ?? session.root.snapshot);
      }
    }

    final busy =
        !enabled ||
        session.submitting.value ||
        session.hasUnknown ||
        session.conflicts.isNotEmpty;
    Widget button(BeakModelAction action, {bool constrained = false}) =>
        OiButton.secondary(
          label: session.model.actionLabelOf(action),
          fullWidth: constrained,
          tooltip: constrained ? session.model.actionLabelOf(action) : null,
          onTap: busy ? null : () => execute(action),
        );
    // Page-frame chrome (`compact` without `iconOnly`) keeps labelled buttons
    // visible in the heading. Only `compactActions` collapses them into a menu.
    if (compact && iconOnly) {
      return OiPopover(
        label: BeakLocalizations.of(context).formMoreActions,
        open: open.value,
        onClose: () => open.value = false,
        alignment: OiFloatingAlignment.bottomEnd,
        anchor: OiButton.icon(
          label: BeakLocalizations.of(context).formMoreActions,
          icon: OiIcons.ellipsis,
          variant: OiButtonVariant.secondary,
          onTap: busy ? null : () => open.value = !open.value,
        ),
        content: Padding(
          padding: const EdgeInsets.all(8),
          child: OiColumn(
            breakpoint: context.breakpoint,
            gap: const OiResponsive<double>(6),
            children: [for (final action in available) button(action)],
          ),
        ),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final action in available)
          IntrinsicWidth(child: button(action, constrained: true)),
      ],
    );
  }
}
