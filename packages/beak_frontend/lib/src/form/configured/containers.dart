part of '../beak_configured_form.dart';

class _FormCard extends HookWidget {
  const _FormCard({
    required this.card,
    required this.draft,
    required this.readOnly,
  });
  final BeakCard card;
  final BeakDraftRecord draft;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final collapsed = useState(!card.initiallyExpanded);
    useEffect(() {
      if (_errorsIn(card, draft) > 0) collapsed.value = false;
      return null;
    }, [draft.validationEpoch]);
    final content = OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      gap: OiResponsive<double>(card.gapInPixels),
      children: [
        if (card.presentation != BeakCardPresentation.plain)
          if (card.description case final String description)
            OiLabel.body(description),
        for (final child in card.children)
          if (draft.visible(child))
            _FormNodeView(node: child, draft: draft, readOnly: readOnly),
      ],
    );
    if (card.presentation == BeakCardPresentation.plain) {
      if (card.collapsible) {
        return OiDisclosure(
          title: card.titleIn(context) ?? BeakLocalizations.of(context).details,
          headerPadding:
              card.disclosurePadding ?? const EdgeInsets.symmetric(vertical: 8),
          description: card.headerSubtitle == null
              ? card.description
              : draft.canRead(card.headerSubtitle!)
              ? BeakFormatting.of(context).format(
                  card.headerSubtitle!.read(draft),
                  card.headerSubtitle!.format ?? BeakValueFormat.text,
                )
              : null,
          expanded: !collapsed.value,
          onChanged: (value) => collapsed.value = !value,
          child: content,
        );
      }
      return OiColumn(
        breakpoint: context.breakpoint,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        gap: const OiResponsive<double>(12),
        children: [
          if (card.titleIn(context) case final title?) OiLabel.h4(title),
          if (card.description case final description?)
            OiLabel.body(description),
          content,
        ],
      );
    }
    Widget? metadata(BeakValueBinding<Object>? binding) =>
        binding == null || !draft.canRead(binding)
        ? null
        : BeakRecordTemplateView(
            template: BeakRecordTemplate(title: binding),
            draft: draft,
            titleVariant: OiLabelVariant.caption,
          );
    return OiCard(
      padding: card.padding,
      subtitle: metadata(card.headerSubtitle),
      trailing: metadata(card.headerTrailing),
      collapseLeading: card.collapseLeading,
      headerGap: card.headerGapInPixels,
      title: card.titleIn(context) == null
          ? null
          : OiLabel.variant(
              card.titleIn(context)!,
              variant: card.collapseLeading
                  ? OiLabelVariant.bodyStrong
                  : OiLabelVariant.h4,
            ),
      label: card.titleIn(context),
      collapsible: card.collapsible,
      collapsed: collapsed.value,
      onCollapsedChanged: (value) => collapsed.value = value,
      child: content,
    );
  }
}

class _FormTabs extends HookWidget {
  const _FormTabs({
    required this.tabs,
    required this.draft,
    required this.readOnly,
    this.sharedIndex,
    this.headerOnly = false,
    this.bodyOnly = false,
  });
  final ValueNotifier<int>? sharedIndex;
  final bool headerOnly, bodyOnly;
  final BeakTabs tabs;
  final BeakDraftRecord draft;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final localIndex = useState(tabs.initialIndex);
    final selected = sharedIndex ?? localIndex;
    final visible = tabs.tabs
        .where((tab) => tab.visibleIf?.call(BeakFormReader(draft)) != false)
        .toList();

    useEffect(() {
      final invalid = visible.indexWhere((tab) => _errorsIn(tab, draft) > 0);
      if (invalid >= 0) selected.value = invalid;
      return null;
    }, [draft.validationEpoch]);
    if (visible.isEmpty) return const SizedBox.shrink();
    final index = selected.value.clamp(0, visible.length - 1);
    return OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      gap: const OiResponsive<double>(20),
      children: [
        if (!bodyOnly)
          OiTabs(
            tabs: [
              for (final tab in visible)
                OiTabItem(
                  label: tab.titleIn(context),
                  icon: tab.icon,
                  badge: !tab.showValidationBadge || _errorsIn(tab, draft) == 0
                      ? switch (tab.badge) {
                          final badge? when draft.canRead(badge) => badge.read(
                            draft,
                          ),
                          _ => null,
                        }
                      : _errorsIn(tab, draft),
                ),
            ],
            selectedIndex: index,
            onSelected: (index) => selected.value = index,
            scrollable: true,
          ),
        if (!headerOnly)
          Stack(
            children: [
              for (var i = 0; i < visible.length; i++)
                Offstage(
                  key: ValueKey(visible[i]),
                  offstage: i != index,
                  child: TickerMode(
                    enabled: i == index,
                    child: ExcludeFocus(
                      excluding: i != index,
                      child: _FormNodeView(
                        node: visible[i],
                        draft: draft,
                        readOnly: readOnly,
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
