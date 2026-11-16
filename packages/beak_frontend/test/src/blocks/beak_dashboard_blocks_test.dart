import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/beak_frontend.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:obers_ui/obers_ui.dart';

import '../../support/panel_fixtures.dart';

const _title = BeakScalarField<String>(
  model: NoteModel(),
  column: BeakStringColumn(key: 'title', label: 'Title'),
);

const _count = BeakSummaryMeasure.count('count');

final class _Source extends FakeDataSource implements BeakSummaryDataSource {
  _Source({Map<String, Map<Object, BeakRecord>>? records, this.rows = const []})
    : super(records: records ?? const {});

  final List<BeakSummaryRow> rows;

  @override
  Future<BeakSummaryResult> summary(BeakSummarySpec spec) async =>
      BeakSummaryResult(rows: rows);
}

Map<Object, BeakRecord> _notes(int count) => {
  for (var i = 0; i < count; i++)
    'n$i': BeakRecord.fromRow({'id': 'n$i', 'title': 'Note $i'}),
};

BeakSummaryRow _row(Object? group, num count) =>
    BeakSummaryRow(group: BeakValue.of(group), values: {'count': count});

Future<GoRouter> _pump(
  WidgetTester tester,
  BeakBlock body, {
  required _Source source,
}) async {
  await tester.binding.setSurfaceSize(const Size(1280, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    BeakPanel(
      dataSource: source,
      resources: const [
        BeakResource(model: NoteModel(), icon: BeakIconToken(OiIcons.notebook)),
        BeakResource(model: LabelModel(), icon: BeakIconToken(OiIcons.tag)),
      ],
      pages: [
        BeakScreen(
          path: '/',
          title: 'Dashboard',
          icon: const BeakIconToken(OiIcons.layoutDashboard),
          body: body,
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return GoRouter.of(tester.element(find.byType(OiAppShell)));
}

BeakAttentionBlock _attention({int limit = 5}) => BeakAttentionBlock(
  title: 'Needs attention',
  limit: limit,
  sources: [
    BeakAttentionSource(
      model: const NoteModel(),
      title: 'Needs review',
      icon: OiIcons.circleAlert,
      tone: BeakColor.error,
      reference: BeakValueBinding.field(_title),
    ),
  ],
);

void main() {
  group('BeakAttentionBlock', () {
    testWidgets('shows the first rows, the total and how many more wait', (
      tester,
    ) async {
      await _pump(
        tester,
        _attention(limit: 2),
        source: _Source(records: {'notes': _notes(3)}),
      );

      expect(find.text('Needs attention'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.textContaining('Needs review'), findsNWidgets(2));
      expect(find.textContaining('Note 0'), findsOneWidget);
      expect(find.text('1 more item'), findsOneWidget);
    });

    testWidgets('a row opens its record', (tester) async {
      final router = await _pump(
        tester,
        _attention(),
        source: _Source(records: {'notes': _notes(1)}),
      );

      await tester.tap(find.textContaining('Note 0'));
      await tester.pumpAndSettle();

      expect(router.routeInformationProvider.value.uri.path, '/notes/n0');
    });

    testWidgets('says all is clear when nothing needs attention', (
      tester,
    ) async {
      await _pump(tester, _attention(), source: _Source());

      expect(find.textContaining('All clear'), findsOneWidget);
    });
  });

  group('BeakSummaryBlock lists', () {
    testWidgets('a ranking puts the largest first and folds the rest', (
      tester,
    ) async {
      await _pump(
        tester,
        BeakSummaryBlock(
          title: 'By window',
          query: const NoteModel().summary(measures: [_count]),
          values: const [BeakSummaryValue(measure: _count, label: 'Orders')],
          presentation: BeakSummaryPresentation.ranking,
          rankedRows: 2,
        ),
        source: _Source(
          rows: [_row('11:30', 4), _row('12:00', 9), _row('13:00', 2)],
        ),
      );

      final first = tester.getTopLeft(find.text('12:00')).dy;
      final second = tester.getTopLeft(find.text('11:30')).dy;
      expect(first, lessThan(second));
      expect(find.text('13:00'), findsNothing);
      expect(find.text('Others (1)'), findsOneWidget);
    });

    testWidgets('an agenda shows each day on a date tile', (tester) async {
      await _pump(
        tester,
        BeakSummaryBlock(
          title: 'Coming up',
          query: const NoteModel().summary(measures: [_count]),
          values: const [BeakSummaryValue(measure: _count, label: 'orders')],
          presentation: BeakSummaryPresentation.agenda,
        ),
        source: _Source(rows: [_row(DateTime.utc(2026, 11, 17), 5)]),
      );

      expect(find.text('17'), findsOneWidget);
      expect(find.text('Tue'), findsOneWidget);
      expect(find.text('5 orders'), findsOneWidget);
    });

    testWidgets('a group relation names groups by the related records', (
      tester,
    ) async {
      await _pump(
        tester,
        BeakSummaryBlock(
          title: 'By label',
          query: const NoteModel().summary(measures: [_count]),
          values: const [BeakSummaryValue(measure: _count, label: 'Notes')],
          presentation: BeakSummaryPresentation.ranking,
          groupRelation: NoteRelations.labels,
          emptyGroupLabel: 'Unlabelled',
        ),
        source: _Source(
          records: {
            'labels': {
              'l1': BeakRecord.fromRow({'id': 'l1', 'name': 'Urgent'}),
            },
          },
          rows: [_row('l1', 3), _row(null, 1)],
        ),
      );

      expect(find.text('Urgent'), findsOneWidget);
      expect(find.text('Unlabelled'), findsOneWidget);
      expect(find.text('l1'), findsNothing);
    });
  });
}
