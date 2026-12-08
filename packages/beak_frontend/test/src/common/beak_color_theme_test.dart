import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/beak_frontend.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:obers_ui/obers_ui.dart';

void main() {
  final colors = OiThemeData.light().colors;

  test('every colour names its swatch, secondary the accent, muted none', () {
    expect(BeakColor.primary.swatchOf(colors), same(colors.primary));
    expect(BeakColor.secondary.swatchOf(colors), same(colors.accent));
    expect(BeakColor.success.swatchOf(colors), same(colors.success));
    expect(BeakColor.warning.swatchOf(colors), same(colors.warning));
    expect(BeakColor.error.swatchOf(colors), same(colors.error));
    expect(BeakColor.info.swatchOf(colors), same(colors.info));
    expect(BeakColor.muted.swatchOf(colors), isNull);
  });

  test('a colour resolves to its swatch base, muted to the muted text', () {
    for (final color in BeakColor.values) {
      expect(
        color.colorOf(colors),
        color == BeakColor.muted
            ? colors.textMuted
            : color.swatchOf(colors)!.base,
      );
    }
  });

  test('badge colours keep the meaning; the legacy mapping agrees', () {
    expect(
      {for (final color in BeakColor.values) color: color.badge},
      {
        BeakColor.primary: OiBadgeColor.primary,
        BeakColor.secondary: OiBadgeColor.accent,
        BeakColor.success: OiBadgeColor.success,
        BeakColor.warning: OiBadgeColor.warning,
        BeakColor.error: OiBadgeColor.error,
        BeakColor.info: OiBadgeColor.info,
        BeakColor.muted: OiBadgeColor.neutral,
      },
    );
    for (final color in BeakColor.values) {
      expect(oiBadgeColorFor(color), color.badge);
    }
  });

  testWidgets('resolve reads the ambient theme', (tester) async {
    final dark = OiThemeData.dark();
    Color? resolved;
    await tester.pumpWidget(
      OiApp(
        theme: dark,
        home: Builder(
          builder: (context) {
            resolved = BeakColor.warning.resolve(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(resolved, dark.colors.warning.base);
  });
}
