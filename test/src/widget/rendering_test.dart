import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

import '../../helpers.dart';

void main() {
  // Tests related to the initial rendering and state of the widget.
  group('ScrollInfinity Initial State and Rendering', () {
    testWidgets(
      'Renders header and initial loading indicator',
      (tester) async {
        final completer = Completer<List<String>?>();

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              header: const Text('My Header'),
              loadData: (page) => completer.future,
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        expect(find.text('My Header'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        // Complete the future to avoid widget disposal errors.
        completer.complete([]);
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Displays empty widget when initial fetch is empty',
      (tester) async {
        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              empty: const Text('No Data Found'),
              loadData: (page) => mockLoadData(page, totalItems: 0),
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('No Data Found'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      },
    );

    testWidgets(
      'Renders initialItems immediately, without waiting for loadData',
      (tester) async {
        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              initialItems: const ['Seed 0', 'Seed 1'],
              loadData: (page) => Completer<List<String>?>().future,
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        // A single pump (no pumpAndSettle): the seed items must already
        // be on screen without waiting on `loadData` to resolve.
        await tester.pump();

        expect(find.text('Seed 0'), findsOneWidget);
        expect(find.text('Seed 1'), findsOneWidget);
      },
    );

    testWidgets(
      'initialItems do not advance pagination: the first fetch uses '
      'initialPageIndex',
      (tester) async {
        final requestedPages = <int>[];

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              initialItems: const ['Seed 0'],
              initialPageIndex: 1,
              loadData: (page) {
                requestedPages.add(page);
                return mockLoadData(page);
              },
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // The seed items stand in for page 0, so the caller sets
        // initialPageIndex to 1 and page 0 is never requested.
        expect(requestedPages.first, 1);
        expect(find.text('Seed 0'), findsOneWidget);
      },
    );

    testWidgets(
      'Shows the default empty message when no custom empty widget is '
      'set',
      (tester) async {
        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              loadData: (page) => mockLoadData(page, totalItems: 0),
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('No items found.'), findsOneWidget);
      },
    );
  });

  // Tests for the widget-builder overrides of the default state widgets.
  group('ScrollInfinity Custom State Widgets', () {
    testWidgets(
      'Uses the custom loading widget when provided',
      (tester) async {
        final completer = Completer<List<String>?>();

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              loading: const Text('Custom Loading'),
              loadData: (page) => completer.future,
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        expect(find.text('Custom Loading'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);

        completer.complete([]);
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Uses the custom tryAgainBuilder when provided',
      (tester) async {
        var callCount = 0;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              tryAgainBuilder: (error, action) {
                return ElevatedButton(
                  onPressed: action,
                  child: const Text('Custom Retry'),
                );
              },
              loadData: (page) {
                callCount++;
                // Only the first attempt fails, so the retry succeeds
                // and replaces the footer with the loaded page.
                return mockLoadData(page, throwErrorOnPage: callCount == 1);
              },
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Custom Retry'), findsOneWidget);
        expect(find.text('Try Again'), findsNothing);

        // The `action` passed to the builder must perform the retry.
        await tester.tap(find.text('Custom Retry'));
        await tester.pumpAndSettle();

        expect(callCount, greaterThan(1));
        expect(find.text('Item 0'), findsOneWidget);
        expect(find.text('Custom Retry'), findsNothing);
      },
    );

    testWidgets(
      'tryAgainBuilder receives the exception thrown by loadData',
      (tester) async {
        final failure = Exception('No connection');
        Object? receivedError;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              tryAgainBuilder: (error, action) {
                receivedError = error;
                return Text('Failed: $error');
              },
              loadData: (page) async => throw failure,
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // The very instance thrown, so callers can branch on its type.
        expect(receivedError, same(failure));
        expect(find.text('Failed: $failure'), findsOneWidget);
      },
    );

    testWidgets(
      'tryAgainBuilder receives a synthetic error when loadData returns '
      'null',
      (tester) async {
        Object? receivedError;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              tryAgainBuilder: (error, action) {
                receivedError = error;
                return const Text('Custom Retry');
              },
              loadData: (page) async => null,
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // A `null` return has no exception of its own, so the widget
        // supplies one instead of handing the builder a null error.
        expect(receivedError, isException);
        expect(find.text('Custom Retry'), findsOneWidget);
      },
    );

    testWidgets(
      'Uses the custom loadMoreBuilder when provided',
      (tester) async {
        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 5,
              automaticLoading: false,
              loadMoreBuilder: (action) {
                return ElevatedButton(
                  onPressed: action,
                  child: const Text('Custom Load More'),
                );
              },
              loadData: (page) {
                return mockLoadData(
                  page,
                  totalItems: 25,
                  maxItemsPerPage: 5,
                );
              },
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Custom Load More'), findsOneWidget);
        expect(find.text('Load More'), findsNothing);
        expect(find.text('Item 5'), findsNothing);

        // The `action` passed to the builder must load the next page.
        await tester.tap(find.text('Custom Load More'));
        await tester.pumpAndSettle();

        expect(find.text('Item 5'), findsOneWidget);
        expect(find.text('Custom Load More'), findsOneWidget);
      },
    );
  });
}
