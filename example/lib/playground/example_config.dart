/// @docImport 'package:example/playground/config_screen.dart';
/// @docImport 'package:example/playground/display_screen.dart';
/// @docImport 'package:scroll_infinity/scroll_infinity.dart';
library;

import 'package:flutter/widgets.dart';

/// Immutable set of options assembled on [ConfigScreen] and applied to the
/// [ScrollInfinity] widget shown on [DisplayScreen].
class ExampleConfig {
  /// Creates an [ExampleConfig].
  const ExampleConfig({
    required this.scrollDirection,
    required this.maxItems,
    required this.initialPageIndex,
    required this.interval,
    required this.maxRetries,
    required this.loadMoreThreshold,
    required this.enableHeader,
    required this.enableSeparators,
    required this.reverse,
    required this.scrollbars,
    required this.enablePullToRefresh,
    required this.enableInterval,
    required this.useRealItemIndex,
    required this.enableFixedExtent,
    required this.enableBouncingPhysics,
    required this.enableInitialItems,
    required this.enableEmptyList,
    required this.automaticLoading,
    required this.simulateErrors,
    required this.enableRetry,
    required this.enableRetryLimit,
    required this.enableCustomBuilders,
  });

  /// The scroll direction of the list.
  final Axis scrollDirection;

  /// The maximum number of items fetched per page.
  final int maxItems;

  /// The page index the first fetch starts from.
  final int initialPageIndex;

  /// The number of data items between interval placeholders.
  final int interval;

  /// The maximum number of retry attempts allowed after an error.
  final int maxRetries;

  /// The distance, in pixels, from the end of the list at which the next
  /// page starts loading.
  final double loadMoreThreshold;

  /// Whether a header widget is shown above the list.
  final bool enableHeader;

  /// Whether separators are inserted between the list items.
  final bool enableSeparators;

  /// Whether the list grows in the reverse direction (chat-style).
  final bool reverse;

  /// Whether scrollbars are visible.
  final bool scrollbars;

  /// Whether the list is wrapped in a pull-to-refresh indicator.
  final bool enablePullToRefresh;

  /// Whether interval placeholders are inserted into the list.
  final bool enableInterval;

  /// Whether data items and placeholders keep independent indexes.
  final bool useRealItemIndex;

  /// Whether every child is forced to the same extent.
  final bool enableFixedExtent;

  /// Whether the list bounces at its ends on every platform.
  final bool enableBouncingPhysics;

  /// Whether the list is seeded with items before the first fetch.
  final bool enableInitialItems;

  /// Whether the mock data source has no items at all.
  final bool enableEmptyList;

  /// Whether new pages are fetched automatically on scroll.
  final bool automaticLoading;

  /// Whether the mock data source randomly fails.
  final bool simulateErrors;

  /// Whether retrying is allowed after a failed fetch. When `false`, the
  /// list is built with `maxRetries: 0`.
  final bool enableRetry;

  /// Whether [maxRetries] is enforced.
  final bool enableRetryLimit;

  /// Whether custom widgets replace the default state widgets.
  final bool enableCustomBuilders;
}
