import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/beak_frontend.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => BeakLabels.language = null);

  Widget host(Locale locale) => Localizations(
    locale: locale,
    delegates: const [DefaultWidgetsLocalizations.delegate],
    child: const BeakLabelLanguage(child: SizedBox()),
  );

  testWidgets('the surrounding locale sets the label language', (tester) async {
    await tester.pumpWidget(host(const Locale('de')));
    expect(BeakLabels.language, 'de');

    await tester.pumpWidget(host(const Locale('en')));
    expect(BeakLabels.language, 'en');
  });

  testWidgets('a rebuild in the same language leaves the value alone', (
    tester,
  ) async {
    await tester.pumpWidget(host(const Locale('de')));
    BeakLabels.language = 'fr';

    await tester.pumpWidget(host(const Locale('de')));

    expect(BeakLabels.language, 'fr');
  });
}
