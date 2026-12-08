part of '../beak_block_host.dart';

/// Fetches a [BeakMetricBlock]'s aggregate (and optional prior period)
/// through the panel's data source and renders it on an `OiCard`, with a
/// delta against the prior period and progress towards the target.
///
/// Loading and failures are explicit, a failed load can be retried, and
/// writes to the aggregated tables refetch the numbers.
class _BeakMetricBlockView extends HookWidget {
  const _BeakMetricBlockView({required this.block});

  final BeakMetricBlock block;

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:metricState]
    final dataSource = beakDependencies(context)<BeakDataSource>();
    final priorTable = block.previous?.table;
    final priorRevision = useBeakDataRevision(
      priorTable == null || priorTable == block.aggregate.table
          ? null
          : dataSource,
      table: priorTable,
    );
    // Both numbers come from one guarded read: a failure of either is the
    // metric's failure, and a write to either table reads both again.
    final metric = useBeakRead<({num value, num? previous})?>(
      () => BeakResourceRepository(dataSource).run(
        () async => (
          value: await dataSource.aggregate(block.aggregate),
          previous: switch (block.previous) {
            final BeakAggregateSpec prior => await dataSource.aggregate(prior),
            null => null,
          },
        ),
      ),
      initial: null,
      keys: [dataSource, block.aggregate, block.previous, priorRevision],
      source: dataSource,
      table: block.aggregate.table,
    );
    // --8<-- [end:metricState]

    final strings = BeakLocalizations.of(context);
    final formatting = BeakFormatting.of(context);
    final colors = context.colors;
    final semantic = context.theme.resolvedSemanticColors;
    final route = block.route;
    return OiCard(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
      color: block.featured ? semantic.highlight.soft : null,
      onTap: route == null ? null : () => context.go(route),
      label: block.label,
      child: OiColumn(
        breakpoint: context.breakpoint,
        gap: const OiResponsive<double>(8),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: OiLabel.body(
                  block.label,
                  color: colors.textMuted,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (block.icon case final IconData icon) ...[
                const SizedBox(width: 12),
                BeakToneTile(icon: icon, tone: BeakColor.muted),
              ],
            ],
          ),
          if (metric.isLoading && metric.data == null)
            Semantics(
              label: strings.loading,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Container(
                  width: 96,
                  height: 32,
                  decoration: BoxDecoration(
                    color: semantic.surfaces.well,
                    borderRadius: context.radius.sm,
                  ),
                ),
              ),
            )
          else if (metric.failure case final BeakException failure) ...[
            OiLabel.small(strings.errorMessage(failure)),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OiButton.ghost(
                label: strings.retry,
                size: OiButtonSize.small,
                onTap: metric.retry,
              ),
            ),
          ] else if (metric.data case (:final value, :final previous)) ...[
            _value(context, formatting, _formatted(formatting, value)),
            if (previous case final num prior when prior != 0)
              _delta(context, formatting, (value - prior) / prior.abs())
            else if (block.caption case final String caption)
              OiLabel.caption(caption, color: colors.textMuted),
            if (block.target case final num target when target > 0)
              OiProgress.linear(
                value: (value / target).clamp(0, 1).toDouble(),
                label:
                    '${_formatted(formatting, value)} / '
                    '${_formatted(formatting, target)}',
              ),
          ],
        ],
      ),
    );
  }

  /// The figure at 28/32 with equal-width digits; the decimals of an amount
  /// step back into subtle ink, so the whole units read first.
  Widget _value(BuildContext context, BeakFormatting formatting, String text) {
    // The theme's large-figure role, the one a donut's center value uses.
    final base =
        (context.components.chart?.centerValueStyle ?? context.textTheme.h2)
            .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final separator = formatting.decimalSeparator;
    final match = RegExp(
      '${RegExp.escape(separator)}\\d+\$',
    ).firstMatch(text.trimRight());
    final decimals =
        block.format == BeakValueFormat.currency &&
        match != null &&
        block.unit == null;
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: decimals ? text.substring(0, match.start) : text),
          if (decimals)
            TextSpan(
              text: text.substring(match.start),
              style: TextStyle(color: context.colors.textSubtle),
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  /// [value] in the block's display format followed by its unit, scaling
  /// minor units first.
  ///
  /// Integral minor units stay exact as a [BeakDecimal] for number and
  /// currency, the formats that render one; a percentage takes the scaled
  /// rate.
  String _formatted(BeakFormatting formatting, num value) {
    final Object display = switch ((block.minorUnits, value, block.format)) {
      (false, _, _) => value,
      (
        true,
        final int units,
        BeakValueFormat.number || BeakValueFormat.currency,
      ) =>
        BeakDecimal(units, scale: block.scale),
      _ => value / math.pow(10, block.scale),
    };
    final text = formatting.format(display, block.format);
    return switch (block.unit) {
      final String unit => '$text $unit',
      null => text,
    };
  }

  /// The signed percentage change, to one decimal, in the success or danger
  /// ink with a direction arrow, followed by
  /// [BeakMetricBlock.comparisonLabel].
  Widget _delta(BuildContext context, BeakFormatting formatting, num change) {
    final text =
        '${change > 0
            ? '+'
            : change < 0
            ? '−'
            : ''}'
        '${formatting.percent(change.abs(), precision: 1)}';
    final muted = context.colors.textMuted;
    final color = change == 0
        ? muted
        : change > 0
        ? context.colors.success.base
        : context.colors.error.base;
    return Row(
      children: [
        if (change != 0) ...[
          OiIcon.decorative(
            icon: change > 0 ? OiIcons.arrowUpRight : OiIcons.arrowDownRight,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 4),
        ],
        OiLabel.caption(text, color: color),
        if (block.comparisonLabel case final String comparison) ...[
          const SizedBox(width: 4),
          Flexible(
            child: OiLabel.caption(
              comparison,
              color: muted,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }
}
