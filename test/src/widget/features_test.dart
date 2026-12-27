import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

import '../../helpers.dart';

void main() {
  // Tests for optional features and specific property behaviors.
  group('ScrollInfinity Feature-Specific Properties', () {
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
}
