# Scroll Infinity Example

A minimal list that loads 20 items at a time:

```dart
import 'package:flutter/material.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

void main() => runApp(const MaterialApp(home: ItemsScreen()));

class ItemsScreen extends StatelessWidget {
  const ItemsScreen({super.key});

  static const _pageSize = 20;

  // Replace it with a request to your API.
  Future<List<String>?> _loadPage(int pageIndex) async {
    await Future<void>.delayed(const Duration(seconds: 1));

    return List.generate(
      _pageSize,
      (index) => 'Item ${pageIndex * _pageSize + index + 1}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ScrollInfinity<String>(
          maxItems: _pageSize,
          loadData: _loadPage,
          itemBuilder: (item, index) => ListTile(title: Text(item)),
        ),
      ),
    );
  }
}
```

A page with fewer than `maxItems` items ends the list. When `loadData`
throws or returns `null`, a "Try Again" button is shown.

## The Example App

This directory contains an app with two examples:

| Example                      | What it shows                                                                                                 |
| ---------------------------- | ------------------------------------------------------------------------------------------------------------- |
| [Catalog](lib/catalog)       | Search and categories that restart the list, an empty state, and a refresh button that follows the controller |
| [Playground](lib/playground) | A form with most properties of the widget, applied to a list with simulated failures                          |

Run it from the root of the repository:

```bash
cd example
flutter run
```
