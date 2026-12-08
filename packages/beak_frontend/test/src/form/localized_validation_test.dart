import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/beak_frontend.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:obers_ui/obers_ui.dart';

import '../../support/panel_fixtures.dart';

const _title = BeakScalarField<String>(
  model: ArticleModel(),
  column: ArticleColumns.title,
);

void main() {
  Future<void> submitEmpty(WidgetTester tester, Locale locale) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      OiApp(
        theme: OiThemeData.light(),
        locale: locale,
        supportedLocales: BeakLocalizations.supportedLocales,
        localizationsDelegates: [BeakLocalizations.delegate],
        home: BeakConfiguredForm(
          model: const ArticleModel(),
          dataSource: FakeDataSource(),
          mode: BeakFormMode.create,
          layout: BeakFormLayout(children: [_title.inputText()]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(BeakLocalizations(locale).save));
    await tester.pumpAndSettle();
  }

  testWidgets('a German panel reports a built-in rule in German', (
    tester,
  ) async {
    await submitEmpty(tester, const Locale('de'));

    expect(find.text('Dieses Feld ist erforderlich.'), findsWidgets);
    expect(find.text('This field is required.'), findsNothing);
  });

  testWidgets('an English panel keeps the rule message', (tester) async {
    await submitEmpty(tester, const Locale('en'));

    expect(find.text('This field is required.'), findsWidgets);
  });

  testWidgets('a German panel words a length rule in German', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      OiApp(
        theme: OiThemeData.light(),
        locale: const Locale('de'),
        supportedLocales: BeakLocalizations.supportedLocales,
        localizationsDelegates: [BeakLocalizations.delegate],
        home: BeakConfiguredForm(
          model: const ArticleModel(),
          dataSource: FakeDataSource(),
          mode: BeakFormMode.create,
          layout: BeakFormLayout(children: [_title.inputText()]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).first, 'x' * 25);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();

    expect(find.text('Höchstens 20 Zeichen erlaubt.'), findsWidgets);
    expect(find.text('Must be at most 20 characters.'), findsNothing);
  });

  test('a German session words its row messages in German', () async {
    final session = BeakFormSession(
      model: const _Basket(),
      dataSource: FakeDataSource(models: const [_Basket(), _Line()]),
      strings: () => const BeakLocalizations(Locale('de')),
      layout: BeakFormLayout(
        children: [
          _items.tableForm(minRows: 2, children: [_lineName.inputText()]),
        ],
      ),
    );
    addTearDown(session.dispose);

    expect(await session.root.validate(), isFalse);
    expect(session.root.errors[_items.key], [
      'Fügen Sie mindestens 2 Zeilen hinzu.',
    ]);

    session.root
      ..addRow(_items)
      ..addRow(_items).set(_lineName, 'Kaffee');
    expect(await session.root.validate(), isFalse);
    expect(session.root.errors[_items.key], [
      'Vervollständigen Sie die verknüpften Zeilen.',
    ]);
  });

  test('a German session words attribute checks in German', () async {
    final session = BeakFormSession(
      model: const ArticleModel(),
      dataSource: FakeDataSource(),
      strings: () => const BeakLocalizations(Locale('de')),
      layout: BeakFormLayout(
        children: [
          _title.inputAttribute(type: (_) => BeakAttributeType.number),
        ],
      ),
    );
    addTearDown(session.dispose);
    session.root.set(_title, 'zwölf');
    expect(await session.root.validate(), isFalse);
    expect(session.root.errors[_title.key], [
      'Geben Sie eine gültige Zahl ein.',
    ]);

    final choices = BeakFormSession(
      model: const ArticleModel(),
      dataSource: FakeDataSource(),
      strings: () => const BeakLocalizations(Locale('de')),
      layout: BeakFormLayout(
        children: [
          _title.inputAttribute(
            type: (_) => BeakAttributeType.choice,
            options: (_) => const [BeakInputOption('a', 'A')],
          ),
        ],
      ),
    );
    addTearDown(choices.dispose);
    choices.root.set(_title, 'z');
    expect(await choices.root.validate(), isFalse);
    expect(choices.root.errors[_title.key], [
      'Wählen Sie eine verfügbare Option.',
    ]);

    final flag = BeakFormSession(
      model: const ArticleModel(),
      dataSource: FakeDataSource(),
      strings: () => const BeakLocalizations(Locale('de')),
      layout: BeakFormLayout(
        children: [
          _title.inputAttribute(type: (_) => BeakAttributeType.boolean),
        ],
      ),
    );
    addTearDown(flag.dispose);
    flag.root.set(_title, 'vielleicht');
    expect(await flag.root.validate(), isFalse);
    expect(flag.root.errors[_title.key], ['Wählen Sie Ja oder Nein.']);
  });

  test('a German session summarises added rows in German', () async {
    final session = BeakFormSession(
      model: const _Basket(),
      dataSource: FakeDataSource(models: const [_Basket(), _Line()]),
      strings: () => const BeakLocalizations(Locale('de')),
      layout: BeakFormLayout(
        children: [
          _items.tableForm(children: [_lineName.inputText()]),
        ],
      ),
    );
    addTearDown(session.dispose);

    session.root.addRow(_items).set(_lineName, 'Kaffee');

    expect(session.reviewChangeSummary, endsWith(' hinzugefügt'));
  });

  test('a session without strings keeps the English messages', () async {
    final session = BeakFormSession(
      model: const _Basket(),
      dataSource: FakeDataSource(models: const [_Basket(), _Line()]),
      layout: BeakFormLayout(
        children: [
          _items.tableForm(minRows: 1, children: [_lineName.inputText()]),
        ],
      ),
    );
    addTearDown(session.dispose);

    expect(await session.root.validate(), isFalse);
    expect(session.root.errors[_items.key], ['Add at least 1 row.']);
  });
}

final class _Basket extends BeakModel {
  const _Basket();

  static const items = BeakHasMany(
    key: 'items',
    label: 'Items',
    relatedTable: 'lines',
    displayColumnKey: 'name',
    foreignKey: 'basket_id',
    owned: true,
  );

  @override
  String get table => 'baskets';

  @override
  String get displayColumnKey => 'id';

  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'Id'),
  ];

  @override
  List<BeakRelationship> get relationships => const [items];
}

final class _Line extends BeakModel {
  const _Line();

  static const name = BeakStringColumn(
    key: 'name',
    label: 'Name',
    rules: [BeakRequired()],
  );

  @override
  String get table => 'lines';

  @override
  String get displayColumnKey => 'name';

  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'Id'),
    name,
    BeakStringColumn(key: 'basket_id', label: 'Basket'),
  ];
}

const _lineName = BeakScalarField<String>(model: _Line(), column: _Line.name);
const _items = BeakToManyField(
  model: _Basket(),
  relation: _Basket.items,
  target: _Line(),
);
