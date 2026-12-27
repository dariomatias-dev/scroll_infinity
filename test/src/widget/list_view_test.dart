import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_test/flutter_test.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

import '../../helpers.dart';

void main() {
  // Tests for properties passed straight through to the underlying
  // `ListView`.
  group('ScrollInfinity ListView Passthrough', () {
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
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
}
