import 'package:flutter/material.dart';

/// A dropdown with the available `loadMoreThreshold` distances.
class ThresholdSelector extends StatelessWidget {
  /// Creates a [ThresholdSelector].
  const ThresholdSelector({
    required this.notifier,
    super.key,
  });

  static const _options = <double>[0, 100, 200, 400];

  /// Holds the selected distance.
  final ValueNotifier<double> notifier;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: notifier,
      builder: (context, value, child) {
        return DropdownButton<double>(
          value: value,
          items: _options.map((option) {
            return DropdownMenuItem<double>(
              value: option,
              child: Text('${option.toInt()}'),
            );
          }).toList(),
          onChanged: (newValue) {
            if (newValue != null) notifier.value = newValue;
          },
        );
      },
    );
  }
}
