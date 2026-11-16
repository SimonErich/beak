part of '../beak_block_host.dart';

/// The display text of each related record a summary groups by, keyed by the
/// group's raw value, loaded in one batch once the rows arrive.
Map<String, String> _useGroupNames(
  BuildContext context,
  BeakRelationship? relation,
  List<BeakSummaryRow> rows,
) {
  final dependencies = beakDependencies(context);
  final source = dependencies<BeakDataSource>();
  final related =
      relation == null || !dependencies.isRegistered<BeakModelRegistry>()
      ? null
      : dependencies<BeakModelRegistry>().byTable(relation.relatedTable);
  final ids = [
    for (final row in rows)
      if (row.group.raw case final Object raw) raw,
  ];
  final revision = useBeakDataRevision(source, table: relation?.relatedTable);
  final names = useState(const <String, String>{});
  useEffect(() {
    if (relation == null || ids.isEmpty) return null;
    var active = true;
    BeakResourceRepository(source).batchGet(relation.relatedTable, ids).then((
      result,
    ) {
      if (!active) return;
      if (result case BeakOk(:final value)) {
        names.value = {
          for (final record in value)
            if (related?.primaryKeyOf(record) case final Object id)
              '$id': relation.displayLabelOf(record),
        };
      }
    });
    return () => active = false;
  }, [source, relation, related, ids.join('|'), revision]);
  return names.value;
}

/// One summary row as the list presentations show it.
typedef _SummaryEntry = ({String label, num value, String text, Color? color});

/// Groups ranked by value as labelled 6 px bars against the largest; the
/// rows past [limit] fold into a muted "others" row.
class _RankingView extends StatelessWidget {
  const _RankingView({
    required this.entries,
    required this.limit,
    required this.othersLabel,
    required this.format,
  });

  final List<_SummaryEntry> entries;
  final int limit;
  final String Function(int count) othersLabel;
  final String Function(num value) format;

  @override
  Widget build(BuildContext context) {
    final sorted = [...entries]..sort((a, b) => b.value.compareTo(a.value));
    final shown = sorted.take(limit).toList();
    final rest = sorted.skip(limit).toList();
    final maximum = sorted.isEmpty ? 0 : sorted.first.value;
    final restValue = rest.fold<num>(0, (sum, entry) => sum + entry.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in shown)
          _RankedBar(entry: entry, fraction: _fraction(entry.value, maximum)),
        if (rest.isNotEmpty)
          _RankedBar(
            entry: (
              label: othersLabel(rest.length),
              value: restValue,
              text: format(restValue),
              color: context.theme.resolvedSemanticColors.charts.muted,
            ),
            fraction: _fraction(restValue, maximum),
            muted: true,
          ),
      ],
    );
  }

  static double _fraction(num value, num maximum) =>
      maximum <= 0 ? 0 : (value / maximum).clamp(0, 1).toDouble();
}

/// The round ends of a ranking's 6 px tracks.
const _trackRadius = BorderRadius.all(Radius.circular(3));

class _RankedBar extends StatelessWidget {
  const _RankedBar({
    required this.entry,
    required this.fraction,
    this.muted = false,
  });

  final _SummaryEntry entry;
  final double fraction;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: OiLabel.body(
                  entry.label,
                  color: muted ? colors.textMuted : null,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
              OiLabel.body(
                entry.text,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            height: 6,
            decoration: BoxDecoration(
              color: colors.surfaceSubtle,
              borderRadius: _trackRadius,
            ),
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: fraction,
              child: Container(
                decoration: BoxDecoration(
                  color: entry.color ?? colors.primary.base,
                  borderRadius: _trackRadius,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Groups as agenda rows: a date tile, the value with its label and a
/// caption, separated by hairlines.
class _AgendaView extends StatelessWidget {
  const _AgendaView({required this.rows});

  final List<({Object? group, String title, String? caption})> rows;

  @override
  Widget build(BuildContext context) => BeakDividedColumn(
    children: [
      for (final row in rows)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              _DateTile(row.group),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OiLabel.bodyStrong(row.title),
                    if (row.caption case final String caption) ...[
                      const SizedBox(height: 2),
                      OiLabel.caption(caption, color: context.colors.textMuted),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

/// A 44 × 48 tile with a date's short weekday over its day of the month.
class _DateTile extends StatelessWidget {
  const _DateTile(this.group);

  final Object? group;

  @override
  Widget build(BuildContext context) {
    final locale = BeakFormatting.of(context).locale;
    final date = switch (group) {
      final DateTime date => date,
      final String text => DateTime.tryParse(text),
      _ => null,
    };
    final (top, bottom) = switch (date ?? group) {
      final DateTime date => (DateFormat.E(locale).format(date), '${date.day}'),
      final Object value => (
        '',
        value.toString().characters.take(3).toString(),
      ),
      null => ('', '–'),
    };
    return Container(
      width: 44,
      height: 48,
      decoration: BoxDecoration(
        color: context.colors.surfaceSubtle,
        borderRadius: context.radius.lg,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (top.isNotEmpty)
            OiLabel.caption(top, color: context.colors.textMuted),
          OiLabel.variant(
            bottom,
            variant: OiLabelVariant.h4,
            style: const TextStyle(
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
