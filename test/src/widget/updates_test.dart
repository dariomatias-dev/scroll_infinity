import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

import '../../helpers.dart';

void main() {
  // Tests covering how the widget reacts to `didUpdateWidget` when its
  // configuration changes while mounted.
  group('ScrollInfinity Widget Updates', () {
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
  group('ScrollInfinity Lifecycle', () {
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
