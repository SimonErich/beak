import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/beak_frontend.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:obers_ui/obers_ui.dart';
import 'package:obers_ui_autoforms/obers_ui_autoforms.dart';

import '../../support/panel_fixtures.dart';

void main() {
  late FakeDataSource dataSource;

  setUp(() {
    dataSource = FakeDataSource(
      records: {
        'categories': {
          'c1': BeakRecord.fromRow(const {'id': 'c1', 'name': 'News'}),
        },
      },
    );
  });

  Future<void> pump(WidgetTester tester, Widget form) async {
    await tester.binding.setSurfaceSize(const Size(1200, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(OiApp(theme: OiThemeData.light(), home: form));
    await tester.pumpAndSettle();
  }

  Widget articleWizard() => BeakConfiguredForm(
    model: const ArticleModel(),
    dataSource: dataSource,
    steps: [
      BeakWizardStep(
        title: 'Basics',
        description: 'Name the article.',
        children: [
          const BeakScalarField<String>(
            model: ArticleModel(),
            column: ArticleColumns.title,
          ).input(),
          const BeakScalarField<String>(
            model: ArticleModel(),
            column: ArticleColumns.summary,
          ).input(),
        ],
      ),
      BeakWizardStep(
        title: 'Pricing',
        children: [
          const BeakScalarField<double>(
            model: ArticleModel(),
            column: ArticleColumns.price,
          ).input(),
          const BeakScalarField<int>(
            model: ArticleModel(),
            column: ArticleColumns.stock,
          ).input(),
        ],
      ),
    ],
  );

  testWidgets('renders as a wizard showing only the current step', (
    tester,
  ) async {
    await pump(tester, articleWizard());

    expect(find.text('Step 1 of 2: Basics'), findsOneWidget);
    // Step one's description and its field are visible…
    expect(find.text('Name the article.'), findsOneWidget);
    expect(find.byType(OiAfTextInput<Enum>), findsWidgets);
    // …but step two's numeric fields are not yet mounted.
    expect(find.byType(OiAfNumberInput<Enum>), findsNothing);
  });

  testWidgets('opens with pristine fields — no premature required errors', (
    tester,
  ) async {
    await pump(tester, articleWizard());

    // The step-gate needs field validity up front, but that must never paint
    // validation errors on fields the user hasn't touched or submitted.
    expect(find.textContaining('required'), findsNothing);
    expect(find.textContaining('Required'), findsNothing);
  });

  testWidgets('blocks advancing past a step with an empty required field', (
    tester,
  ) async {
    await pump(tester, articleWizard());

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // Still on step one (its field present, step two's absent) with a notice.
    expect(find.byType(OiAfNumberInput<Enum>), findsNothing);
    expect(find.text('This field is required.'), findsOneWidget);
  });

  testWidgets('advances to the next step once the step is valid', (
    tester,
  ) async {
    await pump(tester, articleWizard());

    await tester.enterText(
      find.byType(OiAfTextInput<Enum>).first,
      'My article',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // Step two's numeric fields are now mounted.
    expect(find.byType(OiAfNumberInput<Enum>), findsWidgets);
  });

  testWidgets(
    'empty steps fall through to a full flat form, not an empty one',
    (tester) async {
      // `steps: []` must not produce a wizard *or* a field-less form: the
      // controller and the render switch both treat empty steps as "no wizard",
      // so every model field is registered and rendered flat with a submit CTA.
      await pump(
        tester,
        BeakConfiguredForm(
          model: const ArticleModel(),
          dataSource: dataSource,
          steps: [],
        ),
      );

      expect(find.byType(OiWizard), findsNothing);
      expect(find.byType(OiAfTextInput<Enum>), findsWidgets);
      expect(find.byType(OiAfNumberInput<Enum>), findsWidgets);
      expect(find.text('Save'), findsOneWidget);
    },
  );
}
