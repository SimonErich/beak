import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';

/// Shares shell-owned page chrome with generated pages without duplicating it.
final class BeakShellPageScope extends InheritedWidget {
  /// Created by the navigation shell around its current routed page.
  const BeakShellPageScope({
    required this.ownsBreadcrumbs,
    required super.child,
    this._pageRecord,
    super.key,
  });

  /// Whether the current resource trail is visible in the shell header.
  final bool ownsBreadcrumbs;

  /// The records the current page has loaded, by [recordKey], published by
  /// its forms so the shell can name the page without fetching it again.
  final ValueNotifier<Map<String, BeakRecord>>? _pageRecord;

  /// The key a record of [table] with [id] is published under.
  static String recordKey(String table, String id) => '$table/$id';

  /// Whether a page should leave its breadcrumb presentation to the shell.
  static bool hasBreadcrumbs(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<BeakShellPageScope>()
          ?.ownsBreadcrumbs ??
      false;

  /// Reports [record] of [table], loaded under [id], to the shell around
  /// [context].
  ///
  /// Several forms on one page may load the same record with different
  /// relations; their values and relations are merged, so no form's partial
  /// view hides another's. Outside a shell this does nothing.
  static void publishRecord(
    BuildContext context, {
    required String table,
    required String id,
    required BeakRecord record,
  }) {
    final sink = context
        .getInheritedWidgetOfExactType<BeakShellPageScope>()
        ?._pageRecord;
    if (sink == null) return;
    final key = recordKey(table, id);
    final known = sink.value[key];
    sink.value = {
      ...sink.value,
      key: known == null
          ? record
          : BeakRecord(
              values: {...known.values, ...record.values},
              relations: {...known.relations, ...record.relations},
            ),
    };
  }

  @override
  bool updateShouldNotify(BeakShellPageScope oldWidget) =>
      ownsBreadcrumbs != oldWidget.ownsBreadcrumbs ||
      _pageRecord != oldWidget._pageRecord;
}
