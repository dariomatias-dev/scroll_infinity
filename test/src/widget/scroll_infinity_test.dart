import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_test/flutter_test.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

/// Mocks the `loadData` function for testing purposes.
///
/// Simulates loading a list of items based on the `pageIndex`.
Future<List<String>?> mockLoadData(
  int pageIndex, {
  int totalItems = 30,
  int maxItemsPerPage = 10,
  bool throwErrorOnPage = false,
  int errorPage = 0,
}) async {
  // Simulate network latency.
  await Future<void>.delayed(
    const Duration(
      milliseconds: 20,
    ),
  );

  if (throwErrorOnPage && pageIndex == errorPage) {
    throw Exception('Failed to load data');
  }

  final start = pageIndex * maxItemsPerPage;
  if (start >= totalItems) {
    return []; // End of the list.
  }

  final end = (start + maxItemsPerPage > totalItems)
      ? totalItems
      : start + maxItemsPerPage;

  return List.generate(end - start, (i) => 'Item ${start + i}');
}

/// Wraps a widget in a MaterialApp to make it testable.
///
/// This is used to ensure that MaterialApp and Scaffold context is
/// available during the test.
///
/// Pass [restorationScopeId] to make the subtree restorable, which state
/// restoration tests need.
Widget buildTestableWidget(Widget child, {String? restorationScopeId}) {
  return MaterialApp(
    restorationScopeId: restorationScopeId,
    home: Scaffold(
      body: Directionality(
        textDirection: TextDirection.ltr,
        child: child,
      ),
    ),
  );
}

