import 'package:flutter/material.dart';

/// A [label] with its [control] at the other end of the row.
class ConfigRow extends StatelessWidget {
  /// Creates a [ConfigRow].
  const ConfigRow({
    required this.label,
    required this.control,
    super.key,
  });

  /// The name of the option.
  final String label;

  /// The widget that changes the option.
  final Widget control;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 4,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Flexible(child: Text(label)),
          control,
        ],
      ),
    );
  }
}
