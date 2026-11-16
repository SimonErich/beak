part of '../beak_block_host.dart';

class _BeakSummaryBlockView extends StatelessWidget {
  const _BeakSummaryBlockView({required this.block});
  final BeakSummaryBlock block;
  @override
  Widget build(BuildContext context) {
    final controller = BeakQueryScope.maybeOf(context);
    return SignalBuilder(
      builder: (_) {
        final inherited = switch (block.scope) {
          BeakSummaryScope.active => controller?.query,
          BeakSummaryScope.base => controller?.base,
          BeakSummaryScope.standalone => null,
        };
        return _SummaryQueryView(
          block: block,
          query: inherited == null
              ? block.query
              : block.query.withQuery(inherited),
        );
      },
    );
  }
}

class _SummaryQueryView extends HookWidget {
  const _SummaryQueryView({required this.block, required this.query});
  final BeakSummaryBlock block;
  final BeakSummarySpec query;
  @override
  Widget build(BuildContext context) {
    final dependencies = beakDependencies(context);
    final source = dependencies<BeakDataSource>();
    final groupColumn = switch (query.groupByKey) {
      final String key when dependencies.isRegistered<BeakModelRegistry>() =>
        dependencies<BeakModelRegistry>()
            .byTable(query.table)
            ?.columnByKey(key),
      _ => null,
    };
    final revision = useBeakDataRevision(source, table: query.table);
    final attempt = useState(0);
    final table = useState(false);
    final result = useState<BeakSummaryResult?>(null);
    final error = useState<BeakException?>(null);
    final loading = useState(true);
    final groupNames = _useGroupNames(
      context,
      block.groupRelation,
      result.value?.rows ?? const [],
    );
    useEffect(() {
      var current = true;
      loading.value = true;
      error.value = null;
      BeakResourceRepository(source)
          .run(() async {
            if (source case final BeakSummaryDataSource summaries) {
              return summaries.summary(query);
            }
            throw const BeakConfigurationException(
              'This source does not support grouped summaries.',
            );
          })
          .then((response) {
            if (!current) return;
            switch (response) {
              case BeakOk(:final value):
                result.value = value;
              case BeakErr(error: final failure):
                error.value = failure;
            }
            loading.value = false;
          });
      return () => current = false;
    }, [source, jsonEncode(query.toJson()), revision, attempt.value]);
    final strings = BeakLocalizations.of(context);
    if (error.value case final BeakException failure) {
      return OiCard(
        title: OiLabel.h4(block.title),
        child: OiEmptyState.error(
          description: strings.errorMessage(failure),
          actionLabel: strings.retry,
          onAction: () => attempt.value++,
        ),
      );
    }
    if (loading.value) {
      return OiCard(
        title: block.presentation == BeakSummaryPresentation.strip
            ? null
            : OiLabel.h4(block.title),
        padding: block.presentation == BeakSummaryPresentation.strip
            ? EdgeInsets.zero
            : null,
        child: SizedBox(
          height: block.presentation == BeakSummaryPresentation.strip
              ? 56
              : block.heightInPixels,
          child: const Center(child: OiProgress.circular(indeterminate: true)),
        ),
      );
    }
    final summary = result.value;
    if (summary == null || summary.rows.isEmpty) {
      return OiCard(
        title: OiLabel.h4(block.title),
        child: OiLabel.caption(strings.noRecords),
      );
    }
    final formatting = BeakFormatting.of(context);
    // Each row's presentation, worked out once per build.
    final styles = {
      for (final row in summary.rows) row: block.groupStyle?.call(row),
    };
    BeakSummaryGroupStyle? styleOf(BeakSummaryRow row) => styles[row];
    String label(BeakSummaryRow row) =>
        styleOf(row)?.label ??
        switch (row.group.raw) {
          null => block.emptyGroupLabel ?? formatting.emptyValue,
          final Object raw when block.groupRelation != null =>
            groupNames['$raw'] ?? '$raw',
          final Object raw =>
            groupColumn == null
                ? '$raw'
                : formatting.formatCell(
                    groupColumn,
                    BeakRecord(values: {groupColumn.key: row.group}),
                  ),
        };
    String formatValue(BeakSummaryValue value, num number) =>
        value.minorUnits && number is int
        ? formatting.format(
            BeakDecimal(number, scale: value.scale),
            value.format,
          )
        : formatting.format(number, value.format);
    String display(BeakSummaryRow row, BeakSummaryValue value) =>
        switch (row.valueOf(value.measure)) {
          null => formatting.emptyValue,
          final num number => formatValue(value, number),
        };

    final rows = [...summary.rows];
    if (block.groupOrder.isNotEmpty) {
      int rank(BeakSummaryRow row) {
        final raw = row.group.raw;
        final index = raw == null ? -1 : block.groupOrder.indexOf(raw);
        return index < 0 ? block.groupOrder.length : index;
      }

      rows.sort((a, b) => rank(a).compareTo(rank(b)));
    }
    // Series take the theme's chart colors, in order; a theme without any
    // falls back to its semantic swatches.
    final palette = context.colors.chart.isNotEmpty
        ? context.colors.chart
        : [
            context.colors.primary.base,
            context.colors.warning.base,
            context.colors.info.base,
            context.colors.success.base,
            context.colors.error.base,
          ];
    Color color(int i) =>
        styleOf(rows[i])?.color ?? palette[i % palette.length];
    final grouped = query.groupByKey != null;
    final segments = grouped
        ? [
            for (var i = 0; i < rows.length; i++)
              OiPieSegment(
                label: label(rows[i]),
                value: (rows[i].valueOf(block.values.first.measure) ?? 0)
                    .toDouble(),
                color: color(i),
              ),
          ]
        : [
            for (var i = 0; i < block.values.length; i++)
              OiPieSegment(
                label: block.values[i].label,
                value: (rows.first.valueOf(block.values[i].measure) ?? 0)
                    .toDouble(),
                color: block.values[i].color ?? palette[i % palette.length],
              ),
          ];
    num normalized(double value) =>
        value == value.truncateToDouble() ? value.toInt() : value;
    Widget legend() => OiChartLegend(
      valueList: true,
      items: [
        for (var i = 0; i < segments.length; i++)
          OiChartLegendItem(
            id: '$i',
            label: segments[i].label,
            color: segments[i].color!,
            value: formatting.format(
              normalized(segments[i].value),
              BeakValueFormat.number,
            ),
          ),
      ],
    );
    final presentation = table.value
        ? BeakSummaryPresentation.table
        : block.presentation;
    final body = switch (presentation) {
      BeakSummaryPresentation.strip => LayoutBuilder(
        builder: (context, constraints) {
          final entries = [
            for (final row in rows)
              for (final value in block.values) (row, value),
          ];
          if (entries.isEmpty) return const SizedBox.shrink();
          final columns = (constraints.maxWidth / 220).floor().clamp(
            1,
            entries.length,
          );
          return Wrap(
            children: [
              for (var i = 0; i < entries.length; i++)
                SizedBox(
                  width: constraints.maxWidth / columns,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(
                        left: i % columns == 0
                            ? BorderSide.none
                            : BorderSide(color: context.colors.borderSubtle),
                        top: i < columns
                            ? BorderSide.none
                            : BorderSide(color: context.colors.borderSubtle),
                      ),
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (entries[i].$2.icon case final icon?) ...[
                              OiIcon.raw(
                                icon,
                                size: 16,
                                color: switch (entries[i].$2.iconColor) {
                                  BeakColor.primary =>
                                    context.colors.primary.base,
                                  BeakColor.secondary =>
                                    context.colors.accent.base,
                                  BeakColor.success =>
                                    context.colors.success.base,
                                  BeakColor.warning =>
                                    context.colors.warning.base,
                                  BeakColor.error => context.colors.error.base,
                                  BeakColor.info => context.colors.info.base,
                                  BeakColor.muted ||
                                  null => context.colors.textMuted,
                                },
                              ),
                              const SizedBox(width: 8),
                            ],
                            OiLabel.h4(display(entries[i].$1, entries[i].$2)),
                            const SizedBox(width: 8),
                            Flexible(
                              child: OiLabel.body(
                                entries[i].$2.label,
                                color: context.colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      BeakSummaryPresentation.metrics => Wrap(
        spacing: 24,
        runSpacing: 16,
        children: [
          for (final row in rows)
            for (final value in block.values)
              OiColumn(
                breakpoint: context.breakpoint,
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OiLabel.caption(
                    query.groupByKey == null
                        ? value.label
                        : '${label(row)} · ${value.label}',
                  ),
                  OiLabel.h3(display(row, value)),
                ],
              ),
        ],
      ),
      BeakSummaryPresentation.bar => SizedBox(
        height: block.heightInPixels,
        child: OiBarChart(
          label: block.title,
          showValues: block.showValues,
          showLegend: false,
          yAxis: switch ((block.maximum, block.divisions)) {
            (null, null) => _countAxis(rows, block.values),
            (final maximum, final divisions) => OiChartAxis<num>(
              min: 0,
              max: maximum,
              divisions: divisions,
            ),
          },
          series: [
            for (var i = 0; i < block.values.length; i++)
              OiBarSeries(
                label: block.values[i].label,
                color: block.values[i].color ?? palette[i % palette.length],
              ),
          ],
          categories: [
            for (final row in rows)
              OiBarCategory(
                label: label(row),
                group: styleOf(row)?.section,
                emphasized: styleOf(row)?.emphasized ?? false,
                colors: switch (styleOf(row)?.color) {
                  null => null,
                  final Color color => [for (final _ in block.values) color],
                },
                patterns: [
                  for (final _ in block.values)
                    styleOf(row)?.hatched == true
                        ? OiBarPattern.diagonal
                        : OiBarPattern.solid,
                ],
                values: [
                  for (final value in block.values)
                    (row.valueOf(value.measure) ?? 0).toDouble(),
                ],
              ),
          ],
        ),
      ),
      BeakSummaryPresentation.donut => SizedBox(
        height: block.heightInPixels,
        child: OiColumn(
          breakpoint: context.breakpoint,
          gap: const OiResponsive<double>(16),
          children: [
            Expanded(
              child: OiDonutChart(
                label: block.title,
                segments: segments,
                innerRadiusFraction: .76,
                showLabels: false,
                showPercentages: false,
                showLegend: false,
                center: block.centerLabel == null
                    ? null
                    : OiColumn(
                        breakpoint: context.breakpoint,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OiLabel.variant(
                            formatting.format(
                              normalized(
                                segments.fold<double>(
                                  0,
                                  (sum, segment) => sum + segment.value,
                                ),
                              ),
                              BeakValueFormat.number,
                            ),
                            variant: OiLabelVariant.h2,
                            style: context.components.chart?.centerValueStyle,
                          ),
                          OiLabel.caption(block.centerLabel!),
                        ],
                      ),
              ),
            ),
            legend(),
          ],
        ),
      ),
      BeakSummaryPresentation.capacity => _capacityView(
        context,
        rows,
        label,
        styleOf,
      ),
      BeakSummaryPresentation.ranking => _RankingView(
        entries: [
          for (final row in rows)
            (
              label: label(row),
              value: row.valueOf(block.values.first.measure) ?? 0,
              text: display(row, block.values.first),
              color: styleOf(row)?.color,
            ),
        ],
        limit: block.rankedRows,
        othersLabel: strings.summaryOthers,
        format: (value) => formatValue(block.values.first, value),
      ),
      BeakSummaryPresentation.agenda => _AgendaView(
        rows: [
          for (final row in rows)
            (
              group: row.group.raw,
              title:
                  styleOf(row)?.label ??
                  '${display(row, block.values.first)} '
                      '${block.values.first.label}',
              caption: styleOf(row)?.section,
            ),
        ],
      ),
      BeakSummaryPresentation.table => OiColumn(
        breakpoint: context.breakpoint,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        gap: const OiResponsive<double>(8),
        children: [
          for (final row in rows)
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                OiLabel.bodyStrong(label(row)),
                for (final value in block.values)
                  OiLabel.body('${value.label}: ${display(row, value)}'),
              ],
            ),
        ],
      ),
    };
    if (presentation == BeakSummaryPresentation.strip) {
      return Semantics(
        label: block.title,
        container: true,
        child: OiCard(padding: EdgeInsets.zero, child: body),
      );
    }
    return OiCard(
      title: OiLabel.h4(block.title),
      headerGap: 16,
      subtitle: block.subtitle == null
          ? null
          : OiLabel.body(block.subtitle!, color: context.colors.textMuted),
      trailing: !block.showTableToggle
          ? null
          : OiSegmentedControl<bool>(
              showLabels: false,
              size: OiSegmentedControlSize.small,
              semanticLabel: strings.summaryPresentation(block.title),
              selected: table.value,
              onChanged: (value) => table.value = value,
              segments: [
                OiSegment(
                  value: false,
                  label: strings.chartView,
                  icon: OiIcons.chartColumn,
                ),
                OiSegment(
                  value: true,
                  label: strings.tableView,
                  icon: OiIcons.table,
                ),
              ],
            ),
      child: OiColumn(
        breakpoint: context.breakpoint,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        gap: const OiResponsive<double>(8),
        children: [
          // An agenda is short by intent; elsewhere a cut-off is worth saying.
          if (summary.truncated &&
              presentation != BeakSummaryPresentation.agenda)
            OiLabel.caption(strings.summaryTruncated),
          if (block.legend.isNotEmpty)
            OiChartLegend(
              items: [
                for (var i = 0; i < block.legend.length; i++)
                  OiChartLegendItem(
                    id: '$i',
                    label: block.legend[i].label,
                    color: block.legend[i].color ?? palette.first,
                    markerShape: block.legend[i].hatched
                        ? OiLegendMarkerShape.hatched
                        : OiLegendMarkerShape.square,
                  ),
              ],
            ),
          body,
          if (block.footer != null) OiLabel.caption(block.footer!(summary)),
        ],
      ),
    );
  }

  /// The capacity tracks, one per group. Throws a
  /// [BeakConfigurationException] when the block asks for the capacity
  /// presentation without saying which measures fill and size the track.
  Widget _capacityView(
    BuildContext context,
    List<BeakSummaryRow> rows,
    String Function(BeakSummaryRow row) label,
    BeakSummaryGroupStyle? Function(BeakSummaryRow row) styleOf,
  ) {
    final capacity =
        block.capacity ??
        (throw BeakConfigurationException(
          'The "${block.title}" summary uses the capacity presentation but '
          'sets no `capacity`: give it the used and total measures.',
        ));
    return SizedBox(
      height: block.heightInPixels,
      child: Padding(
        padding: EdgeInsets.only(
          top: context.components.chart?.density?.padding?.top ?? 0,
        ),
        child: OiColumn(
          breakpoint: context.breakpoint,
          gap: const OiResponsive<double>(16),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final row in rows)
              OiCapacityIndicator(
                label: label(row),
                subtitle: styleOf(row)?.section,
                horizontal: true,
                trackWidth: 110,
                height: capacity.trackHeightInPixels,
                value: row.valueOf(capacity.used) ?? 0,
                max: row.valueOf(capacity.total) ?? 0,
                color: styleOf(row)?.color,
                warningThreshold: capacity.warningThreshold,
                warningColor: capacity.warningColor,
                warningText: capacity.warning?.call(row),
              ),
          ],
        ),
      ),
    );
  }
}

/// A value axis in whole steps for bars that count: at most five steps of
/// 1, 2 or 5 times a power of ten reaching the largest value. Bars of
/// fractional values keep the chart's own axis.
OiChartAxis<num> _countAxis(
  List<BeakSummaryRow> rows,
  List<BeakSummaryValue> values,
) {
  final numbers = [
    for (final row in rows)
      for (final value in values) ?row.valueOf(value.measure),
  ];
  final largest = numbers.fold<num>(0, (max, n) => n > max ? n : max);
  if (largest <= 0 || numbers.any((n) => n != n.truncate())) {
    return const OiChartAxis<num>(min: 0);
  }
  var magnitude = 1;
  while (true) {
    for (final factor in const [1, 2, 5]) {
      final step = factor * magnitude;
      if (step * 5 >= largest) {
        final divisions = (largest / step).ceil();
        return OiChartAxis<num>(
          min: 0,
          max: (step * divisions).toDouble(),
          divisions: divisions,
        );
      }
    }
    magnitude *= 10;
  }
}
