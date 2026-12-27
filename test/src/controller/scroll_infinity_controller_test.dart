import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

import '../../helpers.dart';

void main() {
  // Tests for driving a mounted `ScrollInfinity` via
  // `ScrollInfinityController`.
  group('ScrollInfinity External Controller', () {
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
}
