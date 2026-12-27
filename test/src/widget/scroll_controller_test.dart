import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

import '../../helpers.dart';

void main() {
  // Tests for the optional external `scrollController`.
  group('ScrollInfinity External ScrollController', () {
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
}
