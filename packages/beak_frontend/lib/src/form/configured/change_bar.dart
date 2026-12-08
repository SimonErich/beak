part of '../beak_configured_form.dart';

/// The pinned bar of an edited draft: the change count and summary, the
/// fields that need attention, and Discard and Save.
class _ChangeBar extends StatelessWidget {
  const _ChangeBar({required this.flow});

  final _FormFlow flow;

  @override
  Widget build(BuildContext context) => OiSurface(
    color: context.colors.surface,
    shadow: context.shadows.lg,
    borderRadius: context.radius.lg,
    padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 760;
        final summary = _ChangeSummary(flow: flow, compact: compact);
        final issue = flow.session.validationIssueCount == 0
            ? null
            : _IssueLink(flow: flow);
        final controls = Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: [
            OiButton.secondary(
              label: BeakLocalizations.of(context).formDiscardChanges,
              onTap: flow.idle ? flow.discard : null,
            ),
            OiButton.primary(
              label:
                  flow.form.submitLabel ?? BeakLocalizations.of(context).save,
              onTap: flow.canSubmit ? flow.finish : null,
            ),
          ],
        );
        if (!compact) {
          return Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(child: summary),
                    if (issue != null) ...[const SizedBox(width: 12), issue],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              controls,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            summary,
            const SizedBox(height: 6),
            OiLabel.caption(
              flow.session.reviewChangeSummary,
              color: context.colors.textMuted,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [?issue, controls],
            ),
          ],
        );
      },
    ),
  );
}

/// The change count with its marker and, when wide, the one-line summary.
class _ChangeSummary extends StatelessWidget {
  const _ChangeSummary({required this.flow, required this.compact});

  final _FormFlow flow;
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ExcludeSemantics(
        child: SizedBox.square(
          dimension: 8,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.colors.primary.base,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Flexible(
        child: OiLabel.body(
          BeakLocalizations.of(
            context,
          ).formUnsavedChanges(flow.session.reviewChangeCount),
          style: const TextStyle(fontWeight: FontWeight.w500),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      if (compact)
        const Spacer()
      else ...[
        const SizedBox(width: 12),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: OiLabel.caption(
              flow.session.reviewChangeSummary,
              color: context.colors.textMuted,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    ],
  );
}

/// The count of fields that need attention; tapping it reveals the first.
class _IssueLink extends StatelessWidget {
  const _IssueLink({required this.flow});

  final _FormFlow flow;

  @override
  Widget build(BuildContext context) {
    final message = BeakLocalizations.of(
      context,
    ).formFieldsNeedAttention(flow.session.validationIssueCount);
    final error = context.colors.error.base;
    return OiTappable(
      semanticLabel: message,
      onTap: flow.revealIssues,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          OiIcon.raw(OiIcons.circleAlert, size: 14, color: error),
          const SizedBox(width: 4),
          Flexible(child: OiLabel.caption(message, color: error)),
        ],
      ),
    );
  }
}
