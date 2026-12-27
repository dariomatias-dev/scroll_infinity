import 'package:flutter/material.dart';

/// Buttons that change a number between [min] and [max].
class QuantitySelector extends StatelessWidget {
  /// Creates a [QuantitySelector].
  const QuantitySelector({
    required this.notifier,
    this.min = 2,
    this.max = 20,
    super.key,
  });

  /// Holds the selected number.
  final ValueNotifier<int> notifier;

  /// The lowest number that can be selected.
  final int min;

  /// The highest number that can be selected.
  final int max;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: notifier,
      builder: (context, value, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            IconButton(
              icon: const Icon(Icons.remove),
              onPressed: value > min ? () => notifier.value-- : null,
            ),
            SizedBox(
              width: 24,
              child: Center(
                child: Text(
                  '$value',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: value < max ? () => notifier.value++ : null,
            ),
          ],
        );
      },
    );
  }
}
