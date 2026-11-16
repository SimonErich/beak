import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:obers_ui/obers_ui.dart';
import 'package:signals/signals_flutter.dart';

import '../localization/beak_localizations.dart';
import '../overlays/beak_overlays.dart';
import '../panel/beak_theme_controller.dart';
import 'beak_auth_adapter.dart';
import 'beak_auth_view_model.dart';

/// The shell's default account menu: the signed-in account's initials in a
/// round avatar, opening its name and email, the theme choice and sign-out.
///
/// The shell shows it in the top bar's last slot whenever the panel has an
/// authentication adapter and the navigation configures no `userMenu`.
class BeakAccountMenu extends HookWidget {
  /// Creates the account menu for the session in [adapter].
  const BeakAccountMenu({
    required this.adapter,
    this.themeController,
    super.key,
  });

  /// The session authority whose identity is shown and signed out.
  final BeakAuthAdapter adapter;

  /// Offers the theme choice in the menu when given.
  final BeakThemeController? themeController;

  @override
  Widget build(BuildContext context) {
    final strings = BeakLocalizations.of(context);
    final vm = useMemoized(() => BeakAuthViewModel(adapter: adapter), [
      adapter,
    ]);
    useEffect(() => vm.dispose, [vm]);
    final mode = useListenable(themeController)?.value;
    return SignalBuilder(
      builder: (context) {
        final identity = switch (adapter.state.value) {
          BeakAuthAuthenticated(:final identity) => identity,
          _ => null,
        };
        final name = identity?.displayName?.trim();
        final shownName = name == null || name.isEmpty ? null : name;
        final roles = context.theme.resolvedSemanticColors.secondary;
        Future<void> signOut() async {
          final succeeded = await vm.logout();
          if (!succeeded && context.mounted && !vm.isDisposed) {
            final error = vm.error.value;
            if (error != null) {
              BeakOverlays(
                context,
              ).toast(strings.authError(error), level: OiToastLevel.error);
            }
          }
        }

        OiMenuItem themeItem(OiThemeMode value, String label, IconData icon) =>
            OiMenuItem(
              label: label,
              icon: mode == value ? OiIcons.check : icon,
              checked: mode == value,
              onTap: () => themeController!.value = value,
            );

        return OiUserMenu(
          label: strings.accountMenu(shownName),
          userName: shownName ?? strings.signedInAccount,
          userEmail: identity?.email,
          avatar: OiAvatar(
            semanticLabel: strings.accountMenu(shownName),
            initials: beakInitials(shownName ?? identity?.email),
            icon: OiIcons.user,
            size: OiAvatarSize.sm,
            backgroundColor: roles.soft,
            foregroundColor: roles.ink,
          ),
          items: [
            if (themeController != null) ...[
              themeItem(OiThemeMode.light, strings.themeLight, OiIcons.sun),
              themeItem(OiThemeMode.dark, strings.themeDark, OiIcons.moon),
              themeItem(
                OiThemeMode.system,
                strings.themeSystem,
                OiIcons.monitor,
              ),
            ],
            OiMenuItem(
              label: strings.authSignOut,
              icon: OiIcons.logOut,
              destructive: true,
              enabled: !vm.busy.value,
              onTap: signOut,
            ),
          ],
        );
      },
    );
  }
}

/// Up to two initials of [name]: the first letters of its first and last
/// word, or of an email's local part. Null for an empty name.
String? beakInitials(String? name) {
  final text = name?.split('@').first.trim() ?? '';
  final words = text
      .split(RegExp(r'[\s._-]+'))
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) return null;
  final first = words.first.characters.first;
  final last = words.length > 1 ? words.last.characters.first : '';
  return '$first$last'.toUpperCase();
}
