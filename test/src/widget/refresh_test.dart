import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

import '../../helpers.dart';

void main() {
  // Tests for the `enablePullToRefresh` property.
  group('ScrollInfinity Pull To Refresh', () {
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
  group('ScrollInfinity Refresh Race Condition', () {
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
}
