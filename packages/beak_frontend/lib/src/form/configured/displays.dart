part of '../beak_configured_form.dart';

/// Secondary field label used on read surfaces: theme `textSubtle`, small.
class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) =>
      OiLabel.small(label, color: context.colors.textSubtle);
}

/// Stacks a themed field label above a read-only value with clear pairing;
/// without a label the value stands alone.
class _LabeledValue extends StatelessWidget {
  const _LabeledValue({required this.child, this.label});

  final Widget child;
  final String? label;

  @override
  Widget build(BuildContext context) => switch (label) {
    final String label when label.isNotEmpty => OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      gap: const OiResponsive<double>(4),
      children: [_FieldLabel(label), child],
    ),
    _ => child,
  };
}

/// A value calculated from the draft, in the presentation it declares.
class _CalculatedView extends StatelessWidget {
  const _CalculatedView({required this.node, required this.reader});

  final BeakCalculated node;
  final BeakFormReader reader;

  @override
  Widget build(BuildContext context) {
    final label = node.labelBuilder?.call(reader) ?? node.label;
    final description =
        node.subtitle?.call(reader, BeakFormatting.of(context)) ??
        node.description?.call(reader);
    final value = node.value(reader);
    final formatting = BeakFormatting.of(context);
    final text =
        node.display?.call(value, formatting) ??
        formatting.format(value, node.format);
    if (node.presentation == BeakCalculatedPresentation.message) {
      return OiColumn(
        breakpoint: context.breakpoint,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        gap: const OiResponsive<double>(4),
        children: [
          if (label != null) _FieldLabel(label),
          OiSurface(
            color: context.colors.surfaceSubtle,
            borderRadius: context.radius.md,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: OiLabel.body(text, style: node.valueStyle),
            ),
          ),
          if (description != null)
            OiLabel.caption(
              description,
              color: node.descriptionTone.resolve(context),
            ),
        ],
      );
    }
    if (node.presentation == BeakCalculatedPresentation.detail) {
      return OiColumn(
        breakpoint: context.breakpoint,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        gap: const OiResponsive<double>(4),
        children: [
          if (label != null) _FieldLabel(label),
          Row(
            children: [
              if (node.icon != null) ...[
                OiIcon.raw(
                  node.icon,
                  size: 16,
                  color: context.colors.textSubtle,
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: OiLabel.body(
                  text,
                  style:
                      node.valueStyle ??
                      const TextStyle(fontWeight: FontWeight.w500),
                  textAlign: node.textAlign,
                ),
              ),
            ],
          ),
          if (description != null)
            OiLabel.caption(
              description,
              color: node.descriptionTone.resolve(context),
            ),
        ],
      );
    }
    if (node.presentation == BeakCalculatedPresentation.text) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OiLabel.body(
            '${label == null ? '' : '$label: '}$text',
            style: node.valueStyle,
            textAlign: node.textAlign,
          ),
          if (description != null)
            OiLabel.small(
              description,
              textAlign: node.textAlign,
              color: context.colors.textMuted,
            ),
        ],
      );
    }
    return OiColumn(
      breakpoint: context.breakpoint,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      gap: const OiResponsive<double>(6),
      children: [
        if (node.presentation == BeakCalculatedPresentation.checkbox)
          OiCheckbox(value: value == true, label: label, enabled: false)
        else ...[
          if (label != null) OiLabel.body(label),
          OiSurface(
            color: context.colors.surfaceSubtle,
            borderRadius: context.radius.sm,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  if (node.icon != null) ...[
                    OiIcon.decorative(
                      icon: node.icon,
                      size: 16,
                      color: context.colors.textMuted,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(child: OiLabel.body(text, style: node.valueStyle)),
                ],
              ),
            ),
          ),
        ],
        if (description != null)
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: node.presentation == BeakCalculatedPresentation.checkbox
                  ? 24
                  : 0,
            ),
            child: OiLabel.caption(
              description,
              color: context.colors.textMuted,
            ),
          ),
      ],
    );
  }
}

class _FormSummaryView extends StatelessWidget {
  const _FormSummaryView({required this.node, required this.draft});

  final BeakFormSummary node;
  final BeakDraftRecord draft;

