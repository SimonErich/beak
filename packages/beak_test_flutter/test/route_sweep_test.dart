import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/beak_frontend.dart';
import 'package:beak_test/beak_test.dart';
import 'package:beak_test_flutter/beak_test_flutter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/sweep_models.dart';

void main() {
  testWidgets('sweeps every visible route at both widths', (tester) async {
    final source = InMemoryBeakDataSource(
      registry: BeakModelRegistry()..register(const ProductModel()),
    );
    source.seed(const ProductModel(), [
      BeakRecord.fromRow({'id': 'p1', 'name': 'Espresso', 'price': 12.5}),
    ]);
    const config = BeakPanelConfig(
      title: 'Sweep',
      resources: [BeakResource(model: ProductModel(), title: 'Products')],
    );

    final visited = await beakRouteSweep(
      tester,
      config,
      dataSource: source,
      identity: const BeakAuthIdentity(id: 'admin'),
    );

    expect(visited, contains('375:/products'));
    expect(visited, contains('375:/products/p1'));
    expect(visited, contains('1280:/products'));
  });

  testWidgets('a localized sweep builds the config in its context', (
    tester,
  ) async {
    final titles = <String>[];
    final visited = await beakLocalizedRouteSweep(
      tester,
      (context) {
        titles.add(Localizations.localeOf(context).languageCode);
        return const BeakPanelConfig(
          title: 'Sweep',
          resources: [BeakResource(model: ProductModel(), title: 'Produkte')],
        );
      },
      locale: const Locale('de'),
      supportedLocales: const [Locale('de'), Locale('en')],
      identity: const BeakAuthIdentity(id: 'admin'),
    );

    expect(titles, everyElement('de'));
    expect(visited, contains('375:/products'));
    expect(visited, contains('1280:/products/create'));
  });

  testWidgets('fails, naming the size, when the identity sees no route', (
    tester,
  ) async {
    const config = BeakPanelConfig(
      title: 'Sweep',
      resources: [BeakResource(model: _GuardedModel(), title: 'Guarded')],
    );

    TestFailure? failure;
    try {
      await beakRouteSweep(
        tester,
        config,
        identity: const BeakAuthIdentity(id: 'nobody'),
      );
    } on TestFailure catch (error) {
      failure = error;
    }

    expect(failure?.message, contains('375x800'));
  });

  testWidgets('a localized sweep leaves the label language as it found it', (
    tester,
  ) async {
    BeakLabels.language = 'en';
    // Tear-downs run last-registered first: the sweep's own restore runs
    // before this check, and the reset after it.
    addTearDown(() => BeakLabels.language = null);
    addTearDown(() => expect(BeakLabels.language, 'en'));
    await beakLocalizedRouteSweep(
      tester,
      (context) => const BeakPanelConfig(
        title: 'Sweep',
        resources: [BeakResource(model: ProductModel(), title: 'Produkte')],
      ),
      locale: const Locale('de'),
      supportedLocales: const [Locale('de'), Locale('en')],
      identity: const BeakAuthIdentity(id: 'admin'),
    );
    expect(BeakLabels.language, 'de', reason: 'the sweep itself runs in de');
  });
}

final class _GuardedModel extends BeakModel {
  const _GuardedModel();

  @override
  String get table => 'guarded';

  @override
  String get displayColumnKey => 'name';

  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'Id'),
    BeakStringColumn(key: 'name', label: 'Name'),
  ];

  @override
  BeakPermissions get permissions =>
      const BeakPermissions(read: BeakAccess.role('reader'));
}
