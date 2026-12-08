part of '../beak_configured_form.dart';

/// A read-only summary of earlier wizard answers with a link back to the
/// step that collected them.
class _ReviewSectionView extends StatelessWidget {
  const _ReviewSectionView({required this.section, required this.draft});

  final BeakReviewSection section;
  final BeakDraftRecord draft;

  @override
  Widget build(BuildContext context) {
    final target = section.stepIndex;
    final session = draft.session;
    final strings = BeakLocalizations.of(context);
    final heading = OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.start,
      gap: const OiResponsive<double>(4),
      children: [
        OiLabel.variant(
          section.title,
          variant: OiLabelVariant.h4,
          style: section.titleStyle,
        ),
        if (target != null && target >= 0 && target < session.steps.length)
          OiTappable(
            semanticLabel: strings.formEditNamed(section.title),
            onTap: draft.isInteractive(section)
                ? () => session.goToStep(target)
                : null,
            child: SizedBox(
              height: 20,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OiIcon.raw(
                    OiIcons.pencil,
                    size: 14,
                    color: context.colors.primary.base,
                  ),
                  const SizedBox(width: 6),
                  OiLabel.body(
                    strings.edit,
                    color: context.colors.primary.base,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
    final content = Padding(
      padding: section.contentPadding,
      child: OiColumn(
        breakpoint: context.breakpoint,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        gap: const OiResponsive<double>(12),
        children: [
          for (final child in section.children)
            if (draft.visible(child))
              _FormNodeView(node: child, draft: draft, readOnly: true),
        ],
      ),
    );
    return OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      gap: OiResponsive<double>(section.dividerSpacingInPixels),
      children: [
        Padding(
          padding: section.padding,
          child: LayoutBuilder(
            builder: (context, constraints) => constraints.maxWidth >= 600
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 160, child: heading),
                      const SizedBox(width: 24),
                      Expanded(child: content),
                    ],
                  )
                : OiColumn(
                    breakpoint: context.breakpoint,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    gap: const OiResponsive<double>(12),
                    children: [heading, content],
                  ),
          ),
        ),
        if (section.divider) OiDivider(color: context.colors.borderSubtle),
      ],
    );
  }
}

