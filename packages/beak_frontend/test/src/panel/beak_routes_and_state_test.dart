import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/beak_frontend.dart';
import 'package:beak_frontend/src/panel/beak_shell_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/panel_fixtures.dart';

void main() {
  test('route patterns derive from the list path', () {
    expect(BeakRoutes.createPattern('/notes'), '/notes/create');
    expect(BeakRoutes.showPattern('/notes'), '/notes/:id');
    expect(BeakRoutes.editPattern('/notes'), '/notes/:id/edit');
  });

  group('a list state in a url', () {
    test('encodes and decodes through one codec', () {
      final state = BeakQueryState(search: 'milk', page: 2);
      final decoded = BeakQueryState.decode(state.encoded);
      expect(decoded.search, 'milk');
      expect(decoded.page, 2);
      expect(
        BeakRoutes.list('notes', preset: 'open'),
        contains('${BeakQueryState.uriParameter}='),
      );
    });

    test('refuses a state that is malformed or too large', () {
      expect(
        () => BeakQueryState.decode('not base64!'),
        throwsA(isA<BeakConfigurationException>()),
      );
      expect(
        () => BeakQueryState.decode('a' * 16385),
        throwsA(isA<BeakConfigurationException>()),
      );
    });
  });

  test('a navigation item is visible to the access its resource allows', () {
    const model = NoteModel();
    const item = BeakNavigationItem.resource(model);
    expect(item.isVisibleTo(BeakPanelAccess.anonymous, const {}), isFalse);
    expect(
      item.isVisibleTo(BeakPanelAccess.anonymous, {
        model.table: const BeakResource(model: model),
      }),
      isTrue,
    );
  });

  group('the shell view model', () {
    test('reads the record of the page and clears it with no page', () async {
      final source = FakeDataSource(
        records: {
          'notes': {
            'n1': BeakRecord.fromRow(const {'id': 'n1', 'title': 'First'}),
          },
        },
      );
      final viewModel = BeakShellViewModel(source);
      addTearDown(viewModel.dispose);
      const resource = BeakResource(model: NoteModel());

      await viewModel.loadRecord(resource, 'n1');
      expect(viewModel.record.value?['title']?.raw, 'First');

      await viewModel.loadRecord(null, null);
      expect(viewModel.record.value, isNull);
    });

    test('counts the rows of a counted destination', () async {
      final source = FakeDataSource(
        records: {
          'notes': {
            'n1': BeakRecord.fromRow(const {'id': 'n1', 'title': 'First'}),
            'n2': BeakRecord.fromRow(const {'id': 'n2', 'title': 'Second'}),
          },
        },
      );
      final viewModel = BeakShellViewModel(source);
      addTearDown(viewModel.dispose);
      const item = BeakNavigationItem.resource(NoteModel(), showCount: true);

      await viewModel.loadCounts([
        (item: item, resource: const BeakResource(model: NoteModel())),
      ]);

      expect(viewModel.counts.value[item.route], 2);
    });
  });
}
