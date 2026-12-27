import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

void main() {
  // Tests for the constructor assertions guarding invalid property
  // combinations.
  group('ScrollInfinity Configuration Validation', () {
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
}
