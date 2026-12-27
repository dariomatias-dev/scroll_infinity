import 'dart:async';

import 'package:example/catalog/catalog_screen.dart';
import 'package:example/playground/config_screen.dart';
import 'package:flutter/material.dart';

/// Lists the available examples.
class HomeScreen extends StatelessWidget {
  /// Creates a [HomeScreen].
  const HomeScreen({super.key});

  void _open(BuildContext context, Widget screen) {
    unawaited(
      Navigator.push<void>(
        context,
        MaterialPageRoute<void>(builder: (context) => screen),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scroll Infinity'),
      ),
      body: ListView(
        children: <Widget>[
          ListTile(
            leading: const Icon(Icons.storefront),
            title: const Text('Catalog'),
            subtitle: const Text(
              'A list with search, categories and an empty state',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(context, const CatalogScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.tune),
            title: const Text('Playground'),
            subtitle: const Text('Try the properties of the widget'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(context, const ConfigScreen()),
          ),
        ],
      ),
    );
  }
}