  @override
  Widget build(BuildContext context) {
    final reader = BeakFormReader(draft);
    final readers = node.source == null ? [reader] : reader.rows(node.source!);
    final formatting = BeakFormatting.of(context);
    final rows = <Widget>[];
    if (node.title != null) {
      rows.add(
        Padding(
          padding: EdgeInsets.only(
            bottom:
                (node.headingGapInPixels ?? node.gapInPixels) -
                node.gapInPixels,
          ),
          child: OiLabel.variant(
            node.title!,
            variant: OiLabelVariant.bodyStrong,
            style: node.titleStyle,
            color: node.titleColor?.resolve(context),
          ),
        ),
      );
    }
    for (final source in readers) {
      for (final line in node.lines) {
        if (!(line.visibleIf?.call(source) ?? true)) continue;
        if (!line.dependencies.every(source.draft.canReadField)) continue;
        final label = line.labelBuilder?.call(source, formatting) ?? line.label;
        final subtitle = line.subtitle?.call(source, formatting);
        final value =
            line.valueLabel?.call(source, formatting) ??
            formatting.format(line.value(source), line.format);
        if (line.dividerBefore) {
          rows.add(OiDivider(spacing: line.dividerSpacingInPixels));
        }
        rows.add(
          Padding(
            padding: EdgeInsets.only(bottom: line.afterSpacingInPixels),
            child: OiKeyValue(
              label: label,
              value: value,
              direction: Axis.horizontal,
              padding: EdgeInsets.zero,
              valueAtEnd: true,
              crossAxisAlignment: line.valueAlignment,
              valueMaxWidthFraction: line.valueCaption == null ? .5 : .75,
              labelWidget: OiColumn(
                breakpoint: context.breakpoint,
                crossAxisAlignment: CrossAxisAlignment.start,
                gap: OiResponsive<double>(line.subtitleGapInPixels),
                children: [
                  OiLabel.variant(
                    label,
                    variant: line.emphasized
                        ? OiLabelVariant.bodyStrong
                        : OiLabelVariant.body,
                    style: line.labelStyle,
                    color: line.emphasized
                        ? null
                        : node.labelColor?.resolve(context),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty)
                    OiLabel.variant(
                      subtitle,
                      variant: OiLabelVariant.small,
                      style: line.subtitleStyle,
                      color: context.colors.textMuted,
                    ),
                ],
              ),
              valueWidget: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (line.valueCaption?.call(source, formatting)
                      case final caption?)
                    OiLabel.caption(caption, color: context.colors.textMuted),
                  OiLabel.variant(
                    value,
                    textAlign: TextAlign.end,
                    variant: line.emphasized
                        ? OiLabelVariant.bodyStrong
                        : OiLabelVariant.body,
                    style: line.valueStyle,
                  ),
                ],
              ),
            ),
          ),
        );
      }
    }
    return Align(
      alignment: node.alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: node.maxWidthInPixels ?? double.infinity,
        ),
        child: OiColumn(
          breakpoint: context.breakpoint,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          gap: OiResponsive<double>(node.gapInPixels),
          children: rows,
        ),
      ),
    );
  }
}

class _FormMetricsView extends StatelessWidget {
  const _FormMetricsView({required this.node, required this.draft});
  final BeakFormMetrics node;
  final BeakDraftRecord draft;

