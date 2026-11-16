import 'dart:async';

import 'package:flutter_hooks/flutter_hooks.dart';

/// The current local time, refreshed at the start of every hour.
///
/// One timer, cancelled with the widget, rebuilds it at each hour boundary,
/// so a screen that names the time of day or the calendar day stays current
/// without polling.
DateTime useBeakHour([DateTime Function() clock = DateTime.now]) {
  final now = useState(clock());
  useEffect(() {
    Timer? timer;
    void schedule() {
      final current = clock();
      final nextHour = DateTime(
        current.year,
        current.month,
        current.day,
        current.hour + 1,
      );
      timer = Timer(nextHour.difference(current), () {
        now.value = clock();
        schedule();
      });
    }

    schedule();
    return () => timer?.cancel();
  }, [clock]);
  return now.value;
}
