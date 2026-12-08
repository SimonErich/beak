import '../query/beak_query_controller.dart';

/// The canonical route paths of a Beak panel — every navigation and route
/// registration derives from these builders, so the path shapes live in
/// exactly one place.
abstract final class BeakRoutes {
  /// The panel's home, which forwards to its first destination.
  static const String home = '/';

  /// The access-denied page.
  static const String forbidden = '/403';

  /// The server-error page.
  static const String serverError = '/500';

  /// The sign-in page.
  static const String login = '/login';

  /// The registration page.
  static const String register = '/register';

  /// The password-recovery page.
  static const String recover = '/recover';

  /// The idle-lock screen.
  static const String lock = '/lock';

  /// The maintenance page.
  static const String maintenance = '/maintenance';

  /// The coming-soon page.
  static const String comingSoon = '/coming-soon';

  /// The name of the path parameter that carries a record id.
  static const String idParameter = 'id';

  /// The route pattern of the create page below the list at [listPath].
  static String createPattern(String listPath) => '$listPath/create';

  /// The route pattern of the show page below the list at [listPath].
  static String showPattern(String listPath) => '$listPath/:$idParameter';

  /// The route pattern of the edit page below the list at [listPath].
  static String editPattern(String listPath) => '${showPattern(listPath)}/edit';

  /// The list page of [table], opened on its [preset] tab when one is
  /// named.
  static String list(String table, {String? preset}) =>
      listAt('/$table', preset: preset);

  /// The list at [path] opened on its [preset] tab, for a screen's own path.
  static String listAt(String path, {String? preset}) => preset == null
      ? path
      : Uri(
          path: path,
          queryParameters: {
            BeakQueryState.uriParameter: BeakQueryState(preset: preset).encoded,
          },
        ).toString();

  /// The create page of [table].
  static String create(String table) => '/$table/create';

  /// The show page of record [id] of [table].
  ///
  /// The id is one path segment: a `/`, `?` or `#` in it is escaped, so a
  /// record keyed by a slug or a code opens the page it names and no other.
  static String show(String table, Object id) =>
      '/$table/${Uri.encodeComponent(id.toString())}';

  /// The edit page of record [id] of [table].
  static String edit(String table, Object id) => '${show(table, id)}/edit';
}
