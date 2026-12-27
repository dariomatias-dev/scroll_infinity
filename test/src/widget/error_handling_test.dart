import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

import '../../helpers.dart';

void main() {
  // Tests related to error states and retry logic.
  group('ScrollInfinity Error Handling and Retries', () {
    testWidgets(
      'Stops the viewport-fill loop when the list never becomes '
      'scrollable',
      (tester) async {
        var callCount = 0;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              loadData: (page) async {
                callCount++;
                return List.generate(10, (i) => 'Item $i');
              },
              // Zero-extent items keep maxScrollExtent at 0 forever, so
              // the auto-fill check would otherwise fetch endlessly.
              itemBuilder: (item, index) => const SizedBox.shrink(),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // One initial fetch plus at most _maxViewportFillFetches (10)
        // fetches attempting to fill the viewport.
        expect(callCount, 11);
      },
    );

    testWidgets(
      'Offers "Load More" once the viewport-fill limit is reached',
      (tester) async {
        var callCount = 0;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<int>(
              maxItems: 10,
              loadData: (page) async {
                callCount++;
                return List.generate(10, (i) => page * 10 + i);
              },
              // The first 15 pages are filtered out while building.
              itemBuilder: (item, index) {
                return item < 150
                    ? const SizedBox.shrink()
                    : SizedBox(height: 100, child: Text('Item $item'));
              },
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(callCount, 11);
        expect(find.text('Load More'), findsOneWidget);

        await tester.tap(find.text('Load More'));
        await tester.pumpAndSettle();

        // The tap restores automatic loading, which stops at the first
        // page that fills the viewport.
        expect(callCount, 16);
        expect(find.text('Item 150'), findsOneWidget);
        expect(find.text('Load More'), findsNothing);
      },
    );

    testWidgets(
      'A failed fetch is not retried when the viewport is resized',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(400, 300);
        addTearDown(tester.view.reset);

        var callCount = 0;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              loadData: (page) {
                callCount++;
                return mockLoadData(page, throwErrorOnPage: true);
              },
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        tester.view.physicalSize = const Size(400, 900);
        await tester.pumpAndSettle();

        expect(callCount, 1);
        expect(find.text('Try Again'), findsOneWidget);
      },
    );

    testWidgets(
      'Shows error widget and retries on tap',
      (tester) async {
        var callCount = 0;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              loadData: (page) {
                callCount++;
                return mockLoadData(page, throwErrorOnPage: true);
              },
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.text('Try Again'), findsOneWidget);
        expect(callCount, 1);

        await tester.tap(find.text('Try Again'));
        await tester.pumpAndSettle();

        // The retry keeps failing, so the trigger stays on screen.
        expect(find.text('Try Again'), findsOneWidget);
        expect(callCount, 2);
      },
    );

    testWidgets(
      'Stops retrying after maxRetries and shows limit reached widget',
      (tester) async {
        var callCount = 0;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              maxRetries: 2, // The initial attempt plus 2 retries.
              retryLimitReached: const Text('No more retries allowed'),
              loadData: (page) {
                callCount++;
                throw Exception('Failed to load data');
              },
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        // Initial load fails. It is not a retry, so retries left: 2.
        await tester.pumpAndSettle();
        expect(find.text('Try Again'), findsOneWidget);
        expect(callCount, 1);

        // Retry 1 fails.
        await tester.tap(find.text('Try Again'));
        await tester.pumpAndSettle();
        expect(find.text('Try Again'), findsOneWidget);
        expect(callCount, 2);

        // Retry 2 fails, exhausting maxRetries (2).
        await tester.tap(find.text('Try Again'));
        await tester.pumpAndSettle();

        expect(find.text('Try Again'), findsNothing);
        expect(find.text('No more retries allowed'), findsOneWidget);
        expect(callCount, 3);
      },
    );

    testWidgets(
      'Retries indefinitely when maxRetries is null',
      (tester) async {
        var callCount = 0;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              loadData: (page) {
                callCount++;
                throw Exception('Failed to load data');
              },
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(callCount, 1);

        for (var i = 0; i < 3; i++) {
          await tester.tap(find.text('Try Again'));
          await tester.pumpAndSettle();
        }

        // No limit is ever reached: the retry trigger stays available.
        expect(callCount, 4);
        expect(find.text('Try Again'), findsOneWidget);
        expect(find.text('Retry limit has been reached.'), findsNothing);
      },
    );

    testWidgets(
      'An error replaces the "Load More" button when automaticLoading '
      'is off',
      (tester) async {
        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              automaticLoading: false,
              loadData: (page) => mockLoadData(page, throwErrorOnPage: true),
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // A "Load More" button after an error would be inert, since the
        // error path owns the next fetch.
        expect(find.text('Try Again'), findsOneWidget);
        expect(find.text('Load More'), findsNothing);
      },
    );

    testWidgets(
      'A failed first fetch shows the error footer, not the empty state',
      (tester) async {
        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              maxRetries: 0,
              empty: const Text('Nothing here'),
              loadData: (page) => mockLoadData(page, throwErrorOnPage: true),
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // The list is empty, but it is empty because of an error: the
        // empty state must not claim the data source returned nothing.
        expect(find.text('Retry limit has been reached.'), findsOneWidget);
        expect(find.text('Nothing here'), findsNothing);
      },
    );

    testWidgets(
      'A page that fails while being read adds no items',
      (tester) async {
        var callCount = 0;

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              loadData: (page) async {
                callCount++;

                // `cast` checks each element only when it is read, so the
                // first call fails halfway through the page.
                return <Object>[
                  'Item 0',
                  if (callCount == 1) 1 else 'Item 1',
                ].cast<String>();
              },
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Item 0'), findsNothing);

        await tester.tap(find.text('Try Again'));
        await tester.pumpAndSettle();

        expect(find.text('Item 0'), findsOneWidget);
        expect(find.text('Item 1'), findsOneWidget);
      },
    );

    testWidgets(
      'Shows the error widget when loadData returns null',
      (tester) async {
        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              loadData: (page) async => null,
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Returning `null` (instead of throwing) must also surface the
        // error state.
        expect(find.text('Try Again'), findsOneWidget);
      },
    );

    testWidgets(
      'maxRetries: 0 with an empty retryLimitReached fails silently',
      (tester) async {
        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              maxRetries: 0,
              retryLimitReached: const SizedBox.shrink(),
              loadData: (page) => mockLoadData(page, throwErrorOnPage: true),
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // No retry trigger and no limit message: the failure surfaces
        // through `onError` only.
        expect(find.text('Try Again'), findsNothing);
        expect(find.text('Retry limit has been reached.'), findsNothing);
      },
    );

    testWidgets(
      'Shows the default retry-limit message when no custom widget is '
      'set',
      (tester) async {
        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 10,
              maxRetries: 0,
              loadData: (page) {
                return mockLoadData(page, throwErrorOnPage: true);
              },
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Retry limit has been reached.'), findsOneWidget);
      },
    );

    testWidgets(
      'A successful fetch restores the retry budget for the next page',
      (tester) async {
        final attemptsByPage = <int, int>{};

        await tester.pumpWidget(
          buildTestableWidget(
            ScrollInfinity<String>(
              maxItems: 2,
              maxRetries: 1,
              // Manual loading keeps every fetch explicit, so the retry
              // count is not moved by a viewport-fill fetch.
              automaticLoading: false,
              loadData: (page) {
                final attempt = (attemptsByPage[page] ?? 0) + 1;
                attemptsByPage[page] = attempt;

                // Page 0 fails once and then succeeds; page 1 always fails.
                return mockLoadData(
                  page,
                  totalItems: 4,
                  maxItemsPerPage: 2,
                  throwErrorOnPage: page == 1 || attempt == 1,
                  errorPage: page,
                );
              },
              itemBuilder: (item, index) => Text(item),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // First failure of page 0: one retry is still allowed.
        expect(find.text('Try Again'), findsOneWidget);

        await tester.tap(find.text('Try Again'));
        await tester.pumpAndSettle();

        expect(find.text('Item 0'), findsOneWidget);
        expect(find.text('Load More'), findsOneWidget);

        await tester.tap(find.text('Load More'));
        await tester.pumpAndSettle();

        // The retry budget is per attempt streak, not cumulative: the
        // success on page 0 cleared the earlier failure, so this first
        // failure of page 1 still offers a retry.
        expect(attemptsByPage[1], 1);
        expect(find.text('Try Again'), findsOneWidget);
        expect(find.text('Retry limit has been reached.'), findsNothing);

        await tester.tap(find.text('Try Again'));
        await tester.pumpAndSettle();

        // Two consecutive failures do exhaust `maxRetries: 1`.
        expect(attemptsByPage[1], 2);
        expect(find.text('Retry limit has been reached.'), findsOneWidget);
      },
    );
  });
}
