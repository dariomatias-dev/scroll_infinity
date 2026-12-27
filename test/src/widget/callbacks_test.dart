import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

import '../../helpers.dart';

void main() {
  // Tests for the `onError`, `onItemsLoaded` and `onEndOfList` hooks.
  group('ScrollInfinity Analytics Callbacks', () {
    testWidgets(
      'onError receives the exception thrown by loadData',
      (tester) async {
        Object? capturedError;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              onError: (error, _) => capturedError = error,
              loadData: (page) {
                return mockLoadData(page, throwErrorOnPage: true);
              },
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(capturedError, isA<Exception>());
        expect(capturedError.toString(), contains('Failed to load data'));
      },
    );

    testWidgets(
      'onError receives the stack trace of the exception',
      (tester) async {
        StackTrace? capturedStackTrace;

        Future<List<String>?> loadBrokenPage(int page) async {
          throw const FormatException('Unexpected response');
        }

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              onError: (_, stackTrace) => capturedStackTrace = stackTrace,
              loadData: loadBrokenPage,
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(capturedStackTrace.toString(), contains('loadBrokenPage'));
      },
    );

    testWidgets(
      'onError receives a synthetic exception when loadData returns null',
      (tester) async {
        Object? capturedError;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              onError: (error, _) => capturedError = error,
              loadData: (page) async => null,
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(capturedError, isA<Exception>());
      },
    );

    for (final handled in [true, false]) {
      testWidgets(
        'A failure is ${handled ? 'not ' : ''}printed '
        '${handled ? 'with' : 'without'} onError',
        (tester) async {
          final messages = <String?>[];
          final originalDebugPrint = debugPrint;
          debugPrint = (message, {wrapWidth}) => messages.add(message);

          // The test binding requires `debugPrint` back before the test
          // ends, which is too early for `addTearDown`.
          try {
            await tester.pumpWidget(
              buildTestableWidget(
                ScrollInfinity<String>(
                  maxItems: 10,
                  onError: handled ? (_, _) {} : null,
                  loadData: (page) {
                    return mockLoadData(page, throwErrorOnPage: true);
                  },
                  itemBuilder: (item, index) => Text(item),
                ),
              ),
            );

            await tester.pumpAndSettle();
          } finally {
            debugPrint = originalDebugPrint;
          }

          if (handled) {
            expect(messages, isEmpty);
          } else {
            expect(
              messages.first,
              allOf(contains('page 0'), contains('Failed to load data')),
            );
          }
        },
      );
    }

    testWidgets(
      'onError is not called when loadData succeeds',
      (tester) async {
        var called = false;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 5,
              onError: (_, _) => called = true,
              loadData: (page) {
                return mockLoadData(page, totalItems: 5, maxItemsPerPage: 5);
              },
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(called, isFalse);
      },
    );

    testWidgets(
      'onItemsLoaded receives the raw items returned by loadData',
      (tester) async {
        final loadedBatches = <List<String>>[];

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 5,
              onItemsLoaded: loadedBatches.add,
              loadData: (page) {
                return mockLoadData(page, totalItems: 5, maxItemsPerPage: 5);
              },
              itemBuilder: (item, index) {
                return SizedBox(height: 150, child: Text(item));
              },
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(loadedBatches, [
          ['Item 0', 'Item 1', 'Item 2', 'Item 3', 'Item 4'],
        ]);
      },
    );

    testWidgets(
      'onItemsLoaded is not called when loadData fails',
      (tester) async {
        var called = false;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              onItemsLoaded: (_) => called = true,
              loadData: (page) {
                return mockLoadData(page, throwErrorOnPage: true);
              },
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(called, isFalse);
      },
    );

    testWidgets(
      'onEndOfList fires once when a short page ends the list',
      (tester) async {
        var endCount = 0;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              onEndOfList: () => endCount++,
              loadData: (page) => mockLoadData(page, totalItems: 25),
              itemBuilder: (item, index) {
                return SizedBox(height: 100, child: Text(item));
              },
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Pages 0 and 1 are full; only page 2 (5 of 10 items) ends it.
        expect(endCount, 0);

        await tester.drag(find.byType(ListView), const Offset(0, -3000));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView), const Offset(0, -3000));
        await tester.pumpAndSettle();

        expect(endCount, 1);

        // Scrolling around the exhausted list must not fire it again.
        await tester.drag(find.byType(ListView), const Offset(0, -3000));
        await tester.pumpAndSettle();

        expect(find.text('Item 24'), findsOneWidget);
        expect(endCount, 1);
      },
    );

    testWidgets(
      'onEndOfList fires when the very first page is empty',
      (tester) async {
        var endCount = 0;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              onEndOfList: () => endCount++,
              loadData: (page) => mockLoadData(page, totalItems: 0),
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(endCount, 1);
        expect(find.text('No items found.'), findsOneWidget);
      },
    );

    testWidgets(
      'onEndOfList fires again after a reset reaches the end',
      (tester) async {
        final controller = ScrollInfinityController();
        var endCount = 0;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              controller: controller,
              onEndOfList: () => endCount++,
              loadData: (page) => mockLoadData(page, totalItems: 3),
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(endCount, 1);

        controller.refresh();
        await tester.pumpAndSettle();

        // A reset starts a new pagination cycle, which ends again.
        expect(endCount, 2);
      },
    );

    testWidgets(
      'onEndOfList fires after onItemsLoaded for the same page',
      (tester) async {
        final events = <String>[];

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              onItemsLoaded: (items) => events.add('items:${items.length}'),
              onEndOfList: () => events.add('end'),
              loadData: (page) => mockLoadData(page, totalItems: 3),
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(events, ['items:3', 'end']);
      },
    );

    testWidgets(
      'An exception thrown by onItemsLoaded is reported without failing '
      'the fetch',
      (tester) async {
        final errors = <Object>[];

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              onItemsLoaded: (_) => throw StateError('analytics'),
              onError: (error, _) => errors.add(error),
              loadData: (page) => mockLoadData(page, totalItems: 3),
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(tester.takeException(), isStateError);
        expect(find.text('Item 0'), findsOneWidget);
        expect(find.text('Try Again'), findsNothing);

        // `onError` is about `loadData`, which succeeded.
        expect(errors, isEmpty);
      },
    );

    testWidgets(
      'An exception thrown by onItemsLoaded does not suppress onEndOfList',
      (tester) async {
        var endCount = 0;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              onItemsLoaded: (_) => throw StateError('analytics'),
              onEndOfList: () => endCount++,
              loadData: (page) => mockLoadData(page, totalItems: 3),
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(tester.takeException(), isStateError);
        expect(endCount, 1);
      },
    );

    testWidgets(
      'An exception thrown by onEndOfList is reported without showing an '
      'error',
      (tester) async {
        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              onEndOfList: () => throw StateError('analytics'),
              loadData: (page) => mockLoadData(page, totalItems: 3),
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(tester.takeException(), isStateError);
        expect(find.text('Item 0'), findsOneWidget);
        expect(find.text('Try Again'), findsNothing);
      },
    );

    // Both failure kinds, since each one reaches `onError` differently.
    for (final returnsNull in [true, false]) {
      testWidgets(
        'An exception thrown by onError keeps the retry available when '
        'loadData ${returnsNull ? 'returns null' : 'throws'}',
        (tester) async {
          var errorCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                maxRetries: 1,
                onError: (_, _) {
                  errorCount++;
                  throw StateError('logger');
                },
                loadData: (page) async {
                  if (returnsNull) return null;

                  throw Exception('Failed to load data');
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          // Not `pumpAndSettle`: a stuck loading indicator never settles.
          await tester.pump();
          await tester.pump();

          expect(tester.takeException(), isStateError);
          expect(errorCount, 1);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          expect(find.text('Try Again'), findsOneWidget);
        },
      );
    }

    testWidgets(
      'onError can rebuild the parent when loadData throws synchronously',
      (tester) async {
        Object? lastError;

        await tester.pumpWidget(
          buildTestableWidget(
            StatefulBuilder(
              builder: (context, setState) {
                return Column(
                  children: [
                    Text('Failed: ${lastError != null}'),
                    Expanded(
                      child: ScrollInfinity<String>(
                        maxItems: 10,
                        onError: (error, _) {
                          setState(() => lastError = error);
                        },
                        // Not `async`, so it throws during `initState`.
                        loadData: (page) => throw Exception('Offline'),
                        itemBuilder: (item, index) => Text(item),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Failed: true'), findsOneWidget);
        expect(find.text('Try Again'), findsOneWidget);
      },
    );

    testWidgets(
      'onItemsLoaded can rebuild the parent when loadData completes '
      'synchronously',
      (tester) async {
        var loadedCount = 0;

        await tester.pumpWidget(
          buildTestableWidget(
            StatefulBuilder(
              builder: (context, setState) {
                return Column(
                  children: [
                    Text('Loaded: $loadedCount'),
                    Expanded(
                      child: ScrollInfinity<String>(
                        maxItems: 10,
                        onItemsLoaded: (items) {
                          setState(() => loadedCount += items.length);
                        },
                        // What an in-memory cache would return.
                        loadData: (page) => SynchronousFuture(['Cached']),
                        itemBuilder: (item, index) => Text(item),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Loaded: 1'), findsOneWidget);
        expect(find.text('Cached'), findsOneWidget);
      },
    );
  });
}
