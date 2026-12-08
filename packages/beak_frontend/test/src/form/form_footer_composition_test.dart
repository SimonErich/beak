import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/beak_frontend.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:obers_ui/obers_ui.dart';

import '../../support/panel_fixtures.dart';

const _title = BeakScalarField<String>(model: _Ticket(), column: _Ticket.title);

final _footer = BeakFormWidget(builder: (_, _) => const Text('Footer region'));

final _layout = BeakFormLayout(children: [_title.inputText(label: 'Title')]);

final _steps = [
  BeakWizardStep(
    title: 'Only',
    children: [_title.inputText(label: 'Title')],
  ),
];

/// The footer of an unframed form shows the configured footer region, the
/// model commands and exactly one Save, whichever layout the form picks.
void main() {
  Future<void> pumpDirty(
    WidgetTester tester, {
    required Widget Function(ValueChanged<BeakFormSession> onSession) form,
    bool unbounded = false,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1300, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    late BeakFormSession session;
    final child = form((value) => session = value);
    await tester.pumpWidget(
      OiApp(
        theme: OiThemeData.light(),
        home: unbounded ? SingleChildScrollView(child: child) : child,
      ),
    );
    await tester.pumpAndSettle();
    session.root.set(_title, 'Changed');
    await tester.pumpAndSettle();
  }

  void expectOneSubmission() {
    expect(find.text('Footer region'), findsOneWidget);
    expect(find.widgetWithText(OiButton, 'Archive'), findsOneWidget);
    expect(find.text('1 unsaved change'), findsOneWidget);
    expect(find.widgetWithText(OiButton, 'Save'), findsOneWidget);
    expect(find.widgetWithText(OiButton, 'Discard changes'), findsOneWidget);
    expect(find.widgetWithText(OiButton, 'Finish'), findsNothing);
    expect(find.widgetWithText(OiButton, 'Cancel'), findsNothing);
  }

  testWidgets('a page with regions keeps its footer beside the change bar', (
    tester,
  ) async {
    await pumpDirty(
      tester,
      form: (onSession) => BeakConfiguredForm(
        model: const _Ticket(),
        dataSource: _source(),
        recordId: 'one',
        layout: _layout,
        footer: _footer,
        showChangeBar: true,
        onSession: onSession,
      ),
    );
    expectOneSubmission();
  });

  testWidgets('an unbounded form shows Save once', (tester) async {
    await pumpDirty(
      tester,
      unbounded: true,
      form: (onSession) => BeakConfiguredForm(
        model: const _Ticket(),
        dataSource: _source(),
        recordId: 'one',
        layout: _layout,
        footer: _footer,
        showChangeBar: true,
        onSession: onSession,
      ),
    );
    expectOneSubmission();
  });

  testWidgets('a rail wizard leaves its submission to the change bar', (
    tester,
  ) async {
    await pumpDirty(
      tester,
      form: (onSession) => BeakConfiguredForm(
        model: const _Ticket(),
        dataSource: _source(),
        recordId: 'one',
        steps: _steps,
        navigation: BeakWizardNavigation.rail,
        footer: _footer,
        showChangeBar: true,
        onSession: onSession,
      ),
    );
    expectOneSubmission();
  });

  testWidgets('without the change bar the controls keep Cancel and Save', (
    tester,
  ) async {
    await pumpDirty(
      tester,
      form: (onSession) => BeakConfiguredForm(
        model: const _Ticket(),
        dataSource: _source(),
        recordId: 'one',
        layout: _layout,
        footer: _footer,
        onSession: onSession,
      ),
    );
    expect(find.text('Footer region'), findsOneWidget);
    expect(find.widgetWithText(OiButton, 'Archive'), findsOneWidget);
    expect(find.widgetWithText(OiButton, 'Save'), findsOneWidget);
    expect(find.widgetWithText(OiButton, 'Cancel'), findsOneWidget);
  });
}

FakeDataSource _source() => FakeDataSource(
  models: const [_Ticket()],
  records: {
    'tickets': {
      'one': BeakRecord.fromRow({'id': 'one', 'title': 'Before'}),
    },
  },
);

final class _Ticket extends BeakModel {
  const _Ticket();

  static const title = BeakStringColumn(key: 'title', label: 'Title');

  @override
  String get table => 'tickets';

  @override
  String get displayColumnKey => 'title';

  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'ID'),
    title,
  ];

  @override
  BeakModelBehavior get behavior => const BeakModelBehavior(
    actions: [BeakModelAction(name: 'archive', label: 'Archive')],
  );
}
