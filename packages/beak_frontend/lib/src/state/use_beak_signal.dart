import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:signals/signals.dart';

/// The current value of [source], rebuilding the calling widget whenever it
/// changes.
///
/// For a widget that reads a view model's `ReadonlySignal` in its own build.
/// The subscription ends with the widget or when [source] changes.
///
/// ```dart
/// final unread = useBeakSignal(viewModel.unread);
/// ```
T useBeakSignal<T>(ReadonlySignal<T> source) {
  final value = useState(source.peek());
  useEffect(() {
    value.value = source.peek();
    return source.subscribe((next) => value.value = next);
  }, [source]);
  return value.value;
}
