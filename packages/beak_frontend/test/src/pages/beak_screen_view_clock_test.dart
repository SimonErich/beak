import 'package:beak_frontend/beak_frontend.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:obers_ui/obers_ui.dart';

void main() {
  late DateTime now;
  late int mounts;

  setUp(() {
    now = DateTime(2026, 11, 18, 23, 30);
    mounts = 0;
  });

  BeakScreen screen() => BeakScreen(
    path: '/',
    title: 'Overview',
    icon: const BeakIconToken(OiIcons.layoutDashboard),
    heading: (context) => BeakScreenHeading(
      title: now.hour < 12 ? 'Good morning' : 'Good evening',
      subtitle: '${now.day}.${now.month}.',
    ),
    body: BeakWidgetBlock(
      (context) => HookBuilder(
        builder: (context) {
          useEffect(() {
            mounts++;
            return null;
          }, const []);
          return const Text('Body');
        },
      ),
    ),
  );

  Future<void> pump(WidgetTester tester, BeakScreen screen) async {
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      OiApp(
        theme: OiThemeData.light(),
        home: BeakScreenView(screen: screen, clock: () => now),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows the heading the screen builds', (tester) async {
    await pump(tester, screen());

    expect(find.text('Good evening'), findsOneWidget);
    expect(find.text('18.11.'), findsOneWidget);
    expect(find.text('Overview'), findsNothing);
  });

  testWidgets('a screen without a heading shows its title', (tester) async {
    await pump(
      tester,
      const BeakScreen(
        path: '/',
        title: 'Overview',
        icon: BeakIconToken(OiIcons.layoutDashboard),
        body: BeakTextBlock('Body'),
      ),
    );

    expect(find.text('Overview'), findsOneWidget);
  });

  testWidgets('the heading follows the clock and the body stays mounted '
      'within a day', (tester) async {
    now = DateTime(2026, 11, 18, 8, 30);
    await pump(tester, screen());
    expect(find.text('Good morning'), findsOneWidget);

    now = DateTime(2026, 11, 18, 12, 0);
    await tester.pump(const Duration(minutes: 31));
    await tester.pump();

    expect(find.text('Good evening'), findsOneWidget);
    expect(mounts, 1);
  });

  testWidgets('the body is built again when the day changes', (tester) async {
    await pump(tester, screen());
    expect(mounts, 1);

    now = DateTime(2026, 11, 19, 0, 0);
    await tester.pump(const Duration(minutes: 31));
    await tester.pump();

    expect(find.text('19.11.'), findsOneWidget);
    expect(mounts, 2);
  });
}
