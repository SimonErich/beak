import 'package:flutter/widgets.dart';
import 'package:obers_ui/obers_ui.dart';

/// [children] stacked with a hairline between each and none after the last,
/// the way lists of rows read inside a card.
class BeakDividedColumn extends StatelessWidget {
  /// Creates the column.
  const BeakDividedColumn({required this.children, super.key});

  /// The rows, in order.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < children.length; i++)
        DecoratedBox(
          decoration: BoxDecoration(
            border: i == children.length - 1
                ? null
                : Border(
                    bottom: BorderSide(color: context.colors.borderSubtle),
                  ),
          ),
          child: children[i],
        ),
    ],
  );
}
