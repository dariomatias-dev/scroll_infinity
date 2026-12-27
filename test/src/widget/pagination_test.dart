import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

import '../../helpers.dart';

void main() {
  // Tests related to fetching data and paginating through the list.
  group('ScrollInfinity Data Loading and Pagination', () {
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

    // A list with `shrinkWrap` never scrolls inside another scroll view, whose
    // offset then decides when a page is needed.
    group('with shrinkWrap inside a scroll view', () {
      Widget buildList({
        required VoidCallback onFetch,
        Axis scrollDirection = Axis.vertical,
        bool reverse = false,
        double itemExtent = 100,
      }) {
        return ScrollInfinity<String>(
          shrinkWrap: true,
          scrollDirection: scrollDirection,
          reverse: reverse,
          maxItems: 10,
          loadData: (page) {
            onFetch();
            return mockLoadData(page, totalItems: 100);
          },
          itemBuilder: (item, index) {
            return SizedBox.square(dimension: itemExtent, child: Text(item));
          },
        );
      }

      for (final (direction, reverse) in [
        (Axis.vertical, false),
        (Axis.vertical, true),
        (Axis.horizontal, false),
        (Axis.horizontal, true),
      ]) {
        testWidgets(
          'Fetches as the scroll view nears the end of the list '
          '(${direction.name}, reverse: $reverse)',
          (tester) async {
            final scrollController = ScrollController();
            addTearDown(scrollController.dispose);

            var callCount = 0;

            await tester.pumpWidget(
              buildTestableWidget(
                SingleChildScrollView(
                  controller: scrollController,
                  scrollDirection: direction,
                  reverse: reverse,
                  child: SizedBox(
                    width: direction == Axis.horizontal ? null : 100,
                    height: direction == Axis.horizontal ? 100 : null,
                    child: buildList(
                      scrollDirection: direction,
                      reverse: reverse,
                      onFetch: () => callCount++,
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            // The test viewport measures 800x600. A page of 1000px leaves the
            // threshold of 200px out of reach only in the vertical lists.
            final initialCount = direction == Axis.vertical ? 1 : 2;
            expect(callCount, initialCount);
            expect(find.text('Load More'), findsNothing);

            scrollController.jumpTo(
              scrollController.position.maxScrollExtent - 250,
            );
            await tester.pumpAndSettle();
            expect(callCount, initialCount);

            scrollController.jumpTo(
              scrollController.position.maxScrollExtent - 150,
            );
            await tester.pumpAndSettle();
            expect(callCount, initialCount + 1);
          },
        );
      }

      testWidgets(
        'Waits for the scroll view to reach a list below the fold',
        (tester) async {
          final scrollController = ScrollController();
          addTearDown(scrollController.dispose);

          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              SingleChildScrollView(
                controller: scrollController,
                child: Column(
                  children: [
                    const SizedBox(height: 2000),
                    buildList(itemExtent: 10, onFetch: () => callCount++),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(callCount, 1);

          scrollController.jumpTo(scrollController.position.maxScrollExtent);
          await tester.pumpAndSettle();

          // 100px per page, up to 200px past the end of the viewport.
          expect(callCount, greaterThan(2));
          expect(find.text('Load More'), findsNothing);
          expect(scrollController.position.extentAfter, greaterThan(200));
        },
      );

      testWidgets(
        'Keeps loading when the window grows past the loaded items',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(400, 600);
          addTearDown(tester.view.reset);

          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              SingleChildScrollView(
                child: buildList(onFetch: () => callCount++),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(callCount, 1);

          tester.view.physicalSize = const Size(400, 1200);
          await tester.pumpAndSettle();

          expect(callCount, 2);
        },
      );

      testWidgets(
        'Does not fetch while kept alive out of the viewport',
        (tester) async {
          final scrollController = ScrollController();
          addTearDown(scrollController.dispose);

          final secondPage = Completer<List<String>?>();
          var callCount = 0;

          await tester.pumpWidget(
            buildTestableWidget(
              ListView(
                controller: scrollController,
                children: [
                  _KeepAlive(
                    child: ScrollInfinity<String>(
                      shrinkWrap: true,
                      maxItems: 2,
                      loadData: (page) {
                        callCount++;
                        return page == 1
                            ? secondPage.future
                            : mockLoadData(page, maxItemsPerPage: 2);
                      },
                      itemBuilder: (item, index) {
                        return SizedBox(height: 100, child: Text(item));
                      },
                    ),
                  ),
                  const SizedBox(height: 5000),
                ],
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));
          await tester.pump();
          expect(callCount, 2);

          scrollController.jumpTo(3000);
          await tester.pump();
          secondPage.complete(['Item 2', 'Item 3']);
          await tester.pumpAndSettle();

          expect(callCount, 2);
        },
      );

      testWidgets(
        'Stops following the scroll view once shrinkWrap is turned off',
        (tester) async {
          final scrollController = ScrollController();
          addTearDown(scrollController.dispose);

          var callCount = 0;

          Widget buildPage({required bool shrinkWrap}) {
            return buildTestableWidget(
              SingleChildScrollView(
                controller: scrollController,
                child: Column(
                  children: [
                    SizedBox(
                      height: 400,
                      child: ScrollInfinity<String>(
                        shrinkWrap: shrinkWrap,
                        maxItems: 10,
                        loadData: (page) {
                          callCount++;
                          return mockLoadData(page, totalItems: 100);
                        },
                        itemBuilder: (item, index) {
                          return SizedBox(height: 100, child: Text(item));
                        },
                      ),
                    ),
                    const SizedBox(height: 2000),
                  ],
                ),
              ),
            );
          }

          await tester.pumpWidget(buildPage(shrinkWrap: true));
          await tester.pumpAndSettle();
          await tester.pumpWidget(buildPage(shrinkWrap: false));
          await tester.pumpAndSettle();

          scrollController.jumpTo(500);
          await tester.pumpAndSettle();
          await tester.pumpWidget(const SizedBox());

          // The list scrolls on its own, so only its offset matters.
          expect(callCount, 1);
          expect(tester.takeException(), isNull);
        },
      );
    });
  });
}

/// Keeps [child] mounted after it scrolls out of a lazy list.
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return widget.child;
  }
}
