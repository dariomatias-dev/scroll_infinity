import 'package:example/catalog/catalog_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Catalog screen', () {
    Future<void> openCatalog(WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: CatalogScreen()));
      await tester.pumpAndSettle();
    }

    testWidgets('Selecting a category replaces the list', (tester) async {
      await openCatalog(tester);
      expect(find.text('Book 1'), findsOneWidget);

      await tester.tap(find.text('Games'));
      await tester.pumpAndSettle();

      expect(find.text('Game 1'), findsOneWidget);
      expect(find.text('Book 1'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Searching filters the list once the typing stops', (
      tester,
    ) async {
      await openCatalog(tester);

      await tester.enterText(find.byType(TextField), '45');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Book 1'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(find.text('Book 45'), findsOneWidget);
      expect(find.text('Book 1'), findsNothing);
    });

    testWidgets('A search without results shows the empty state', (
      tester,
    ) async {
      await openCatalog(tester);

      await tester.enterText(find.byType(TextField), 'chair');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.text('No books match "chair".'), findsOneWidget);
    });

    testWidgets('The refresh button is disabled during a fetch', (
      tester,
    ) async {
      IconButton refreshButton() {
        return tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.refresh),
        );
      }

      await openCatalog(tester);
      expect(refreshButton().onPressed, isNotNull);

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pump();
      await tester.pump();
      expect(refreshButton().onPressed, isNull);

      await tester.pumpAndSettle();
      expect(refreshButton().onPressed, isNotNull);
    });
  });
}