  @override
  Widget build(BuildContext context) {
    if (node.metrics.isEmpty) return const SizedBox.shrink();
    final formatting = BeakFormatting.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final card = context.components.card;
        final available = math.max(
          0.0,
          constraints.maxWidth - 2 * (card?.borderWidth ?? 1),
        );
        final columns = (available / node.minColumnWidthInPixels).floor().clamp(
          1,
          node.metrics.length,
        );
        return OiSurface(
          shadow: node.inset ? null : card?.shadow,
          color: node.inset
              ? context.colors.surfaceSubtle
              : card?.backgroundColor,
          borderRadius: node.inset
              ? context.radius.md
              : card?.borderRadius ?? context.radius.md,
          border: node.inset
              ? null
              : OiBorderStyle.solid(
                  card?.borderColor ?? context.colors.border,
                  card?.borderWidth ?? 1,
                ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var start = 0; start < node.metrics.length; start += columns)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (
                        var i = start;
                        i < math.min(start + columns, node.metrics.length);
                        i++
                      )
                        Expanded(
                          flex: node.metrics[i].flex,
                          child: Container(
                            padding: node.padding,
                            decoration: BoxDecoration(
                              border: Border(
                                left: i % columns == 0
                                    ? BorderSide.none
                                    : BorderSide(
                                        color: context.colors.borderSubtle,
                                      ),
                                top: i < columns
                                    ? BorderSide.none
                                    : BorderSide(
                                        color: context.colors.borderSubtle,
                                      ),
                              ),
                            ),
                            child: OiColumn(
                              breakpoint: context.breakpoint,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              gap: OiResponsive<double>(node.gapInPixels),
                              children: [
                                OiLabel.caption(
                                  node.metrics[i].labelBuilder?.call(
                                        BeakFormReader(draft),
                                        formatting,
                                      ) ??
                                      node.metrics[i].label,
                                ),
                                OiLabel.variant(
                                  formatting.format(
                                    node.metrics[i].value(
                                      BeakFormReader(draft),
                                    ),
                                    node.metrics[i].format,
                                  ),
                                  variant: OiLabelVariant.bodyStrong,
                                  style: node.metrics[i].valueStyle,
                                  maxLines: 2,
                                ),
                                if ((node.metrics[i].subtitle?.call(
                                          BeakFormReader(draft),
                                          formatting,
                                        ) ??
                                        node.metrics[i].description)
                                    case final String description)
                                  OiLabel.caption(description),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FormHeaderView extends HookWidget {
  const _FormHeaderView({required this.node, required this.draft});
  final BeakFormHeader node;
  final BeakDraftRecord draft;

  @override
  Widget build(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_FormCommandScope>();
    final session = draft.session;
    final saving = useState(false);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: OiRow(
        breakpoint: context.breakpoint,
        gap: const OiResponsive<double>(12),
        children: [
          if (node.showClose)
            OiButton.icon(
              label: BeakLocalizations.of(context).close,
              icon: OiIcons.x,
              onTap: scope?.onClose == null || session.submitting.value
                  ? null
                  : () async {
                      if (await beakConfirmFormExit(
                            context,
                            session: session,
                          ) &&
                          context.mounted) {
                        scope!.onClose!();
                      }
                    },
            ),
          if (node.showClose)
            SizedBox(
              height: 24,
              child: OiDivider(
                axis: Axis.vertical,
                color: context.colors.borderSubtle,
              ),
            ),
          Expanded(
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OiLabel.h4(node.title),
                if (node.description != null)
                  OiLabel.caption(node.description!),
                if (node.showDraftSavedAt && session.draftSavedAt != null)
                  OiLabel.caption(
                    BeakLocalizations.of(context).formDraftSavedAt(
                      BeakFormatting.of(context).time(session.draftSavedAt!),
                    ),
                  ),
              ],
            ),
          ),
          if (node.showDraftAction && session.drafts != null)
            OiButton.secondary(
              size: OiButtonSize.small,
              label: saving.value
                  ? BeakLocalizations.of(context).formSavingDraft
                  : BeakLocalizations.of(context).formSaveDraft,
              onTap:
                  saving.value ||
                      session.submitting.value ||
                      session.hasUnknown ||
                      session.hasStoredDraft
                  ? null
                  : () async {
                      saving.value = true;
                      await session.persistDraft();
                      if (!context.mounted) return;
                      saving.value = false;
                    },
            ),
        ],
      ),
    );
  }
}

/// A notice computed from the draft: a banner, or a plain tinted line.
class _FormNoticeView extends StatelessWidget {
  const _FormNoticeView({required this.notice, required this.reader});

  final BeakFormNotice notice;
  final BeakFormReader reader;

  @override
  Widget build(BuildContext context) {
    final state = reader;
    final message = notice.message(state);
    final title = notice.titleBuilder?.call(state) ?? notice.title;
    if (notice.plain) {
      final color = notice.tone.resolve(context);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OiIcon.decorative(
            icon:
                notice.icon ??
                (notice.tone == BeakColor.warning ||
                        notice.tone == BeakColor.error
                    ? OiIcons.triangleAlert
                    : OiIcons.info),
            size: 16,
            color: color,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: OiLabel.small(
              title == null ? message : '$title: $message',
              color: color,
            ),
          ),
        ],
      );
    }
    final caption = notice.caption?.call(state);
    final annotation = caption == null
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (notice.captionIcon != null) ...[
                OiIcon.decorative(
                  icon: notice.captionIcon,
                  size: 12,
                  color: context.colors.textMuted,
                ),
                const SizedBox(width: 4),
              ],
              OiLabel.caption(caption, color: context.colors.textMuted),
            ],
          );
    return switch (notice.tone) {
      BeakColor.warning => OiBanner.warning(
        title: title,
        inlineTitle: notice.inline,
        icon: notice.icon,
        message: message,
        dismissible: false,
        trailing: annotation,
      ),
      BeakColor.error => OiBanner.error(
        title: title,
        inlineTitle: notice.inline,
        icon: notice.icon,
        message: message,
        dismissible: false,
        trailing: annotation,
      ),
      BeakColor.success => OiBanner.success(
        title: title,
        inlineTitle: notice.inline,
        icon: notice.icon,
        message: message,
        dismissible: false,
        trailing: annotation,
      ),
      BeakColor.muted => OiBanner.neutral(
        title: title,
        inlineTitle: notice.inline,
        icon: notice.icon,
        message: message,
        dismissible: false,
        trailing: annotation,
      ),
      _ => OiBanner.info(
        title: title,
        inlineTitle: notice.inline,
        icon: notice.icon,
        message: message,
        dismissible: false,
        trailing: annotation,
      ),
    };
  }
}

