import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/beak_frontend.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:obers_ui/obers_ui.dart';
import 'package:signals/signals.dart';

import '../../support/panel_fixtures.dart';

final class _SignedIn extends BeakAuthAdapter {
  _SignedIn(BeakAuthIdentity identity)
    : _state = signal<BeakAuthState>(BeakAuthAuthenticated(identity));

  final Signal<BeakAuthState> _state;

  @override
  ReadonlySignal<BeakAuthState> get state => _state;

  @override
  Future<BeakResult<void>> login({
    required String email,
    required String password,
  }) async => const BeakOk(null);

  @override
  Future<BeakResult<void>> logout() async {
    _state.value = const BeakAuthGuest();
    return const BeakOk(null);
  }

  @override
  Future<BeakResult<void>> refresh() async => const BeakOk(null);
}

BeakGlobalAction _open(String key) => BeakGlobalAction(
  key: key,
  label: 'Open $key',
  icon: OiIcons.tag,
  onExecute: (context) async {},
);

BeakPanelConfig _config({
  BeakAuthConfig? auth,
  List<BeakGlobalAction>? globals,
}) => BeakPanelConfig(
  title: 'Beak Admin',
  apiBaseUrl: 'http://localhost:8080',
  auth: auth,
  resources: [
    BeakResource(
      model: const NoteModel(),
      icon: const BeakIconToken(OiIcons.notebook),
      globalActions: globals ?? const [],
    ),
    const BeakResource(
      model: LabelModel(),
      icon: BeakIconToken(OiIcons.tag),
      title: 'Tags',
    ),
  ],
  navigation: const BeakNavigation(
    sections: [
      BeakNavigationSection(
        key: 'work',
        label: 'Workspace',
        icon: OiIcons.layoutDashboard,
        items: [
          BeakNavigationItem.resource(NoteModel()),
          BeakNavigationItem.resource(LabelModel()),
        ],
      ),
    ],
  ),
);

Future<GoRouter> _pump(WidgetTester tester, BeakPanelConfig config) async {
  await tester.binding.setSurfaceSize(const Size(1280, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    BeakPanel(config: config, dataSource: FakeDataSource()),
  );
  await tester.pumpAndSettle();
  return GoRouter.of(tester.element(find.byType(OiAppShell)));
}

void main() {
  group('beakInitials', () {
    test('takes the first letters of the first and last word', () {
      expect(beakInitials('Sabine Hoffmann'), 'SH');
      expect(beakInitials('Anna Maria Berger'), 'AB');
      expect(beakInitials('anna'), 'A');
    });

    test("reads an email's local part", () {
      expect(beakInitials('marie.novak@example.com'), 'MN');
    });

    test('is null without a name', () {
      expect(beakInitials(null), isNull);
      expect(beakInitials('  '), isNull);
    });
  });

  group('account menu', () {
    testWidgets('shows the account and holds the theme and sign-out', (
      tester,
    ) async {
      final auth = _SignedIn(
        const BeakAuthIdentity(
          id: 'u1',
          displayName: 'Sabine Hoffmann',
          email: 'sabine@example.com',
        ),
      );
      await _pump(tester, _config(auth: BeakAuthConfig(adapter: auth)));

      expect(find.text('SH'), findsOneWidget);
      // Sign-out and the theme left the top bar for the menu.
      expect(find.text('Sign out'), findsNothing);
      expect(find.byType(OiThemeToggle), findsNothing);

      await tester.tap(find.byType(OiUserMenu));
      await tester.pumpAndSettle();

      expect(find.text('Sabine Hoffmann'), findsOneWidget);
      expect(find.text('sabine@example.com'), findsOneWidget);
      expect(find.text('Dark theme'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);
    });

    testWidgets('names an unnamed account by its state', (tester) async {
      final auth = _SignedIn(const BeakAuthIdentity(id: 'u1'));
      await _pump(tester, _config(auth: BeakAuthConfig(adapter: auth)));

      await tester.tap(find.byType(OiUserMenu));
      await tester.pumpAndSettle();

      expect(find.text('Signed in'), findsOneWidget);
    });
  });

  group('top bar', () {
    testWidgets('names the current page, not only its workspace', (
      tester,
    ) async {
      final router = await _pump(tester, _config());
      router.go('/labels');
      await tester.pumpAndSettle();

      final shell = tester.widget<OiAppShell>(find.byType(OiAppShell));
      expect(shell.title, 'Tags');
    });
  });

  group('not-found page', () {
    testWidgets('keeps the shell and suggests navigation destinations', (
      tester,
    ) async {
      final router = await _pump(tester, _config());
      router.go('/unicorns');
      await tester.pumpAndSettle();

      expect(find.byType(OiAppShell), findsOneWidget);
      expect(find.byType(BeakNotFoundPage), findsOneWidget);
      expect(find.text('Were you looking for one of these?'), findsOneWidget);
      expect(find.text('Copy reference'), findsOneWidget);
      expect(find.textContaining('/unicorns'), findsWidgets);

      await tester.tap(
        find.descendant(
          of: find.byType(BeakNotFoundPage),
          matching: find.text('Tags'),
        ),
      );
      await tester.pumpAndSettle();

      expect(router.routeInformationProvider.value.uri.path, '/labels');
    });
  });

  group('global actions', () {
    testWidgets('up to three stay buttons with their names', (tester) async {
      await _pump(tester, _config(globals: [_open('a'), _open('b')]));

      expect(find.text('Open a'), findsOneWidget);
      expect(find.byType(BeakActionMenu), findsNothing);
    });

    testWidgets('more than three become one labelled menu', (tester) async {
      await _pump(
        tester,
        _config(globals: [_open('a'), _open('b'), _open('c'), _open('d')]),
      );

      expect(find.byType(BeakActionMenu), findsOneWidget);
      expect(find.text('Open a'), findsNothing);

      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();

      for (final key in ['a', 'b', 'c', 'd']) {
        expect(find.text('Open $key'), findsOneWidget);
      }
    });
  });

  group('page record publishing', () {
    testWidgets('forms loading one record merge their relations', (
      tester,
    ) async {
      final sink = ValueNotifier<Map<String, BeakRecord>>(const {});
      addTearDown(sink.dispose);
      late BuildContext inner;
      await tester.pumpWidget(
        BeakShellPageScope(
          ownsBreadcrumbs: false,
          pageRecord: sink,
          child: Builder(
            builder: (context) {
              inner = context;
              return const SizedBox();
            },
          ),
        ),
      );

      BeakShellPageScope.publishRecord(
        inner,
        table: 'products',
        id: 'p1',
        record: const BeakRecord(
          values: {'id': BeakStringValue('p1')},
          relations: {
            'translations': [
              BeakRecord(values: {'name': BeakStringValue('Lasagne')}),
            ],
          },
        ),
      );
      BeakShellPageScope.publishRecord(
        inner,
        table: 'products',
        id: 'p1',
        record: const BeakRecord(
          values: {'sku': BeakStringValue('L-1')},
          relations: {'allergens': []},
        ),
      );

      final record =
          sink.value[BeakShellPageScope.recordKey('products', 'p1')]!;
      expect(record['sku']?.raw, 'L-1');
      expect(record['id']?.raw, 'p1');
      expect(record.relations.keys, containsAll(['translations', 'allergens']));
    });
  });
}