class _FormNodeView extends HookWidget {
  const _FormNodeView({
    required this.node,
    required this.draft,
    required this.readOnly,
    this.sharedTabs,
    this.sharedTabIndex,
  });
  final BeakTabs? sharedTabs;
  final ValueNotifier<int>? sharedTabIndex;
  final BeakFormNode node;
  final BeakDraftRecord draft;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final reader = BeakFormReader(draft);
    if (!draft.visible(node)) return const SizedBox.shrink();
    List<Widget> children(BeakFormLayout node) => [
      for (final child in node.children)
        if (draft.visible(child))
          _FormNodeView(
            node: child,
            draft: draft,
            readOnly: readOnly,
            sharedTabs: sharedTabs,
            sharedTabIndex: sharedTabIndex,
          ),
    ];
    return switch (node) {
      BeakFormDivider() => OiDivider(color: context.colors.borderSubtle),
      final BeakModeLayout modes => _FormNodeView(
        node: readOnly ? modes.read : modes.edit,
        draft: draft,
        readOnly: readOnly,
      ),
      final BeakTabs tabs => _FormTabs(
        tabs: tabs,
        draft: draft,
        readOnly: readOnly,
        sharedIndex: identical(tabs, sharedTabs) ? sharedTabIndex : null,
        bodyOnly: identical(tabs, sharedTabs),
      ),
      final BeakReviewSection section => _ReviewSectionView(
        section: section,
        draft: draft,
      ),
      final BeakSection section => OiColumn(
        breakpoint: context.breakpoint,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        gap: OiResponsive<double>(section.gapInPixels),
        children: [
          if (section.divider)
            Padding(
              padding: EdgeInsets.only(bottom: section.dividerSpacingInPixels),
              child: OiDivider(color: context.colors.borderSubtle),
            ),
          OiColumn(
            breakpoint: context.breakpoint,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            gap: OiResponsive<double>(section.headingGapInPixels),
            children: [
              LayoutBuilder(
                builder: (context, sectionConstraints) => Row(
                  children: [
                    Expanded(
                      child: OiLabel.variant(
                        section.title,
                        variant:
                            context
                                    .dependOnInheritedWidgetOfExactType<
                                      _FormRegionScope
                                    >()
                                    ?.compactHeadings ==
                                true
                            ? OiLabelVariant.h4
                            : OiLabelVariant.h2,
                        style: section.titleStyle,
                        color: section.titleColor?.resolve(context),
                      ),
                    ),
                    if (section.trailing != null) ...[
                      const SizedBox(width: 12),
                      IntrinsicWidth(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: sectionConstraints.maxWidth * .6,
                          ),
                          child: BeakRecordTemplateView(
                            template: BeakRecordTemplate(
                              title: section.trailing!,
                            ),
                            draft: draft,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (section.description case final String description)
                OiLabel.body(
                  description,
                  style: section.descriptionStyle,
                  color: context.colors.textMuted,
                ),
            ],
          ),
          ...children(section),
        ],
      ),
      final BeakCard card => _FormCard(
        card: card,
        draft: draft,
        readOnly: readOnly,
      ),
      final BeakRow columns => Padding(
        padding: columns.padding,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final count = constraints.maxWidth.isFinite
                ? ((constraints.maxWidth + columns.gapInPixels) /
                          (columns.minColumnWidthInPixels +
                              columns.gapInPixels))
                      .floor()
                      .clamp(1, columns.columns)
                : columns.columns;
            final items = children(columns);
            if (columns.columnWidths.isNotEmpty && count >= items.length) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var index = 0; index < items.length; index++) ...[
                    if (index > 0) SizedBox(width: columns.gapInPixels),
                    if (index < columns.columnWidths.length &&
                        columns.columnWidths[index] != null)
                      SizedBox(
                        width: columns.columnWidths[index],
                        child: items[index],
                      )
                    else
                      Expanded(child: items[index]),
                  ],
                ],
              );
            }
            return OiGrid(
              breakpoint: context.breakpoint,
              columns: OiResponsive<int>(count),
              gap: OiResponsive<double>(columns.gapInPixels),
              children: items,
            );
          },
        ),
      ),
      final BeakFormLayout layout => OiColumn(
        breakpoint: context.breakpoint,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        gap: OiResponsive<double>(layout.gapInPixels),
        children: children(layout),
      ),
      final BeakFormHeader header => _FormHeaderView(
        node: header,
        draft: draft,
      ),
      final BeakFormMetrics metrics => _FormMetricsView(
        node: metrics,
        draft: draft,
      ),
      final BeakFormSummary summary => _FormSummaryView(
        node: summary,
        draft: draft,
      ),
      final BeakFormNotice notice => _FormNoticeView(
        notice: notice,
        reader: reader,
      ),
      final BeakFormPlaceholder placeholder => OiHatchPlaceholder(
        label: placeholder.label,
        height: placeholder.heightInPixels,
        child: placeholder.template == null
            ? null
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: BeakRecordTemplateView(
                  template: placeholder.template!,
                  draft: draft,
                ),
              ),
      ),
      final BeakFormCapacity capacity => OiCapacityIndicator(
        label: capacity.label,
        subtitle: capacity.subtitle,
        showValue: capacity.showValue,
        showLabel: capacity.showLabel,
        height: capacity.heightInPixels,
        gap: capacity.gapInPixels,
        labelStyle: capacity.labelStyle,
        valueStyle: capacity.valueStyle,
        caption: capacity.caption?.call(reader, BeakFormatting.of(context)),
        value: capacity.value(reader) ?? 0,
        max: capacity.max(reader) ?? 0,
        warningThreshold: capacity.warningThreshold,
        warningText: capacity.warningText,
        valueLabel:
            capacity.valueLabel?.call(reader, BeakFormatting.of(context)) ??
            '${BeakFormatting.of(context).format(capacity.value(reader), capacity.format)} / ${BeakFormatting.of(context).format(capacity.max(reader), capacity.format)}',
      ),
      final BeakFormProgress<Enum> progress => _ProgressView(
        node: progress,
        draft: draft,
      ),
      BeakFormTimeline(
        :final field,
        :final title,
        :final time,
        :final description,
        :final compact,
        :final messages,
        :final emphasizeMentions,
        :final inlineTime,
        :final actor,
        :final messageIdentity,
        :final columns,
      ) =>
        BeakRecordTimeline(
          entries: draft.read(field) ?? const [],
          title: title,
          time: time,
          description: description,
          compact: compact,
          messages: messages,
          emphasizeMentions: emphasizeMentions,
          inlineTime: inlineTime,
          actor: actor,
          messageIdentity: messageIdentity,
          columns: columns,
        ),
      final BeakRelationAdd add => _RelationAddAction(
        node: add,
        draft: draft,
        readOnly: readOnly,
      ),
      final BeakFormLinks links => _FormLinks(node: links, draft: draft),
      final BeakFormActionInput input => _InlineActionInput(
        input: input,
        draft: draft,
        readOnly: readOnly,
      ),
      BeakFormActions(:final actions, :final page) =>
        page
            ? const SizedBox.shrink()
            : _ModelActions(
                draft: draft,
                actions: actions,
                enabled: draft.enabled(node),
              ),
      BeakFormTemplate(:final template) => BeakRecordTemplateView(
        template: template,
        draft: draft,
      ),
      final BeakInput<Object> input => _MarkedField(
        draft: draft,
        field: input.field,
        readOnly: readOnly || input.readOnly || !draft.enabled(input),
        child: _ScalarInput(input: input, draft: draft, readOnly: readOnly),
      ),
      final BeakRelationInput input => _MarkedField(
        draft: draft,
        field: input.field,
        readOnly: readOnly || !draft.enabled(input),
        child: _RelationInput(input: input, draft: draft, readOnly: readOnly),
      ),
      final BeakGallery gallery => BeakGalleryView(
        gallery: gallery,
        draft: draft,
        readOnly: readOnly,
        fieldBuilder: (node, row, locked) =>
            _FormNodeView(node: node, draft: row, readOnly: locked),
      ),
      final BeakFormLock lock => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OiButton.secondary(
            label: lock.label,
            enabled: false,
            icon: lock.icon ?? OiIcons.lockKeyhole,
            size: OiButtonSize.small,
            onTap: null,
          ),
          if (lock.description case final description?) ...[
            const SizedBox(height: 6),
            OiLabel.caption(description, color: context.colors.textMuted),
          ],
        ],
      ),
      final BeakRelationTable table => _RelationTable(
        table: table,
        draft: draft,
        readOnly: readOnly,
      ),
      final BeakCalculated calculated => _CalculatedView(
        node: calculated,
        reader: reader,
      ),
      BeakFormWidget(:final builder, :final showOnRead) =>
        readOnly && !showOnRead
            ? const SizedBox.shrink()
            : BeakDraftScope(
                draft: draft,
                readOnly: readOnly,
                enabled: !readOnly && draft.isInteractive(node),
                child: Builder(builder: (context) => builder(context, draft)),
              ),
    };
  }
}

class _FormRegionScope extends InheritedWidget {
  const _FormRegionScope({required this.compactHeadings, required super.child});
  final bool compactHeadings;
  @override
  bool updateShouldNotify(_FormRegionScope oldWidget) =>
      compactHeadings != oldWidget.compactHeadings;
}