class _ProgressView extends StatelessWidget {
  const _ProgressView({required this.node, required this.draft});
  final BeakFormProgress<Enum> node;
  final BeakDraftRecord draft;

  @override
  Widget build(BuildContext context) {
    final column = node.field.column;
    if (column is! BeakEnumColumn<Enum>) {
      throw const BeakConfigurationException(
        'Workflow progress requires an enum column.',
      );
    }
    final steps = node.steps;
    final states =
        steps?.map((step) => step.state).toList() ??
        node.states ??
        column.values;
    final stored = node.field.ownerRecord(draft.snapshot)?[node.field.key]?.raw;
    final state =
        draft.read(node.field) ?? (stored == null ? node.initialState : null);
    final current = node.planned || state == null ? -1 : states.indexOf(state);
    if (states.isEmpty || (current < 0 && !node.planned)) {
      return renderBeakField(
        context,
        field: node.field,
        record: draft.snapshot,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => OiStepper(
        totalSteps: states.length,
        currentStep: current,
        labelStyle: node.labelStyle,
        timeline: node.timeline,
        stepLabels:
            steps
                ?.map(
                  (step) =>
                      step.labelBuilder?.call(BeakFormReader(draft)) ??
                      step.label,
                )
                .toList() ??
            states.map((state) => column.labelFor(state!)).toList(),
        stepDetails: steps == null
            ? null
            : [
                for (final step in steps)
                  OiColumn(
                    breakpoint: context.breakpoint,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    gap: OiResponsive<double>(node.contextSpacingInPixels),
                    children: [
                      if (step.details case final template?)
                        BeakRecordTemplateView(
                          template: template,
                          draft: draft,
                          titleVariant: OiLabelVariant.caption,
                        ),
                      if (step.context case final template?)
                        if (step.contextInset)
                          OiSurface(
                            color: context.colors.surfaceSubtle,
                            borderRadius: context.radius.sm,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: BeakRecordTemplateView(
                              template: template,
                              draft: draft,
                            ),
                          )
                        else
                          BeakRecordTemplateView(
                            template: template,
                            draft: draft,
                          ),
                    ],
                  ),
              ],
        completedColor: steps == null ? null : context.colors.primary.base,
        currentOutlined: steps != null,
        indicatorSize: steps == null ? 28 : 24,
        completedSteps: {for (var i = 0; i < current; i++) i},
        style: constraints.maxWidth < 560
            ? OiStepperStyle.vertical
            : OiStepperStyle.horizontal,
      ),
    );
  }
}