void main() {
  group('ScrollInfinity', () {
    // Tests related to the initial rendering and state of the widget.
    group('Initial State and Rendering', () {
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

    // Tests related to fetching data and paginating through the list.
    group('Data Loading and Pagination', () {
      testWidgets(
        'Fetches and displays the first page of items',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 5,
                    maxItemsPerPage: 5,
                  );
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          expect(find.text('Item 0'), findsOneWidget);
          expect(find.text('Item 4'), findsOneWidget);
          expect(find.text('Item 5'), findsNothing);
        },
      );

      testWidgets(
        'Displays "Load More" button and fetches on tap when '
        'automaticLoading is false',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                automaticLoading: false,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 25,
                    maxItemsPerPage: 5,
                  );
                },
                itemBuilder: (item, index) {
                  return SizedBox(
                    height: 100,
                    child: Text(item),
                  );
                },
              ),
            ),
          );

          await tester.pumpAndSettle();
          expect(find.text('Item 0'), findsOneWidget);
          expect(find.text('Item 5'), findsNothing);
          expect(find.text('Load More'), findsOneWidget);

          // Scrolling must not paginate while loading is manual.
          await tester.drag(find.byType(ListView), const Offset(0, -800));
          await tester.pumpAndSettle();
          expect(find.text('Item 5'), findsNothing);

          await tester.tap(find.text('Load More'));
          await tester.pumpAndSettle();

          expect(find.text('Item 5'), findsOneWidget);
          expect(find.text('Load More'), findsNothing);
        },
      );

      testWidgets(
        'Automatically fetches the next page when scrolling within '
        'loadMoreThreshold of the end',
        (tester) async {
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                loadData: (page) {
                  callCount++;
                  return mockLoadData(
                    page,
                    totalItems: 15,
                    maxItemsPerPage: 5,
                  );
                },
                itemBuilder: (item, index) {
                  return SizedBox(height: 300, child: Text(item));
                },
              ),
            ),
          );

          // First page fills (and overflows) the viewport, so the
          // fill-the-screen loop stops after one fetch.
          await tester.pumpAndSettle();
          expect(callCount, 1);
          expect(find.text('Item 5'), findsNothing);

          // Dragging near the bottom must trigger `_onScroll` and fetch
          // the next page automatically (no manual "Load More" tap).
          await tester.drag(find.byType(ListView), const Offset(0, -1400));
          await tester.pumpAndSettle();

          expect(callCount, 2);

          // The fetched page sits past the previous end, so reaching it
          // takes another drag.
          await tester.drag(find.byType(ListView), const Offset(0, -600));
          await tester.pumpAndSettle();

          expect(find.text('Item 5'), findsOneWidget);
        },
      );

      testWidgets(
        'Does not fetch while the scroll stays outside loadMoreThreshold',
        (tester) async {
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                loadMoreThreshold: 0,
                loadData: (page) {
                  callCount++;
                  return mockLoadData(
                    page,
                    totalItems: 15,
                    maxItemsPerPage: 5,
                  );
                },
                itemBuilder: (item, index) {
                  return SizedBox(height: 300, child: Text(item));
                },
              ),
            ),
          );

          await tester.pumpAndSettle();
          expect(callCount, 1);

          // 5 items of 300px in a 600px viewport leave 900px of scroll.
          // A 300px drag stops well short of the end, and with a zero
          // threshold that must not fetch anything.
          await tester.drag(find.byType(ListView), const Offset(0, -300));
          await tester.pumpAndSettle();
          expect(callCount, 1);

          // Reaching the very end does fetch, proving the drag above was
          // a real scroll and not a no-op. The delta overshoots the
          // remaining extent because touch slop eats part of a drag.
          await tester.drag(find.byType(ListView), const Offset(0, -1400));
          await tester.pumpAndSettle();
          expect(callCount, 2);
        },
      );

      testWidgets(
        'A page that loads before the first frame ends fetches no other',
        (tester) async {
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                // No delay, as with cached data: the page lands before the
                // metrics of the loading state are reported.
                loadData: (page) async {
                  callCount++;
                  return List.generate(10, (i) => 'Item ${page * 10 + i}');
                },
                itemBuilder: (item, index) {
                  return SizedBox(height: 200, child: Text(item));
                },
              ),
            ),
          );

          await tester.pumpAndSettle();

          expect(callCount, 1);
        },
      );

      testWidgets(
        'Scrolling before a loaded page is laid out fetches no other',
        (tester) async {
          final scrollController = ScrollController();
          addTearDown(scrollController.dispose);

          final secondPage = Completer<List<String>?>();
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                scrollController: scrollController,
                loadData: (page) {
                  callCount++;
                  return page == 1 ? secondPage.future : mockLoadData(page);
                },
                itemBuilder: (item, index) {
                  return SizedBox(height: 200, child: Text(item));
                },
              ),
            ),
          );

          await tester.pumpAndSettle();

          final end = scrollController.position.maxScrollExtent;
          scrollController.jumpTo(end - 100);
          await tester.pump();
          expect(callCount, 2);

          secondPage.complete(List.generate(10, (i) => 'Item ${10 + i}'));
          await tester.idle();

          // Still the old extent, although the page has already arrived.
          expect(
            scrollController.position.maxScrollExtent,
            lessThan(end + 200),
          );
          scrollController.jumpTo(end - 50);
          await tester.pumpAndSettle();

          expect(callCount, 2);
        },
      );

      testWidgets(
        'Keeps loading when the viewport grows past the loaded items',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(400, 300);
          addTearDown(tester.view.reset);

          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                loadMoreThreshold: 0,
                loadData: (page) {
                  callCount++;
                  return mockLoadData(page, totalItems: 100);
                },
                itemBuilder: (item, index) {
                  return SizedBox(height: 50, child: Text(item));
                },
              ),
            ),
          );

          await tester.pumpAndSettle();
          expect(callCount, 1);

          // 500px of items no longer scroll, so no scroll event can ask for
          // the next page.
          tester.view.physicalSize = const Size(400, 900);
          await tester.pumpAndSettle();

          expect(callCount, 2);
          expect(find.text('Item 10'), findsOneWidget);
        },
      );

      testWidgets(
        'Fills the viewport once the route covering the list is popped',
        (tester) async {
          final navigatorKey = GlobalKey<NavigatorState>();
          var callCount = 0;

          // A deep link builds the home route below an opaque one, where it
          // is never laid out.
          await tester.pumpWidget(
            MaterialApp(
              navigatorKey: navigatorKey,
              initialRoute: '/details',
              routes: {
                '/': (context) {
                  return Scaffold(
                    body: ScrollInfinity<String>(
                      maxItems: 5,
                      loadData: (page) {
                        callCount++;
                        return mockLoadData(
                          page,
                          totalItems: 100,
                          maxItemsPerPage: 5,
                        );
                      },
                      itemBuilder: (item, index) {
                        return SizedBox(height: 50, child: Text(item));
                      },
                    ),
                  );
                },
                '/details': (context) => const Scaffold(body: Text('Details')),
              },
            ),
          );

          // The covered route shows a loading indicator that never ticks, so
          // the fetch needs its own time to finish.
          await tester.pump(const Duration(milliseconds: 50));
          await tester.pump();

          expect(tester.takeException(), isNull);
          expect(callCount, 1);

          navigatorKey.currentState!.pop();
          await tester.pumpAndSettle();

          // 250px per page against a 600px viewport.
          expect(callCount, 3);
          expect(find.text('Item 11'), findsOneWidget);
        },
      );

      testWidgets(
        'Scrolling a list nested in an item does not fetch',
        (tester) async {
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                loadData: (page) {
                  callCount++;
                  return mockLoadData(page);
                },
                itemBuilder: (item, index) {
                  return SizedBox(
                    height: 200,
                    child: ListView(
                      key: ValueKey('nested $index'),
                      scrollDirection: Axis.horizontal,
                      children: const [SizedBox(width: 1500)],
                    ),
                  );
                },
              ),
            ),
          );

          await tester.pumpAndSettle();
          expect(callCount, 1);

          await tester.drag(
            find.byKey(const ValueKey('nested 0')),
            const Offset(-1500, 0),
          );
          await tester.pumpAndSettle();

          expect(callCount, 1);
        },
      );

      testWidgets(
        'A page shorter than maxItems ends the list',
        (tester) async {
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                loadData: (page) {
                  callCount++;
                  return mockLoadData(
                    page,
                    totalItems: 3,
                  );
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          // 3 items for a 10-item page means the source is exhausted: no
          // fill-the-screen fetch, no loading footer, no empty state.
          expect(callCount, 1);
          expect(find.text('Item 2'), findsOneWidget);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          expect(find.text('No items found.'), findsNothing);
        },
      );
    });

    // Tests related to error states and retry logic.
    group('Error Handling and Retries', () {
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

    // Tests for optional features and specific property behaviors.
    group('Feature-Specific Properties', () {
      testWidgets(
        'Separators are built between items',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 5,
                    maxItemsPerPage: 5,
                  );
                },
                separatorBuilder: (context, index) {
                  return const Divider(key: Key('divider'));
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          // With 5 items, there should be 4 separators.
          expect(find.byKey(const Key('divider')), findsNWidgets(4));
        },
      );

      testWidgets(
        'Builds no separator slots when separatorBuilder is null',
        (tester) async {
          int childCountOf(WidgetTester tester) {
            final listView = tester.widget<ListView>(find.byType(ListView));
            final delegate =
                listView.childrenDelegate as SliverChildBuilderDelegate;

            return delegate.childCount!;
          }

          Widget build({bool withSeparators = false}) {
            return buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                separatorBuilder: withSeparators
                    ? (context, index) => const Divider()
                    : null,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 5,
                    maxItemsPerPage: 5,
                  );
                },
                itemBuilder: (item, index) => Text(item),
              ),
            );
          }

          await tester.pumpWidget(build());
          await tester.pumpAndSettle();

          // 5 items and nothing else: a separated list would report
          // 2n - 1 slots, half of them empty placeholders.
          expect(childCountOf(tester), 5);

          await tester.pumpWidget(build(withSeparators: true));
          await tester.pumpAndSettle();

          expect(childCountOf(tester), 9);
        },
      );

      testWidgets(
        'separatorBuilder receives raw display indices and none follows '
        'the header',
        (tester) async {
          final separatorIndices = <int>[];

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 3,
                header: const Text('My Header'),
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 3,
                    maxItemsPerPage: 3,
                  );
                },
                separatorBuilder: (context, index) {
                  separatorIndices.add(index);
                  return const Divider(key: Key('divider'));
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          // 3 items produce 2 separators, indexed from the first item: the
          // header occupies a slot but is not separated from item 0.
          expect(find.byKey(const Key('divider')), findsNWidgets(2));
          expect(separatorIndices.toSet(), {0, 1});
        },
      );

      testWidgets(
        'interval places holders inside initialItems too',
        (tester) async {
          final completer = Completer<List<String?>?>();

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String?>(
                maxItems: 10,
                interval: 2,
                initialItems: const ['a', 'b', 'c'],
                loadData: (page) => completer.future,
                itemBuilder: (item, index) {
                  return Text(item ?? 'AD $index');
                },
              ),
            ),
          );

          await tester.pump();

          // Seed items go through the same mapper as fetched pages, so a
          // placeholder lands after every 2 real items.
          expect(find.text('AD 0'), findsOneWidget);
          expect(find.text('c'), findsOneWidget);

          completer.complete(<String?>[]);
          await tester.pumpAndSettle();
        },
      );

      testWidgets(
        'Paginates in a reverse list',
        (tester) async {
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                reverse: true,
                loadData: (page) {
                  callCount++;
                  return mockLoadData(
                    page,
                    totalItems: 15,
                    maxItemsPerPage: 5,
                  );
                },
                itemBuilder: (item, index) {
                  return SizedBox(height: 300, child: Text(item));
                },
              ),
            ),
          );

          await tester.pumpAndSettle();
          expect(callCount, 1);
          expect(find.text('Item 5'), findsNothing);

          // In a chat-style list the next page lies toward the list's
          // start, which is reached by dragging in the opposite direction.
          await tester.drag(find.byType(ListView), const Offset(0, 1400));
          await tester.pumpAndSettle();

          expect(callCount, 2);

          await tester.drag(find.byType(ListView), const Offset(0, 600));
          await tester.pumpAndSettle();

          expect(find.text('Item 5'), findsOneWidget);
        },
      );

      testWidgets(
        'scrollbars: false suppresses the scrollbar the behavior would add',
        (tester) async {
          Widget build({required bool scrollbars}) {
            return MaterialApp(
              // MaterialScrollBehavior only adds a scrollbar on desktop
              // platforms, so the `false` case below is meaningful.
              theme: ThemeData(platform: TargetPlatform.linux),
              home: Scaffold(
                body: ScrollInfinity<String>(
                  maxItems: 5,
                  scrollbars: scrollbars,
                  loadData: (page) {
                    return mockLoadData(
                      page,
                      totalItems: 25,
                      maxItemsPerPage: 5,
                    );
                  },
                  itemBuilder: (item, index) => SizedBox(
                    height: 100,
                    child: Text(item),
                  ),
                ),
              ),
            );
          }

          await tester.pumpWidget(build(scrollbars: true));
          await tester.pumpAndSettle();
          expect(find.byType(Scrollbar), findsOneWidget);

          await tester.pumpWidget(build(scrollbars: false));
          await tester.pumpAndSettle();
          expect(find.byType(Scrollbar), findsNothing);
        },
      );

      testWidgets(
        'useRealItemIndex=true provides correct indices for items and '
        'intervals',
        (tester) async {
          final receivedItems = <String, int>{};

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String?>(
                maxItems: 3,
                interval: 2,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 5,
                    maxItemsPerPage: 5,
                  );
                },
                itemBuilder: (item, index) {
                  final key = item ?? 'interval_$index';
                  receivedItems[key] = index;

                  return Text(key);
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(receivedItems['Item 0'], 0);
          expect(receivedItems['Item 1'], 1);
          expect(receivedItems['interval_0'], 0); // First interval, index 0.
          expect(receivedItems['Item 2'], 2);
          expect(receivedItems['Item 3'], 3);
          expect(receivedItems['interval_1'], 1); // Second interval, index 1.
        },
      );

      testWidgets(
        'useRealItemIndex=false provides continuous list indices',
        (tester) async {
          final receivedItems = <String, int>{};

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String?>(
                maxItems: 3,
                interval: 2,
                useRealItemIndex: false,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 4,
                    maxItemsPerPage: 4,
                  );
                },
                itemBuilder: (item, index) {
                  final key = item ?? 'interval_$index';
                  receivedItems[key] = index;

                  return Text(key);
                },
              ),
            ),
          );

          await tester.pumpAndSettle();

          expect(receivedItems['Item 0'], 0);
          expect(receivedItems['Item 1'], 1);
          expect(receivedItems['interval_2'], 2); // Null item is at index 2.
          expect(receivedItems['Item 2'], 3);
          expect(receivedItems['Item 3'], 4);
        },
      );

      testWidgets(
        'Fetches data starting from a custom initialPageIndex',
        (tester) async {
          int? firstCalledPage;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                initialPageIndex: 2, // Start from page 2.
                loadData: (page) {
                  firstCalledPage ??= page;
                  return mockLoadData(page);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          expect(firstCalledPage, 2);

          // Page 2 of 10-item pages holds items 20 to 29.
          expect(find.text('Item 20'), findsOneWidget);
          expect(find.text('Item 29'), findsOneWidget);
        },
      );

      testWidgets(
        'Applies horizontal scrollDirection to the underlying ListView',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                scrollDirection: Axis.horizontal,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 5,
                    maxItemsPerPage: 5,
                  );
                },
                itemBuilder: (item, index) {
                  return SizedBox(width: 50, child: Text(item));
                },
              ),
            ),
          );

          await tester.pumpAndSettle();

          final listView = tester.widget<ListView>(find.byType(ListView));
          expect(listView.scrollDirection, Axis.horizontal);
        },
      );

      testWidgets(
        'Applies the padding property to the underlying ListView',
        (tester) async {
          const padding = EdgeInsets.all(24);

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                padding: padding,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 5,
                    maxItemsPerPage: 5,
                  );
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          final listView = tester.widget<ListView>(find.byType(ListView));
          expect(listView.padding, padding);
        },
      );

      testWidgets(
        'Applies the reverse property to the underlying ListView',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                reverse: true,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 5,
                    maxItemsPerPage: 5,
                  );
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          final listView = tester.widget<ListView>(find.byType(ListView));
          expect(listView.reverse, isTrue);
        },
      );

      testWidgets(
        'No separator is built between the last item and the footer',
        (tester) async {
          final separatorIndices = <int>[];

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 3,
                automaticLoading: false,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    maxItemsPerPage: 3,
                  );
                },
                separatorBuilder: (context, index) {
                  separatorIndices.add(index);
                  return const Divider(key: Key('divider'));
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          // The 'Load More' footer occupies a slot, but the slot between it
          // and the last item must stay empty: 3 items still yield only 2
          // separators.
          expect(find.text('Load More'), findsOneWidget);
          expect(find.byKey(const Key('divider')), findsNWidgets(2));
          expect(separatorIndices.toSet(), {0, 1});
        },
      );

      testWidgets(
        'No separator is built between the last item and an error footer',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 3,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    maxItemsPerPage: 3,
                    throwErrorOnPage: true,
                    errorPage: 1,
                  );
                },
                separatorBuilder: (context, index) {
                  return const Divider(key: Key('divider'));
                },
                itemBuilder: (item, index) {
                  return SizedBox(height: 100, child: Text(item));
                },
              ),
            ),
          );

          await tester.pumpAndSettle();

          expect(find.text('Try Again'), findsOneWidget);
          expect(find.byKey(const Key('divider')), findsNWidgets(2));
        },
      );

      testWidgets(
        'interval keeps its spacing across a page boundary',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String?>(
                maxItems: 3,
                interval: 2,
                automaticLoading: false,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 5,
                    maxItemsPerPage: 3,
                  );
                },
                // An icon-only footer keeps the rendered `Text` widgets to
                // the list items alone.
                loadMoreBuilder: (action) {
                  return IconButton(
                    onPressed: action,
                    icon: const Icon(Icons.add),
                  );
                },
                itemBuilder: (item, index) => Text(item ?? 'interval'),
              ),
            ),
          );

          await tester.pumpAndSettle();

          List<String?> renderedItems() {
            return tester
                .widgetList<Text>(find.byType(Text))
                .map((text) => text.data)
                .toList();
          }

          expect(renderedItems(), [
            'Item 0',
            'Item 1',
            'interval',
            'Item 2',
          ]);

          await tester.tap(find.byIcon(Icons.add));
          await tester.pumpAndSettle();

          // The placeholder counter carries over: 'Item 2' and 'Item 3'
          // complete the next pair, so the placeholder lands between them
          // and 'Item 4' rather than restarting at the page boundary.
          expect(renderedItems(), [
            'Item 0',
            'Item 1',
            'interval',
            'Item 2',
            'Item 3',
            'interval',
            'Item 4',
          ]);
        },
      );

      testWidgets(
        'An empty first page shows the empty state, not "Load More"',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                automaticLoading: false,
                loadData: (page) => mockLoadData(page, totalItems: 0),
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          expect(find.text('No items found.'), findsOneWidget);
          expect(find.text('Load More'), findsNothing);
        },
      );

      testWidgets(
        'Paginates a horizontal list when scrolled to the end',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                scrollDirection: Axis.horizontal,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 15,
                    maxItemsPerPage: 5,
                  );
                },
                itemBuilder: (item, index) {
                  return SizedBox(width: 300, child: Text(item));
                },
              ),
            ),
          );

          await tester.pumpAndSettle();

          expect(find.text('Item 5'), findsNothing);

          await tester.drag(find.byType(ListView), const Offset(-1000, 0));
          await tester.pumpAndSettle();

          // Reaching the end along the horizontal axis triggers the fetch.
          await tester.drag(find.byType(ListView), const Offset(-1000, 0));
          await tester.pumpAndSettle();

          expect(find.text('Item 5'), findsOneWidget);
        },
      );

      testWidgets(
        'A page longer than maxItems does not end the list',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                automaticLoading: false,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 9,
                    maxItemsPerPage: 7,
                  );
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          // 7 >= maxItems, so pagination continues.
          expect(find.text('Item 6'), findsOneWidget);
          expect(find.text('Load More'), findsOneWidget);

          await tester.tap(find.text('Load More'));
          await tester.pumpAndSettle();

          // The short second page ends it.
          expect(find.text('Item 8'), findsOneWidget);
          expect(find.text('Load More'), findsNothing);
        },
      );
    });

    // Tests covering how the widget reacts to `didUpdateWidget` when its
    // configuration changes while mounted.
    group('Widget Updates', () {
      testWidgets(
        'Resets and refetches when maxItems changes',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 5,
                    maxItemsPerPage: 5,
                  );
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Item 4'), findsOneWidget);

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 3,
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 3,
                    maxItemsPerPage: 3,
                  );
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // The old page's items are gone; the new loadData/maxItems
          // produced a fresh, independent list starting from page 0.
          expect(find.text('Item 4'), findsNothing);
          expect(find.text('Item 2'), findsOneWidget);
        },
      );

      testWidgets(
        'Resets and refetches when initialPageIndex changes',
        (tester) async {
          final requestedPages = <int>[];

          Widget build(int initialPageIndex) {
            return buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                initialPageIndex: initialPageIndex,
                loadData: (page) {
                  requestedPages.add(page);
                  return mockLoadData(page);
                },
                // Tall enough that one page fills the viewport, so no
                // auto-fill fetch follows the requested page.
                itemBuilder: (item, index) => SizedBox(
                  height: 100,
                  child: Text(item),
                ),
              ),
            );
          }

          await tester.pumpWidget(build(0));
          await tester.pumpAndSettle();
          expect(requestedPages.first, 0);
          expect(find.text('Item 0'), findsOneWidget);

          await tester.pumpWidget(build(2));
          await tester.pumpAndSettle();

          // The list restarted from the new index: page 0's items are gone.
          expect(requestedPages.last, 2);
          expect(find.text('Item 0'), findsNothing);
          expect(find.text('Item 20'), findsOneWidget);
        },
      );

      testWidgets(
        'Resets cleanly when interval changes without loadData or '
        'maxItems changing',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              _IntervalToggleHost(
                loadData: (page) {
                  return mockLoadData(
                    page,
                    totalItems: 5,
                    maxItemsPerPage: 5,
                  );
                },
              ),
            ),
          );

          await tester.pumpAndSettle();
          expect(find.text('Item 0'), findsOneWidget);

          // Flips `interval` on the live widget while keeping the same
          // `loadData`/`maxItems` references, which used to leave the
          // internal index mapping inconsistent.
          await tester.tap(find.byKey(const Key('toggle_interval')));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Item 0'), findsOneWidget);
          expect(find.textContaining('interval_'), findsWidgets);
        },
      );

      // With 20px items the first page leaves the viewport unfilled; with
      // 100px items it scrolls, and the list is left at its end.
      for (final itemHeight in [20.0, 100.0]) {
        testWidgets(
          'Turning automaticLoading on resumes loading with '
          '${itemHeight.toInt()}px items',
          (tester) async {
            var callCount = 0;

            Widget buildList({required bool automaticLoading}) {
              return buildTestableWidget(
                ScrollInfinity<String>(
                  maxItems: 10,
                  automaticLoading: automaticLoading,
                  loadData: (page) {
                    callCount++;
                    return mockLoadData(page, totalItems: 15);
                  },
                  itemBuilder: (item, index) {
                    return SizedBox(height: itemHeight, child: Text(item));
                  },
                ),
              );
            }

            await tester.pumpWidget(buildList(automaticLoading: false));
            await tester.pumpAndSettle();
            await tester.drag(find.byType(ListView), const Offset(0, -2000));
            await tester.pumpAndSettle();

            expect(callCount, 1);
            expect(find.text('Load More'), findsOneWidget);

            await tester.pumpWidget(buildList(automaticLoading: true));
            await tester.pumpAndSettle();

            expect(callCount, 2);
          },
        );
      }

      testWidgets(
        'Does not reset when initialItems changes',
        (tester) async {
          final completer = Completer<List<String>?>();

          Widget build(List<String> initialItems) {
            return buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                initialItems: initialItems,
                loadData: (page) => completer.future,
                itemBuilder: (item, index) => Text(item),
              ),
            );
          }

          await tester.pumpWidget(build(const ['Seed a']));
          await tester.pump();
          expect(find.text('Seed a'), findsOneWidget);

          await tester.pumpWidget(build(const ['Seed b']));
          await tester.pump();

          // initialItems is applied on init and on reset only: a plain
          // rebuild must not swap the items already on screen.
          expect(find.text('Seed a'), findsOneWidget);
          expect(find.text('Seed b'), findsNothing);

          // Settle the pending fetch before the widget is disposed.
          completer.complete([]);
          await tester.pumpAndSettle();
        },
      );

      testWidgets(
        'Does not reset when only the loadData reference changes',
        (tester) async {
          // Simulates a parent widget passing a new closure on every
          // rebuild (e.g. an inline `loadData: (page) => ...`), which
          // used to be compared by identity and wrongly reset the list.
          var callCount = 0;

          Widget build() {
            return buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                loadData: (page) {
                  callCount++;
                  return mockLoadData(page, totalItems: 3, maxItemsPerPage: 5);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            );
          }

          await tester.pumpWidget(build());
          await tester.pumpAndSettle();
          expect(find.text('Item 0'), findsOneWidget);
          expect(callCount, 1);

          // Rebuild with a brand-new closure instance but the same
          // maxItems/interval: no reset, no refetch.
          await tester.pumpWidget(build());
          await tester.pump();

          expect(find.text('Item 0'), findsOneWidget);
          expect(callCount, 1);
        },
      );

      testWidgets(
        'Keeps fetched items when an unrelated property changes',
        (tester) async {
          Future<List<String>?> loadData(int page) {
            return mockLoadData(page, totalItems: 5, maxItemsPerPage: 5);
          }

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                loadData: loadData,
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Item 0'), findsOneWidget);

          // Same `loadData`/`maxItems`/`interval`; only an unrelated
          // property changes, so no reset should occur.
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                header: const Text('New Header'),
                loadData: loadData,
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );
          await tester.pump();

          expect(find.text('Item 0'), findsOneWidget);
          expect(find.text('New Header'), findsOneWidget);
        },
      );
    });

    // Tests covering widget teardown while asynchronous work is pending.
    group('Lifecycle', () {
      testWidgets(
        'Disposing while a fetch is in flight does not throw',
        (tester) async {
          final completer = Completer<List<String>?>();

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                loadData: (page) => completer.future,
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          // Unmount while `loadData` is still pending.
          await tester.pumpWidget(const SizedBox());

          completer.complete(['Item 0']);
          await tester.pump();

          expect(tester.takeException(), isNull);
        },
      );
    });

    // Tests for the widget-builder overrides of the default state widgets.
    group('Custom State Widgets', () {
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

    // Tests for the `onError`, `onItemsLoaded` and `onEndOfList` hooks.
    group('Analytics Callbacks', () {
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

    // Tests for driving a mounted `ScrollInfinity` via
    // `ScrollInfinityController`.
    group('External Controller', () {
      testWidgets(
        'Reflects isLoading/hasError and refresh() resets the list',
        (tester) async {
          final controller = ScrollInfinityController();
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                controller: controller,
                loadData: (page) {
                  callCount++;
                  return mockLoadData(page, totalItems: 5, maxItemsPerPage: 5);
                },
                itemBuilder: (item, index) {
                  return SizedBox(height: 150, child: Text(item));
                },
              ),
            ),
          );

          expect(controller.isLoading, isTrue);
          await tester.pumpAndSettle();
          expect(controller.isLoading, isFalse);
          expect(controller.hasError, isFalse);
          expect(callCount, 1);

          controller.refresh();
          await tester.pump();
          expect(controller.isLoading, isTrue);

          await tester.pumpAndSettle();
          expect(callCount, 2);
          expect(find.text('Item 0'), findsOneWidget);
        },
      );

      testWidgets(
        'retry() re-fetches after an error',
        (tester) async {
          final controller = ScrollInfinityController();
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                controller: controller,
                loadData: (page) {
                  callCount++;
                  return mockLoadData(page, throwErrorOnPage: true);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();
          expect(controller.hasError, isTrue);
          expect(callCount, 1);

          controller.retry();
          await tester.pumpAndSettle();

          expect(callCount, 2);
        },
      );

      testWidgets(
        'retry() called from onError retries until maxRetries is reached',
        (tester) async {
          final controller = ScrollInfinityController();
          final loadingStates = <bool>[];
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                maxRetries: 2,
                controller: controller,
                onError: (_, _) {
                  loadingStates.add(controller.isLoading);
                  controller.retry();
                },
                loadData: (page) {
                  callCount++;
                  return mockLoadData(page, throwErrorOnPage: true);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          // One initial attempt plus two retries.
          expect(callCount, 3);
          expect(loadingStates, [false, false, false]);
          expect(find.text('Retry limit has been reached.'), findsOneWidget);
        },
      );

      testWidgets(
        'retry() is a no-op once the maxRetries limit is reached',
        (tester) async {
          final controller = ScrollInfinityController();
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                maxRetries: 0,
                controller: controller,
                loadData: (page) {
                  callCount++;
                  return mockLoadData(page, throwErrorOnPage: true);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();
          expect(callCount, 1);

          // maxRetries is 0, so the initial failure is final: retry() must
          // be a no-op instead of firing another request.
          controller.retry();
          await tester.pumpAndSettle();

          expect(callCount, 1);
          expect(controller.hasError, isTrue);
        },
      );

      testWidgets(
        'retry() is a no-op when the last fetch succeeded',
        (tester) async {
          final controller = ScrollInfinityController();
          final requestedPages = <int>[];

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                controller: controller,
                loadData: (page) {
                  requestedPages.add(page);
                  return mockLoadData(page);
                },
                // Tall enough that the first page fills the viewport, so
                // no auto-fill fetch follows it.
                itemBuilder: (item, index) => SizedBox(
                  height: 100,
                  child: Text(item),
                ),
              ),
            ),
          );

          await tester.pumpAndSettle();
          expect(controller.hasError, isFalse);
          expect(requestedPages, [0]);

          // Without an error there is nothing to retry: retry() must not
          // advance pagination.
          controller.retry();
          await tester.pumpAndSettle();

          expect(requestedPages, [0]);
        },
      );

      testWidgets(
        'hasReachedEnd flips once the last page is loaded',
        (tester) async {
          final controller = ScrollInfinityController();

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                controller: controller,
                loadData: (page) => mockLoadData(page, totalItems: 25),
                itemBuilder: (item, index) {
                  return SizedBox(height: 100, child: Text(item));
                },
              ),
            ),
          );

          await tester.pumpAndSettle();
          expect(controller.hasReachedEnd, isFalse);

          await tester.drag(find.byType(ListView), const Offset(0, -3000));
          await tester.pumpAndSettle();
          await tester.drag(find.byType(ListView), const Offset(0, -3000));
          await tester.pumpAndSettle();

          expect(controller.hasReachedEnd, isTrue);

          controller.refresh();
          await tester.pump();

          // A reset reopens pagination before the first page arrives.
          expect(controller.hasReachedEnd, isFalse);
          await tester.pumpAndSettle();
        },
      );

      testWidgets(
        'refresh() restores retries after the limit was reached',
        (tester) async {
          final controller = ScrollInfinityController();
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                maxRetries: 0,
                controller: controller,
                loadData: (page) {
                  callCount++;
                  // Only the first attempt fails.
                  return mockLoadData(page, throwErrorOnPage: callCount == 1);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();
          expect(callCount, 1);
          expect(controller.hasError, isTrue);

          // The limit blocks retry(), but refresh() starts a new attempt
          // budget instead of staying stuck on the exhausted one.
          controller.retry();
          await tester.pumpAndSettle();
          expect(callCount, 1);

          controller.refresh();
          await tester.pumpAndSettle();

          expect(controller.hasError, isFalse);
          expect(find.text('Item 0'), findsOneWidget);
        },
      );

      testWidgets(
        'Asserts when one controller is attached to two lists',
        (tester) async {
          final controller = ScrollInfinityController();

          Widget buildList() {
            return Expanded(
              child: ScrollInfinity<String>(
                maxItems: 10,
                controller: controller,
                loadData: (page) async => <String>[],
                itemBuilder: (item, index) => Text(item),
              ),
            );
          }

          await tester.pumpWidget(
            buildTestableWidget(
              Column(children: [buildList(), buildList()]),
            ),
          );

          expect(tester.takeException(), isAssertionError);
        },
      );

      testWidgets(
        'Drives the new list when a Key change remounts it',
        (tester) async {
          final controller = ScrollInfinityController();
          final fetches = <String>[];

          Widget buildCategory(String category) {
            return buildTestableWidget(
              ScrollInfinity<String>(
                key: ValueKey(category),
                maxItems: 10,
                controller: controller,
                loadData: (page) async {
                  fetches.add(category);
                  return ['$category item'];
                },
                itemBuilder: (item, index) => Text(item),
              ),
            );
          }

          await tester.pumpWidget(buildCategory('Books'));
          await tester.pumpAndSettle();

          // The new list is mounted before the old one is disposed.
          await tester.pumpWidget(buildCategory('Games'));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Games item'), findsOneWidget);
          expect(controller.hasReachedEnd, isTrue);

          controller.refresh();
          await tester.pumpAndSettle();

          expect(fetches, ['Books', 'Games', 'Games']);
        },
      );

      testWidgets(
        'Two lists can swap their controllers',
        (tester) async {
          final first = ScrollInfinityController();
          final second = ScrollInfinityController();
          final callCounts = [0, 0];

          Widget buildLists(List<ScrollInfinityController> controllers) {
            return buildTestableWidget(
              Column(
                children: [
                  for (final (index, controller) in controllers.indexed)
                    Expanded(
                      child: ScrollInfinity<String>(
                        maxItems: 10,
                        controller: controller,
                        loadData: (page) {
                          callCounts[index]++;
                          return mockLoadData(page, totalItems: 3);
                        },
                        itemBuilder: (item, _) => Text(item),
                      ),
                    ),
                ],
              ),
            );
          }

          await tester.pumpWidget(buildLists([first, second]));
          await tester.pumpAndSettle();
          expect(callCounts, [1, 1]);

          await tester.pumpWidget(buildLists([second, first]));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          first.refresh();
          await tester.pumpAndSettle();
          expect(callCounts, [1, 2]);

          second.refresh();
          await tester.pumpAndSettle();
          expect(callCounts, [2, 2]);
        },
      );

      testWidgets(
        'Notifies listeners once per change of state',
        (tester) async {
          final controller = ScrollInfinityController();
          addTearDown(controller.dispose);

          final states = <String>[];
          controller.addListener(() {
            states.add(
              [
                if (controller.isLoading) 'loading',
                if (controller.hasError) 'error',
                if (controller.hasReachedEnd) 'end',
              ].join('+'),
            );
          });

          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                controller: controller,
                loadData: (page) {
                  callCount++;
                  return mockLoadData(
                    page,
                    totalItems: 3,
                    throwErrorOnPage: callCount == 1,
                  );
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();
          expect(states, ['loading', 'error']);

          states.clear();
          controller.retry();
          await tester.pumpAndSettle();
          expect(states, ['loading', 'end']);

          states.clear();
          controller.refresh();
          await tester.pump();
          // Restarts the fetch, but the list is already loading.
          controller.refresh();
          await tester.pumpAndSettle();
          expect(states, ['loading', 'end']);

          // The controller goes back to its defaults with no list attached.
          states.clear();
          await tester.pumpWidget(const SizedBox());
          expect(states, ['']);
        },
      );

      testWidgets(
        'Listeners can rebuild while the list is mounted, replaced and '
        'removed',
        (tester) async {
          final controller = ScrollInfinityController();
          addTearDown(controller.dispose);

          Widget buildCategory(String? category) {
            return buildTestableWidget(
              Column(
                children: [
                  ListenableBuilder(
                    listenable: controller,
                    builder: (context, _) {
                      return Text(controller.isLoading ? 'Busy' : 'Idle');
                    },
                  ),
                  if (category != null)
                    Expanded(
                      child: ScrollInfinity<String>(
                        key: ValueKey(category),
                        maxItems: 10,
                        controller: controller,
                        loadData: (page) => mockLoadData(page, totalItems: 3),
                        itemBuilder: (item, index) => Text(item),
                      ),
                    ),
                ],
              ),
            );
          }

          for (final category in ['Books', 'Games']) {
            await tester.pumpWidget(buildCategory(category));
            await tester.pump();
            expect(find.text('Busy'), findsOneWidget);

            await tester.pumpAndSettle();
            expect(find.text('Idle'), findsOneWidget);
          }

          controller.refresh();
          await tester.pump();
          await tester.pump();
          expect(find.text('Busy'), findsOneWidget);

          // Removed while loading.
          await tester.pumpWidget(buildCategory(null));
          await tester.pumpAndSettle();
          expect(find.text('Idle'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Notifies when it takes over a list that is already loaded',
        (tester) async {
          final controller = ScrollInfinityController();
          addTearDown(controller.dispose);

          var notifications = 0;
          controller.addListener(() => notifications++);

          Widget buildList(ScrollInfinityController? controller) {
            return buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                controller: controller,
                loadData: (page) => mockLoadData(page, totalItems: 3),
                itemBuilder: (item, index) => Text(item),
              ),
            );
          }

          await tester.pumpWidget(buildList(null));
          await tester.pumpAndSettle();

          await tester.pumpWidget(buildList(controller));
          await tester.pumpAndSettle();

          expect(notifications, 1);
          expect(controller.hasReachedEnd, isTrue);
        },
      );

      testWidgets(
        'Can be disposed while a notification is pending',
        (tester) async {
          final controller = ScrollInfinityController();

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                controller: controller,
                loadData: (page) => mockLoadData(page, totalItems: 3),
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );
          await tester.pumpAndSettle();

          controller
            ..refresh()
            ..dispose();
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Becomes inert without throwing after ScrollInfinity is disposed',
        (tester) async {
          final controller = ScrollInfinityController();

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                controller: controller,
                loadData: (page) {
                  return mockLoadData(page, totalItems: 5, maxItemsPerPage: 5);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.pumpWidget(const SizedBox());

          expect(controller.refresh, returnsNormally);
          expect(controller.isLoading, isFalse);
          expect(controller.hasError, isFalse);
        },
      );

      testWidgets(
        'Detaches the old controller and attaches the new one when the '
        'controller property changes',
        (tester) async {
          final controllerA = ScrollInfinityController();
          final controllerB = ScrollInfinityController();

          Widget buildWith(ScrollInfinityController controller) {
            return buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                controller: controller,
                loadData: (page) {
                  return mockLoadData(page, totalItems: 5, maxItemsPerPage: 5);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            );
          }

          await tester.pumpWidget(buildWith(controllerA));
          await tester.pumpAndSettle();
          expect(controllerA.isLoading, isFalse);

          await tester.pumpWidget(buildWith(controllerB));
          await tester.pumpAndSettle();

          // The old controller is detached: it must report inert defaults
          // instead of forwarding to the (now different) widget state.
          expect(controllerA.isLoading, isFalse);
          expect(controllerA.hasError, isFalse);

          // The new controller is attached and drives the live state.
          controllerB.refresh();
          await tester.pump();
          expect(controllerB.isLoading, isTrue);
          await tester.pumpAndSettle();
        },
      );

      testWidgets(
        'dispose() releases the attached state and makes the controller '
        'inert',
        (tester) async {
          final controller = ScrollInfinityController();
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                controller: controller,
                loadData: (page) {
                  callCount++;
                  return mockLoadData(page, totalItems: 3);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(callCount, 1);
          expect(controller.hasReachedEnd, isTrue);

          controller.dispose();

          // Disposal drops the reference to the still-mounted state: the
          // getters fall back to their defaults and the commands are no-ops.
          expect(controller.hasReachedEnd, isFalse);
          expect(controller.isLoading, isFalse);
          expect(controller.hasError, isFalse);

          controller
            ..refresh()
            ..retry();
          await tester.pumpAndSettle();

          expect(callCount, 1);
          expect(find.text('Item 0'), findsOneWidget);

          // Unmounting a list whose controller was already disposed must not
          // throw when the state detaches itself.
          await tester.pumpWidget(const SizedBox());
          expect(tester.takeException(), isNull);
        },
      );
    });

    // Tests for the optional external `scrollController`.
    group('External ScrollController', () {
      Widget buildList({
        ScrollController? scrollController,
        VoidCallback? onFetch,
      }) {
        return buildTestableWidget(
          ScrollInfinity<String>(
            maxItems: 5,
            scrollController: scrollController,
            loadData: (page) {
              onFetch?.call();
              return mockLoadData(page, totalItems: 15, maxItemsPerPage: 5);
            },
            itemBuilder: (item, index) {
              return SizedBox(height: 300, child: Text(item));
            },
          ),
        );
      }

      testWidgets(
        'Drives the list position and reports the current offset',
        (tester) async {
          final scrollController = ScrollController();
          addTearDown(scrollController.dispose);

          await tester.pumpWidget(
            buildList(scrollController: scrollController),
          );
          await tester.pumpAndSettle();

          expect(scrollController.offset, 0);

          scrollController.jumpTo(600);
          await tester.pumpAndSettle();
          expect(scrollController.offset, 600);

          // Scroll-to-top, the case an internal-only controller cannot
          // serve.
          scrollController.jumpTo(0);
          await tester.pumpAndSettle();
          expect(scrollController.offset, 0);
          expect(find.text('Item 0'), findsOneWidget);
        },
      );

      testWidgets(
        'Paginates when the external controller reaches the end',
        (tester) async {
          final scrollController = ScrollController();
          addTearDown(scrollController.dispose);

          var callCount = 0;

          await tester.pumpWidget(
            buildList(
              scrollController: scrollController,
              onFetch: () => callCount++,
            ),
          );
          await tester.pumpAndSettle();
          expect(callCount, 1);

          scrollController.jumpTo(scrollController.position.maxScrollExtent);
          await tester.pumpAndSettle();

          expect(callCount, 2);

          // The fetched page starts where the first one ended: 5 items of
          // 300px.
          scrollController.jumpTo(1500);
          await tester.pumpAndSettle();

          expect(find.text('Item 5'), findsOneWidget);
        },
      );

      testWidgets(
        'Leaves a caller-supplied controller usable after disposal',
        (tester) async {
          final scrollController = ScrollController();

          await tester.pumpWidget(
            buildList(scrollController: scrollController),
          );
          await tester.pumpAndSettle();

          await tester.pumpWidget(buildTestableWidget(const SizedBox()));
          await tester.pumpAndSettle();

          // The widget must not dispose what it does not own: disposing it
          // here would throw if ScrollInfinity had already done so.
          scrollController.dispose();
        },
      );

      testWidgets(
        'Moves the scroll listener when the controller is swapped',
        (tester) async {
          final first = ScrollController();
          final second = ScrollController();
          addTearDown(first.dispose);
          addTearDown(second.dispose);

          var callCount = 0;

          await tester.pumpWidget(
            buildList(
              scrollController: first,
              onFetch: () => callCount++,
            ),
          );
          await tester.pumpAndSettle();
          expect(callCount, 1);

          await tester.pumpWidget(
            buildList(
              scrollController: second,
              onFetch: () => callCount++,
            ),
          );
          await tester.pumpAndSettle();

          // Pagination must follow the new controller.
          second.jumpTo(second.position.maxScrollExtent);
          await tester.pumpAndSettle();

          expect(callCount, 2);

          // The fetched page starts where the first one ended: 5 items of
          // 300px.
          second.jumpTo(1500);
          await tester.pumpAndSettle();

          expect(find.text('Item 5'), findsOneWidget);
        },
      );

      testWidgets(
        'Lists sharing one controller paginate independently',
        (tester) async {
          final shared = ScrollController();
          addTearDown(shared.dispose);

          final callCounts = [0, 0];

          Widget buildSharedList(int index) {
            return Expanded(
              child: ScrollInfinity<String>(
                key: ValueKey(index),
                scrollController: shared,
                maxItems: 10,
                loadData: (page) {
                  callCounts[index]++;
                  return mockLoadData(page);
                },
                itemBuilder: (item, _) {
                  return SizedBox(height: 100, child: Text(item));
                },
              ),
            );
          }

          await tester.pumpWidget(
            buildTestableWidget(
              Column(children: [buildSharedList(0), buildSharedList(1)]),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(callCounts, [1, 1]);

          await tester.drag(
            find.byKey(const ValueKey(1)),
            const Offset(0, -650),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(callCounts, [1, 2]);
        },
      );

      testWidgets(
        'Switches from the internal controller to a supplied one',
        (tester) async {
          final external = ScrollController();
          addTearDown(external.dispose);

          var callCount = 0;

          await tester.pumpWidget(buildList(onFetch: () => callCount++));
          await tester.pumpAndSettle();

          await tester.pumpWidget(
            buildList(scrollController: external, onFetch: () => callCount++),
          );
          await tester.pumpAndSettle();
          expect(callCount, 1);

          external.jumpTo(external.position.maxScrollExtent);
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(callCount, 2);
        },
      );

      testWidgets(
        'Falls back to an internal controller when none is supplied',
        (tester) async {
          var callCount = 0;

          await tester.pumpWidget(buildList(onFetch: () => callCount++));
          await tester.pumpAndSettle();

          expect(callCount, 1);

          await tester.drag(find.byType(ListView), const Offset(0, -1400));
          await tester.pumpAndSettle();

          expect(callCount, 2);
        },
      );

      testWidgets(
        'Takes over with an internal controller when the external one is '
        'removed',
        (tester) async {
          final external = ScrollController();
          var callCount = 0;

          await tester.pumpWidget(
            buildList(
              scrollController: external,
              onFetch: () => callCount++,
            ),
          );
          await tester.pumpAndSettle();
          expect(callCount, 1);
          expect(external.hasClients, isTrue);

          await tester.pumpWidget(buildList(onFetch: () => callCount++));
          await tester.pumpAndSettle();

          // The list detaches from the caller's controller, which stays the
          // caller's to dispose.
          expect(external.hasClients, isFalse);
          expect(external.dispose, returnsNormally);

          // Pagination keeps working through the internal controller that
          // replaced it.
          await tester.drag(find.byType(ListView), const Offset(0, -1400));
          await tester.pumpAndSettle();

          expect(callCount, 2);

          // The second page landed in the list driven by the internal
          // controller.
          final listView = tester.widget<ListView>(find.byType(ListView));
          final delegate =
              listView.childrenDelegate as SliverChildBuilderDelegate;
          expect(delegate.childCount, 10);
        },
      );
    });

    // Tests for the `enablePullToRefresh` property.
    group('Pull To Refresh', () {
      testWidgets(
        'Does not wrap the list in a RefreshIndicator by default',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                loadData: (page) {
                  return mockLoadData(page, totalItems: 5, maxItemsPerPage: 5);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          expect(find.byType(RefreshIndicator), findsNothing);
        },
      );

      testWidgets(
        'enablePullToRefresh wraps the list and refetches on pull',
        (tester) async {
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                enablePullToRefresh: true,
                loadData: (page) {
                  callCount++;
                  return mockLoadData(page, totalItems: 5, maxItemsPerPage: 5);
                },
                itemBuilder: (item, index) {
                  return SizedBox(height: 150, child: Text(item));
                },
              ),
            ),
          );

          await tester.pumpAndSettle();
          expect(find.byType(RefreshIndicator), findsOneWidget);
          expect(callCount, 1);

          await tester.fling(
            find.byType(ListView),
            const Offset(0, 300),
            1000,
          );
          await tester.pumpAndSettle();

          expect(callCount, 2);
        },
      );

      // The states with too little content to scroll, where the gesture is
      // the natural way to try again.
      for (final (state, target, loadData) in [
        ('short', 'Item 0', (int page) => mockLoadData(page, totalItems: 3)),
        (
          'empty',
          'No items found.',
          (int page) => mockLoadData(page, totalItems: 0),
        ),
        (
          'failed',
          'Try Again',
          (int page) => mockLoadData(page, throwErrorOnPage: true),
        ),
      ]) {
        testWidgets(
          'A pull refetches a list whose first page is $state',
          (tester) async {
            var callCount = 0;

            await tester.pumpWidget(
              buildTestableWidget(
                ScrollInfinity<String>(
                  maxItems: 10,
                  enablePullToRefresh: true,
                  loadData: (page) {
                    callCount++;
                    return loadData(page);
                  },
                  itemBuilder: (item, index) => Text(item),
                ),
              ),
            );

            await tester.pumpAndSettle();
            expect(callCount, 1);

            await tester.fling(find.text(target), const Offset(0, 300), 1000);
            await tester.pumpAndSettle();

            expect(callCount, 2);
          },
          variant: const TargetPlatformVariant({
            TargetPlatform.android,
            TargetPlatform.iOS,
          }),
        );
      }

      testWidgets(
        'enablePullToRefresh keeps the physics supplied by the caller',
        (tester) async {
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 10,
                enablePullToRefresh: true,
                physics: const NeverScrollableScrollPhysics(),
                loadData: (page) {
                  callCount++;
                  return mockLoadData(page, totalItems: 3);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          await tester.fling(find.text('Item 0'), const Offset(0, 300), 1000);
          await tester.pumpAndSettle();

          expect(callCount, 1);
        },
      );

      // Each fetch stays pending until the test completes it. By default, a
      // page of three items is enough to fill the viewport.
      Widget buildPullableList({
        required List<(int, Completer<List<String>?>)> fetches,
        ScrollInfinityController? controller,
        List<String>? initialItems,
        void Function(Object error, StackTrace stackTrace)? onError,
        double itemHeight = 250,
      }) {
        return buildTestableWidget(
          ScrollInfinity<String>(
            maxItems: 3,
            enablePullToRefresh: true,
            controller: controller,
            initialItems: initialItems,
            onError: onError,
            loadData: (page) {
              final completer = Completer<List<String>?>();
              fetches.add((page, completer));
              return completer.future;
            },
            itemBuilder: (item, index) {
              return SizedBox(height: itemHeight, child: Text(item));
            },
          ),
        );
      }

      // Not `pumpAndSettle`: the indicator spins until the fetch completes.
      Future<void> pull(WidgetTester tester) async {
        await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
      }

      testWidgets(
        'A pull keeps the items until the new first page replaces them',
        (tester) async {
          final fetches = <(int, Completer<List<String>?>)>[];

          await tester.pumpWidget(buildPullableList(fetches: fetches));
          fetches.last.$2.complete(['Old 0', 'Old 1', 'Old 2']);
          await tester.pumpAndSettle();

          await pull(tester);

          expect(fetches.map((fetch) => fetch.$1), [0, 0]);
          expect(find.text('Old 0'), findsOneWidget);

          // The refresh indicator is the only one on screen.
          expect(find.byType(RefreshProgressIndicator), findsOneWidget);
          expect(find.byType(CircularProgressIndicator), findsNothing);

          fetches.last.$2.complete(['New 0', 'New 1', 'New 2']);
          await tester.pumpAndSettle();

          expect(find.text('New 0'), findsOneWidget);
          expect(find.text('Old 0'), findsNothing);
          expect(find.byType(RefreshProgressIndicator), findsNothing);

          // Pagination restarts after the new first page.
          await tester.drag(find.byType(ListView), const Offset(0, -100));
          await tester.pump();

          expect(fetches.map((fetch) => fetch.$1), [0, 0, 1]);
        },
      );

      testWidgets(
        'A failed pull keeps the items and where pagination was',
        (tester) async {
          final fetches = <(int, Completer<List<String>?>)>[];
          final errors = <Object>[];

          await tester.pumpWidget(
            buildPullableList(
              fetches: fetches,
              onError: (error, _) => errors.add(error),
            ),
          );
          fetches.last.$2.complete(['Old 0', 'Old 1', 'Old 2']);
          await tester.pumpAndSettle();

          await pull(tester);
          fetches.last.$2.completeError(Exception('Offline'));
          await tester.pumpAndSettle();

          expect(errors, hasLength(1));
          expect(find.text('Old 0'), findsOneWidget);
          expect(find.text('Try Again', skipOffstage: false), findsNothing);

          await tester.drag(find.byType(ListView), const Offset(0, -100));
          await tester.pump();

          expect(fetches.map((fetch) => fetch.$1), [0, 0, 1]);
        },
      );

      testWidgets(
        'A failed pull resumes the page fetch it interrupted',
        (tester) async {
          final fetches = <(int, Completer<List<String>?>)>[];

          await tester.pumpWidget(
            buildPullableList(
              fetches: fetches,
              onError: (_, _) {},
              itemHeight: 100,
            ),
          );
          fetches.last.$2.complete(['Old 0', 'Old 1', 'Old 2']);
          await tester.pump();
          await tester.pump();

          // 300px of items leave room for page 1.
          expect(fetches.map((fetch) => fetch.$1), [0, 1]);

          await pull(tester);
          expect(fetches.map((fetch) => fetch.$1), [0, 1, 0]);

          fetches[1].$2.complete(['Stale']);
          fetches[2].$2.completeError(Exception('Offline'));
          await tester.pump();
          await tester.pump();

          expect(find.text('Old 0'), findsOneWidget);
          expect(find.text('Stale'), findsNothing);
          expect(fetches.map((fetch) => fetch.$1), [0, 1, 0, 1]);

          fetches.last.$2.complete([]);
          await tester.pumpAndSettle();
        },
      );

      testWidgets(
        'A pull brings the initial items back right away',
        (tester) async {
          final fetches = <(int, Completer<List<String>?>)>[];

          await tester.pumpWidget(
            buildPullableList(
              fetches: fetches,
              initialItems: ['Initial 0', 'Initial 1'],
            ),
          );
          await tester.pump();
          fetches.last.$2.complete(['Item 0']);
          await tester.pumpAndSettle();
          expect(find.text('Item 0', skipOffstage: false), findsOneWidget);

          await pull(tester);

          expect(find.text('Initial 0'), findsOneWidget);
          expect(find.text('Item 0', skipOffstage: false), findsNothing);

          fetches.last.$2.complete([]);
          await tester.pumpAndSettle();
        },
      );

      testWidgets(
        'A failed pull on a list without items shows the new error',
        (tester) async {
          final fetches = <(int, Completer<List<String>?>)>[];
          final controller = ScrollInfinityController();

          await tester.pumpWidget(
            buildPullableList(
              fetches: fetches,
              controller: controller,
              onError: (_, _) {},
            ),
          );
          fetches.last.$2.completeError(Exception('Offline'));
          await tester.pumpAndSettle();
          expect(find.text('Try Again'), findsOneWidget);

          await pull(tester);

          expect(find.text('Try Again'), findsNothing);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          expect(controller.isLoading, isTrue);
          expect(controller.hasError, isFalse);

          fetches.last.$2.completeError(Exception('Still offline'));
          await tester.pumpAndSettle();

          expect(find.text('Try Again'), findsOneWidget);
          expect(controller.isLoading, isFalse);
          expect(controller.hasError, isTrue);
        },
      );

      testWidgets(
        'refresh() clears the items even while a pull is in progress',
        (tester) async {
          final fetches = <(int, Completer<List<String>?>)>[];
          final controller = ScrollInfinityController();

          await tester.pumpWidget(
            buildPullableList(fetches: fetches, controller: controller),
          );
          fetches.last.$2.complete(['Old 0', 'Old 1', 'Old 2']);
          await tester.pumpAndSettle();

          await pull(tester);
          controller.refresh();
          await tester.pump();

          expect(find.text('Old 0'), findsNothing);
          expect(find.byType(CircularProgressIndicator), findsOneWidget);

          fetches[1].$2.complete(['Pulled']);
          fetches[2].$2.complete(['Refreshed']);
          await tester.pumpAndSettle();

          expect(find.text('Refreshed'), findsOneWidget);
          expect(find.text('Pulled'), findsNothing);
        },
      );

      testWidgets(
        'onRefresh future stays pending until the refetch completes',
        (tester) async {
          final completers = <Completer<List<String>?>>[];

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                enablePullToRefresh: true,
                loadData: (page) {
                  final completer = Completer<List<String>?>();
                  completers.add(completer);
                  return completer.future;
                },
                itemBuilder: (item, index) {
                  return SizedBox(height: 150, child: Text(item));
                },
              ),
            ),
          );

          // Resolve the initial fetch.
          completers[0].complete(['Item 0']);
          await tester.pumpAndSettle();

          final refreshIndicator = tester.widget<RefreshIndicator>(
            find.byType(RefreshIndicator),
          );

          var refreshCompleted = false;
          unawaited(
            refreshIndicator.onRefresh().then((_) {
              refreshCompleted = true;
            }),
          );
          await tester.pump();

          // The refetch triggered by refresh() is still in flight: the
          // RefreshIndicator's spinner must not be dismissed yet.
          expect(refreshCompleted, isFalse);

          completers[1].complete(['Item 0']);
          await tester.pump();

          expect(refreshCompleted, isTrue);
        },
      );
    });

    // Tests guarding against stale fetches racing a refresh.
    group('Refresh Race Condition', () {
      testWidgets(
        'Discards an in-flight fetch that resolves after refresh',
        (tester) async {
          final requestedPages = <int>[];
          final completers = <Completer<List<String>?>>[];
          final controller = ScrollInfinityController();

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 2,
                controller: controller,
                loadData: (page) {
                  requestedPages.add(page);
                  final completer = Completer<List<String>?>();
                  completers.add(completer);
                  return completer.future;
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          // The initial fetch for page 0 is in flight.
          expect(requestedPages, [0]);

          // Refreshing while that fetch is pending starts a second fetch
          // for page 0.
          controller.refresh();
          await tester.pump();
          expect(requestedPages, [0, 0]);

          // The stale fetch resolves after the refresh: its batch must be
          // discarded instead of polluting the cleared list.
          completers[0].complete(['Stale A', 'Stale B']);
          await tester.pump();
          expect(find.text('Stale A'), findsNothing);

          // The post-refresh fetch resolves and only its items are shown.
          completers[1].complete(['Fresh A', 'Fresh B']);
          await tester.pump();
          expect(find.text('Fresh A'), findsOneWidget);
          expect(find.text('Fresh B'), findsOneWidget);
          expect(find.text('Stale A'), findsNothing);
          expect(find.text('Stale B'), findsNothing);

          // The list does not fill the screen, so the next page is fetched
          // automatically. It must be page 1: the stale fetch must not have
          // advanced the page index.
          await tester.pump();
          expect(requestedPages, [0, 0, 1]);

          completers[2].complete([]);
          await tester.pump();
        },
      );
    });

    // Tests for properties passed straight through to the underlying
    // `ListView`.
    group('ListView Passthrough', () {
      testWidgets(
        'Applies physics, shrinkWrap and cacheExtent',
        (tester) async {
          const physics = BouncingScrollPhysics();

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                physics: physics,
                shrinkWrap: true,
                cacheExtent: 500,
                loadData: (page) {
                  return mockLoadData(page, totalItems: 5, maxItemsPerPage: 5);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          final listView = tester.widget<ListView>(find.byType(ListView));
          expect(listView.physics, physics);
          expect(listView.shrinkWrap, isTrue);
          expect(
            listView.scrollCacheExtent,
            const ScrollCacheExtent.pixels(500),
          );
        },
      );

      testWidgets(
        'Applies itemExtent, keep-alives, keyboard dismissal and '
        'restorationId',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                itemExtent: 80,
                addAutomaticKeepAlives: false,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                restorationId: 'list',
                loadData: (page) {
                  return mockLoadData(page, totalItems: 5, maxItemsPerPage: 5);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          final listView = tester.widget<ListView>(find.byType(ListView));
          final delegate =
              listView.childrenDelegate as SliverChildBuilderDelegate;

          expect(listView.itemExtent, 80);
          expect(listView.prototypeItem, isNull);
          expect(delegate.addAutomaticKeepAlives, isFalse);
          expect(
            listView.keyboardDismissBehavior,
            ScrollViewKeyboardDismissBehavior.onDrag,
          );
          expect(listView.restorationId, 'list');
        },
      );

      testWidgets(
        'Applies prototypeItem',
        (tester) async {
          const prototype = SizedBox(height: 42);

          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                prototypeItem: prototype,
                loadData: (page) {
                  return mockLoadData(page, totalItems: 5, maxItemsPerPage: 5);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          final listView = tester.widget<ListView>(find.byType(ListView));
          expect(listView.prototypeItem, same(prototype));
          expect(tester.getSize(find.text('Item 0')).height, 42);
        },
      );

      testWidgets(
        'Passes the shared properties through the separated list too',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                addAutomaticKeepAlives: false,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                restorationId: 'separated-list',
                separatorBuilder: (context, index) => const Divider(),
                loadData: (page) {
                  return mockLoadData(page, totalItems: 5, maxItemsPerPage: 5);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          final listView = tester.widget<ListView>(find.byType(ListView));
          final delegate =
              listView.childrenDelegate as SliverChildBuilderDelegate;

          expect(delegate.addAutomaticKeepAlives, isFalse);
          expect(
            listView.keyboardDismissBehavior,
            ScrollViewKeyboardDismissBehavior.onDrag,
          );
          expect(listView.restorationId, 'separated-list');
        },
      );

      testWidgets(
        'Leaves scrollCacheExtent null when cacheExtent is not set',
        (tester) async {
          await tester.pumpWidget(
            buildTestableWidget(
              ScrollInfinity<String>(
                maxItems: 5,
                loadData: (page) {
                  return mockLoadData(page, totalItems: 5, maxItemsPerPage: 5);
                },
                itemBuilder: (item, index) => Text(item),
              ),
            ),
          );

          await tester.pumpAndSettle();

          final listView = tester.widget<ListView>(find.byType(ListView));
          expect(listView.scrollCacheExtent, isNull);
        },
      );

      testWidgets(
        'restorationId restores the scroll offset across a restart',
        (tester) async {
          double currentOffset() {
            return tester
                .state<ScrollableState>(
                  find.descendant(
                    of: find.byType(ListView),
                    matching: find.byType(Scrollable),
                  ),
                )
                .position
                .pixels;
          }

          await tester.pumpWidget(
            buildTestableWidget(
              restorationScopeId: 'app',
              ScrollInfinity<String>(
                maxItems: 10,
                restorationId: 'scroll-infinity',
                // Seeding the list keeps the restored offset within a
                // content extent that exists on the very first frame.
                initialItems: List.generate(10, (index) => 'Item $index'),
                loadData: (page) async => <String>[],
                itemBuilder: (item, index) {
                  return SizedBox(height: 200, child: Text(item));
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(currentOffset(), 0);

          await tester.drag(find.byType(ListView), const Offset(0, -400));
          await tester.pumpAndSettle();

          final offsetBeforeRestart = currentOffset();
          expect(offsetBeforeRestart, greaterThan(0));

          await tester.restartAndRestore();
          await tester.pumpAndSettle();

          expect(currentOffset(), offsetBeforeRestart);
        },
      );
    });

    // Tests for the constructor assertions guarding invalid property
    // combinations.
    group('Configuration Validation', () {
      test('loadMoreThreshold cannot be negative', () {
        expect(
          () => ScrollInfinity<String>(
            maxItems: 5,
            loadMoreThreshold: -1,
            loadData: (page) async => [],
            itemBuilder: (item, index) => Text(item),
          ),
          throwsAssertionError,
        );
      });

      for (final maxItems in [0, -1]) {
        test('maxItems cannot be $maxItems', () {
          expect(
            () => ScrollInfinity<String>(
              maxItems: maxItems,
              loadData: (page) async => [],
              itemBuilder: (item, index) => Text(item),
            ),
            throwsAssertionError,
          );
        });
      }

      test('initialPageIndex cannot be negative', () {
        expect(
          () => ScrollInfinity<String>(
            maxItems: 5,
            initialPageIndex: -1,
            loadData: (page) async => [],
            itemBuilder: (item, index) => Text(item),
          ),
          throwsAssertionError,
        );
      });

      test('interval must be greater than zero', () {
        expect(
          () => ScrollInfinity<String?>(
            maxItems: 5,
            interval: 0,
            loadData: (page) async => [],
            itemBuilder: (item, index) => Text(item ?? ''),
          ),
          throwsAssertionError,
        );
      });

      test('interval requires a nullable generic type T', () {
        expect(
          () => ScrollInfinity<String>(
            maxItems: 5,
            interval: 2,
            loadData: (page) async => [],
            itemBuilder: (item, index) => Text(item),
          ),
          throwsAssertionError,
        );
      });

      test('itemExtent and prototypeItem are mutually exclusive', () {
        expect(
          () => ScrollInfinity<String>(
            maxItems: 5,
            itemExtent: 80,
            prototypeItem: const SizedBox(height: 42),
            loadData: (page) async => [],
            itemBuilder: (item, index) => Text(item),
          ),
          throwsAssertionError,
        );
      });

      test('itemExtent cannot be combined with separatorBuilder', () {
        expect(
          () => ScrollInfinity<String>(
            maxItems: 5,
            itemExtent: 80,
            separatorBuilder: (context, index) => const Divider(),
            loadData: (page) async => [],
            itemBuilder: (item, index) => Text(item),
          ),
          throwsAssertionError,
        );
      });

      test('prototypeItem cannot be combined with separatorBuilder', () {
        expect(
          () => ScrollInfinity<String>(
            maxItems: 5,
            prototypeItem: const SizedBox(height: 42),
            separatorBuilder: (context, index) => const Divider(),
            loadData: (page) async => [],
            itemBuilder: (item, index) => Text(item),
          ),
          throwsAssertionError,
        );
      });

      test('enablePullToRefresh requires a vertical list', () {
        expect(
          () => ScrollInfinity<String>(
            maxItems: 5,
            enablePullToRefresh: true,
            scrollDirection: Axis.horizontal,
            loadData: (page) async => [],
            itemBuilder: (item, index) => Text(item),
          ),
          throwsAssertionError,
        );
      });

      test('maxRetries cannot be negative', () {
        expect(
          () => ScrollInfinity<String>(
            maxItems: 5,
            maxRetries: -1,
            loadData: (page) async => [],
            itemBuilder: (item, index) => Text(item),
          ),
          throwsAssertionError,
        );
      });
    });
  });
}

/// Hosts a [ScrollInfinity] whose `interval` can be toggled at runtime
/// while keeping a stable `loadData` reference, used to reproduce state
/// resets triggered by `interval` changing alone.
class _IntervalToggleHost extends StatefulWidget {
  const _IntervalToggleHost({required this.loadData});

  final Future<List<String>?> Function(int page) loadData;

  @override
  State<_IntervalToggleHost> createState() => _IntervalToggleHostState();
}

class _IntervalToggleHostState extends State<_IntervalToggleHost> {
  int? _interval;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ElevatedButton(
          key: const Key('toggle_interval'),
          onPressed: () => setState(
            () => _interval = _interval == null ? 2 : null,
          ),
          child: const Text('Toggle interval'),
        ),
        Expanded(
          child: ScrollInfinity<String?>(
            maxItems: 5,
            interval: _interval,
            loadData: widget.loadData,
            itemBuilder: (item, index) => Text(item ?? 'interval_$index'),
          ),
        ),
      ],
    );
  }
}
