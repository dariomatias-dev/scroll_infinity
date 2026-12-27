import 'package:example/catalog/catalog_screen.dart';
import 'package:example/home_screen.dart';
import 'package:example/playground/config_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (title, screen) in [
    ('Catalog', CatalogScreen),
    ('Playground', ConfigScreen),
  ]) {
    testWidgets('The home screen opens $title', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

      await tester.tap(find.text(title));
      await tester.pumpAndSettle();

      expect(find.byType(screen), findsOneWidget);
    });
  }
}
