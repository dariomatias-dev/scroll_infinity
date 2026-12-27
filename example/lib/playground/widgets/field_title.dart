import 'package:flutter/material.dart';

/// The title of a group of options.
class FieldTitle extends StatelessWidget {
  /// Creates a [FieldTitle].
  const FieldTitle({
    required this.title,
    super.key,
  });

  /// The text to show.
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: 8,
      ),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleLarge,
      ),
    );
  }
}
