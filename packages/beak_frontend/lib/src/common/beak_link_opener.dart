import 'package:beak_core/beak_core.dart';

import '../actions/beak_uri_action.dart';
import '../localization/beak_localizations.dart';

/// Opens [destination] through [launchBeakUri] and returns a failure as a
/// value, so the widget that offers the link shows it without catching.
///
/// An address that does not parse fails like an unsupported one.
Future<BeakResult<void>> openBeakLink(
  String destination, {
  BeakUriLauncher? launcher,
  BeakLocalizations strings = BeakLocalizations.english,
}) async {
  try {
    await launchBeakUri(
      Uri.tryParse(destination) ?? Uri(),
      launcher: launcher,
      strings: strings,
    );
    return const BeakOk<void>(null);
  } on BeakException catch (error) {
    return BeakErr<void>(error);
  }
}
