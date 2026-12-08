# beak_test_flutter

The Flutter half of Beak's testing toolkit: a route sweep that mounts a panel
at phone and desktop widths and opens every screen an identity may see,
failing on a build exception or a rendered `ErrorWidget`.

Part of [Beak](https://github.com/SimonErich/beak), a configuration-driven
admin-panel framework for Dart and Flutter.

## When you depend on it

Add it as a dev dependency of a Beak panel when you want one widget test that
proves every route renders. The pure Dart toolkit (the in-memory data source,
record factories, the data source contract) lives in
[`beak_test`](https://github.com/SimonErich/beak/tree/main/packages/beak_test),
which this package builds on.

## Sweep every route

`beakRouteSweep` opens every visible list, create, show and edit route for the
resources and pages the identity may see, at 375 and 1280 pixels wide by
default. It catches the failures that only appear on a real screen: an overflow
at a narrow width, a form that throws while building a field, a detail page
that breaks on a missing record.

```dart
import 'package:beak/panel.dart';
import 'package:beak/testing.dart';
import 'package:beak_test_flutter/beak_test_flutter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('every route renders', (tester) async {
    final visited = await beakRouteSweep(
      tester,
      shopConfig,
      dataSource: InMemoryBeakDataSource(registry: shopConfig.buildRegistry())
        ..seed(const ProductModel(), [beakFakeRecord(const ProductModel())]),
      identity: const BeakAuthIdentity(
        id: 'admin',
        roles: {'adminRead', 'adminWrite'},
      ),
    );
    expect(visited, isNotEmpty);
  });
}
```

It returns the visited routes as `<width>:<path>`, for example
`375:/products/create`. Without a data source it sweeps an empty in-memory
one, and a detail route opens the page's not-found state.

A panel whose configuration is built in a localized context, as
`BeakLocalizedPanel` builds it, uses `beakLocalizedRouteSweep` with the locale
and the app's localization delegates. It also proves the app's copy resolves in
that locale.

`BeakSignedInAuthAdapter` is the auth adapter the sweep signs in with. Use it
in your own widget tests to open a panel as a fixed account.

## Limits

- **A sweep that sees nothing fails.** When the panel mounts no shell at a
  size, for example because the identity may see no resource or page, the
  sweep throws a `TestFailure` naming the size instead of passing with no
  route visited.
- **Rendering only.** The sweep opens each route and waits for it to settle. It
  does not submit forms or click actions.
- **One record per detail route.** Show and edit routes open the first row the
  data source returns for each model.

## Continue reading

- [Testing](https://simonerich.github.io/beak/shipping/testing/): how a Beak project tests panel, server and data.
- [Writing tests](https://simonerich.github.io/beak/contributing/writing-tests/): the conventions in this repository.

## Status

Pre-1.0 and versioned in lockstep with the other `beak_*` packages (0.9.0). Not on pub.dev yet: depend on it from git with `ref: v0.9.0` once that tag exists, or from a checkout with `path:`. What changed: the [root changelog](https://github.com/SimonErich/beak/blob/main/CHANGELOG.md). Contributing: [CONTRIBUTING.md](https://github.com/SimonErich/beak/blob/main/CONTRIBUTING.md).

## License

Apache-2.0 © Marqably GmbH. See [LICENSE](https://github.com/SimonErich/beak/blob/main/LICENSE).
