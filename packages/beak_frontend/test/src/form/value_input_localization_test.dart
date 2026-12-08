import 'dart:typed_data';

import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/beak_frontend.dart';
import 'package:beak_test/beak_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:obers_ui/obers_ui.dart';

import '../../support/panel_fixtures.dart';

const _model = _Fields();
const _flag = BeakScalarField<bool>(model: _model, column: _Fields.flag);
const _low = BeakScalarField<int>(model: _model, column: _Fields.low);
const _high = BeakScalarField<int>(model: _model, column: _Fields.high);
const _json = BeakScalarField<String>(model: _model, column: _Fields.json);

/// The words value inputs draw themselves follow the panel's language.
void main() {
  Future<void> pumpGerman(WidgetTester tester, Widget child) async {
    await tester.binding.setSurfaceSize(const Size(1100, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      OiApp(
        theme: OiThemeData.light(),
        locale: const Locale('de'),
        supportedLocales: BeakLocalizations.supportedLocales,
        localizationsDelegates: [BeakLocalizations.delegate],
        home: child,
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget form(BeakFormLayout layout, {void Function(BeakFormSession)? on}) =>
      BeakConfiguredForm(
        model: _model,
        dataSource: FakeDataSource(models: [_model]),
        layout: layout,
        onSession: on,
      );

  testWidgets('a three-state yes/no field offers its choices in German', (
    tester,
  ) async {
    await pumpGerman(tester, form(BeakFormLayout(children: [_flag.input()])));

    expect(find.text('Nicht festgelegt'), findsOneWidget);
    expect(find.text('Ja'), findsOneWidget);
    expect(find.text('Nein'), findsOneWidget);
    expect(find.text('Not set'), findsNothing);
  });

  testWidgets('a range names its ends in German', (tester) async {
    await pumpGerman(
      tester,
      form(BeakFormLayout(children: [_low.inputRange(end: _high)])),
    );

    expect(find.text('Von'), findsOneWidget);
    expect(find.text('Bis'), findsOneWidget);
    expect(find.text('From'), findsNothing);
  });

  testWidgets('broken JSON is reported in German', (tester) async {
    late BeakFormSession session;
    await pumpGerman(
      tester,
      form(
        BeakFormLayout(children: [_json.input()]),
        on: (value) => session = value,
      ),
    );

    await tester.enterText(find.byType(EditableText), '{broken');
    expect(await session.root.validate(), isFalse);
    await tester.pumpAndSettle();

    expect(
      session.root.errors[_json.key],
      contains('Muss gültiges JSON sein.'),
    );
  });

  testWidgets('an import is headed in German unless titled', (tester) async {
    await pumpGerman(
      tester,
      SingleChildScrollView(
        child: BeakImportView(
          definition: BeakImportDefinition(model: _model, fields: [_low]),
          dataSource: InMemoryBeakDataSource(
            registry: BeakModelRegistry()..register(_model),
          ),
        ),
      ),
    );

    expect(find.text('Einträge importieren'), findsOneWidget);
    expect(find.text('Import records'), findsNothing);
  });

  test('a failed draft upload is reported in German', () async {
    final drafts = BeakDraftUploads(
      _BrokenUploads(),
      strings: () => const BeakLocalizations(Locale('de')),
    );
    final chosen = await drafts.upload(
      'semantic_fields',
      'photo',
      BeakUpload(
        filename: 'a.png',
        mimeType: 'image/png',
        bytes: Uint8List.fromList([1]),
      ),
    );

    await expectLater(
      drafts.prepare(
        BeakSavePlan(
          saveId: 'save',
          root: const BeakRecordRef.draft('semantic_fields', 'root'),
          operations: [
            BeakSaveOperation(
              id: 'write',
              kind: BeakSaveOperationKind.create,
              target: const BeakRecordRef.draft('semantic_fields', 'root'),
              values: BeakRecord.fromRow({'photo': chosen.key}),
            ),
          ],
        ),
      ),
      throwsA(
        isA<BeakStorageException>().having(
          (error) => error.message,
          'message',
          'Die Datei konnte nicht hochgeladen werden. '
              'Bitte versuchen Sie es erneut.',
        ),
      ),
    );
  });
}

final class _BrokenUploads implements BeakUploadClient {
  @override
  Future<BeakStoredFile> upload(
    String table,
    String columnKey,
    BeakUpload file,
  ) async => throw Exception('offline');
}

final class _Fields extends BeakModel {
  const _Fields();
  static const flag = BeakBoolColumn(
    key: 'flag',
    label: 'Flag',
    tristate: true,
  );
  static const low = BeakIntColumn(key: 'low', label: 'Low');
  static const high = BeakIntColumn(key: 'high', label: 'High');
  static const json = BeakJsonColumn(key: 'json', label: 'JSON');
  @override
  String get table => 'semantic_fields';
  @override
  String get displayColumnKey => 'id';
  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'Id'),
    flag,
    low,
    high,
    json,
  ];
}
