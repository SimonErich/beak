import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';

import '../auth/beak_auth_gate.dart';
import 'beak_command_bar.dart';
import 'beak_routes.dart';

/// Routers whose idle lock is closing the panel. A lock is not a decision to
/// abandon the open forms, so their "Leave this form?" question is skipped
/// until the lock screen has replaced the panel.
final Set<GoRouter> _lockingRouters = {};

/// Whether the idle lock of the router above [context] is closing the panel.
bool isBeakPanelLocking(BuildContext context) =>
    _lockingRouters.contains(GoRouter.maybeOf(context));

/// Locks the panel to `/lock` after [timeout] of no pointer or key activity,
/// on every routed page including a full-screen form. Any pointer event resets
/// the countdown; the timer is torn down when the panel unmounts (once
/// navigation reaches the lock screen), so it never fires in a loop. Forms with
/// unsaved changes do not hold the lock back; a form with a draft store keeps
/// its draft, and one without loses its unsaved input.
// --8<-- [start:idleLock]
final class BeakIdleLock extends HookWidget {
  /// Locks the panel around [child] after [timeout] without activity.
  const BeakIdleLock({
    required this.timeout,
    required this.authRefresh,
    required this.child,
    super.key,
  });

  /// How long the panel may sit untouched.
  final Duration timeout;

  /// The router refresh that keeps the panel closed until it is unlocked.
  final BeakAuthRouterRefresh? authRefresh;

  /// The panel under lock.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final router = GoRouter.of(context);

    useEffect(() {
      Timer? timer;
      void schedule() {
        timer?.cancel();
        _lockingRouters.remove(router);
        timer = Timer(timeout, () {
          _lockingRouters.add(router);
          authRefresh?.lock();
          // An open dialog, sheet or command palette would sit above the lock
          // screen; close them before navigating.
          closeBeakCommandBar();
          Navigator.maybeOf(
            context,
            rootNavigator: true,
          )?.popUntil((route) => route.isFirst);
          router.go(BeakRoutes.lock);
        });
      }

      // Keyboard events travel the focus pipeline, not the pointer pipeline
      // — without this hook, typing continuously in a form still locks the
      // panel mid-keystroke and destroys the unsaved input.
      bool onKey(KeyEvent event) {
        schedule();
        return false;
      }

      // A pointer route sees every press, drag and scroll wherever it lands,
      // dialogs and sheets included; a Listener around the shell would not.
      void onPointer(PointerEvent event) {
        if (event is PointerDownEvent ||
            event is PointerMoveEvent ||
            event is PointerSignalEvent) {
          schedule();
        }
      }

      schedule();
      HardwareKeyboard.instance.addHandler(onKey);
      GestureBinding.instance.pointerRouter.addGlobalRoute(onPointer);
      return () {
        GestureBinding.instance.pointerRouter.removeGlobalRoute(onPointer);
        HardwareKeyboard.instance.removeHandler(onKey);
        timer?.cancel();
        _lockingRouters.remove(router);
      };
    }, [timeout, router, authRefresh]);

    return child;
  }
}
// --8<-- [end:idleLock]
