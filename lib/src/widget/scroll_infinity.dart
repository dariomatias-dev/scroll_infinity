import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:scroll_infinity/src/controller/scroll_infinity_controller.dart';
import 'package:scroll_infinity/src/models/interval_item_mapper.dart';
import 'package:scroll_infinity/src/ui/scroll_infinity_action_button.dart';

part 'scroll_infinity_footer_type.dart';
part 'scroll_infinity_state.dart';
part 'scroll_infinity_footer_builder.dart';

/// A widget that displays a scrollable list with support for paginated
/// data loading.
class ScrollInfinity<T> extends StatefulWidget {
  /// Creates a [ScrollInfinity] widget.
  const ScrollInfinity({
    required this.loadData,
    required this.itemBuilder,
    required this.maxItems,
    super.key,

    // Core Data Handling
    this.initialItems,
    this.initialPageIndex = 0,
    this.controller,
    this.scrollController,
    this.onItemsLoaded,
    this.onEndOfList,

    // Layout & Appearance
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.padding,
    this.header,
    this.separatorBuilder,
    this.scrollbars = true,
    this.enablePullToRefresh = false,
    this.physics,
    this.shrinkWrap = false,
    this.cacheExtent,
    this.itemExtent,
    this.prototypeItem,
    this.addAutomaticKeepAlives = true,
    this.keyboardDismissBehavior,
    this.restorationId,

    // Behavioral Features
    this.interval,
    this.useRealItemIndex = true,
    this.automaticLoading = true,
    this.loadMoreThreshold = 200,

    // Error Handling
    this.maxRetries,
    this.onError,

    // State-Specific Widgets
    this.loading,
    this.empty,
    this.tryAgainBuilder,
    this.loadMoreBuilder,
    this.retryLimitReached,
  }) : assert(
         maxItems > 0,
         'maxItems must be greater than zero.',
       ),
       assert(
         initialPageIndex >= 0,
         'The initial page index cannot be less than zero.',
       ),
       assert(
         interval == null || interval > 0,
         'The interval must be greater than zero.',
       ),
       assert(
         !(interval != null) || null is T,
         'When `interval` is used, the generic type `T` must be nullable '
         '(e.g., String?).',
       ),
       assert(
         maxRetries == null || maxRetries >= 0,
         'maxRetries cannot be negative.',
       ),
       assert(
         loadMoreThreshold >= 0,
         'loadMoreThreshold cannot be negative.',
       ),
       assert(
         itemExtent == null || prototypeItem == null,
         'You can only pass one of itemExtent and prototypeItem.',
       ),
       assert(
         (itemExtent == null && prototypeItem == null) ||
             separatorBuilder == null,
         'itemExtent and prototypeItem cannot be combined with '
         'separatorBuilder, because separators do not share the item '
         'extent.',
       ),
       assert(
         !enablePullToRefresh || scrollDirection == Axis.vertical,
         'enablePullToRefresh requires a vertical list, because '
         'RefreshIndicator ignores horizontal drags.',
       );

  // Core Data Handling

  /// Callback responsible for fetching data for each page.
  final Future<List<T>?> Function(
    int pageIndex,
  )
  loadData;

  /// Builder function responsible for rendering each item in the list.
  ///
  /// When an interval is used, `value` will be `null` for interval items.
  /// A nullable type must be used for `T`
  /// (e.g., `String?`) if `interval` is non-null.
  ///
  /// `index` is mapped according to [useRealItemIndex] and [interval] (see
  /// [useRealItemIndex] for details). This differs from
  /// [separatorBuilder]'s `index`, which is always the raw display
  /// position and ignores both properties.
  final Widget Function(
    T value,
    int index,
  )
  itemBuilder;

  /// The maximum number of items to retrieve per request.
  ///
  /// Must be greater than zero. A page with fewer items than this ends the
  /// list.
  final int maxItems;

  /// A list of items displayed before the first data fetch is initiated.
  ///
  /// These items do **not** advance pagination: the first fetch still asks
  /// [loadData] for [initialPageIndex]. If [initialItems] already holds the
  /// contents of a page, set [initialPageIndex] to the page after it (e.g.
  /// `initialPageIndex: 1`) so that page is not fetched twice.
  ///
  /// Applied when the widget is first built and on every reset (pull-to-
  /// refresh, [ScrollInfinityController.refresh], or a change to [maxItems],
  /// [interval] or [initialPageIndex]). Passing a different list on a plain
  /// rebuild has no effect.
  final List<T>? initialItems;

  /// The starting index from which to begin loading data.
  ///
  /// Changing it after the first build resets the list and restarts
  /// pagination from the new index.
  final int initialPageIndex;

  /// Optional controller to trigger [ScrollInfinityController.refresh] or
  /// [ScrollInfinityController.retry] externally and read
  /// [ScrollInfinityController.isLoading]/[ScrollInfinityController.hasError].
  final ScrollInfinityController? controller;

  /// Controls the position the list is scrolled to.
  ///
  /// Supply one to scroll programmatically (e.g. back to the top), to read
  /// the current offset, or to share the position with another widget. When
  /// `null`, an internal controller is used instead.
  ///
  /// Lists sharing one instance paginate independently, but
  /// [ScrollController.offset] and [ScrollController.position] then throw,
  /// since both require a single attached scroll view.
  ///
  /// The caller owns the instance it passes: it is never disposed by
  /// [ScrollInfinity] and must outlive the widget or be replaced before it
  /// is disposed. This is the list's scroll position only — use [controller]
  /// to drive pagination.
  final ScrollController? scrollController;

  /// Called with the raw items returned by [loadData] whenever a fetch
  /// succeeds. Useful for analytics; it does not affect the build.
  ///
  /// An exception thrown here is reported through [FlutterError.reportError]
  /// and does not count as a failed fetch. The same applies to [onEndOfList]
  /// and [onError].
  final void Function(List<T> items)? onItemsLoaded;

  /// Called once the last page has been loaded — that is, when [loadData]
  /// returns fewer items than [maxItems], including when the very first
  /// page comes back short or empty.
  ///
  /// Fires after [onItemsLoaded] for that page, and only once per
  /// pagination cycle: a reset (pull-to-refresh,
  /// [ScrollInfinityController.refresh], or a change to [maxItems],
  /// [interval] or [initialPageIndex]) starts a new cycle that can reach
  /// the end again.
  final VoidCallback? onEndOfList;

  // Layout & Appearance

  /// Defines the scroll direction of the list. Defaults to [Axis.vertical].
  final Axis scrollDirection;

  /// Whether the list scrolls in the reading direction (`false`, the
  /// default) or the opposite direction (`true`).
  ///
  /// Useful for chat-style layouts: with `reverse: true`, item `0` (the
  /// newest message) is drawn at the end of the list, and pagination
  /// (triggered by scrolling toward the list's start) loads older items.
  final bool reverse;

  /// Defines the internal padding of the list view.
  final EdgeInsetsGeometry? padding;

  /// A widget displayed at the beginning of the list.
  final Widget? header;

  /// A builder that inserts separators between list items.
  ///
  /// `index` is always the raw display position (0-based, interval
  /// placeholders included) — unlike [itemBuilder]'s `index`, it is not
  /// affected by [useRealItemIndex].
  final Widget Function(
    BuildContext context,
    int index,
  )?
  separatorBuilder;

  /// Determines whether scrollbars should be displayed. Defaults to `true`.
  final bool scrollbars;

  /// Wraps the list in a [RefreshIndicator] that refetches from
  /// [initialPageIndex] on pull-to-refresh. Defaults to `false`.
  ///
  /// The items stay on screen until the new first page replaces them. If
  /// that fetch fails, they are kept, together with the pagination state,
  /// and the failure is only passed to [onError].
  /// [ScrollInfinityController.refresh] clears the list right away instead.
  ///
  /// Requires a vertical list. The gesture also works while the content is
  /// too short to scroll, unless [physics] says otherwise.
  ///
  /// The gesture always starts at the top of the list. With [reverse], that
  /// is where the last loaded items are, not the first ones.
  final bool enablePullToRefresh;

  /// Passed to the underlying [ListView.physics].
  ///
  /// When `null` and [enablePullToRefresh] is `true`,
  /// [AlwaysScrollableScrollPhysics] is used so that a short list can be
  /// pulled. To combine other physics with pull-to-refresh, pass them as its
  /// `parent`.
  final ScrollPhysics? physics;

  /// Passed directly to the underlying [ListView.shrinkWrap].
  /// Defaults to `false`.
  ///
  /// Inside another scroll view, such a list takes the size of its content
  /// and does not scroll. Pages are then fetched as that scroll view brings
  /// the end of the list within [loadMoreThreshold].
  final bool shrinkWrap;

  /// Cache extent, in logical pixels, passed to the underlying
  /// [ListView] as a [ScrollCacheExtent.pixels] value.
  final double? cacheExtent;

  /// Forces every child to the given extent along the scroll axis, which
  /// lets the list skip measuring them.
  ///
  /// Applies to [header] and to the footer widgets as well, not only to
  /// the items. Cannot be combined with [prototypeItem] or with
  /// [separatorBuilder].
  final double? itemExtent;

  /// Sizes every child after this widget's extent along the scroll axis.
  ///
  /// The same caveats as [itemExtent] apply: it also constrains [header]
  /// and the footer, and cannot be combined with [itemExtent] or with
  /// [separatorBuilder].
  final Widget? prototypeItem;

  /// Whether to wrap each child in an [AutomaticKeepAlive].
  ///
  /// Passed to the underlying [ListView]. Defaults to `true`; set it to
  /// `false` when no child needs to stay alive while scrolled away.
  final bool addAutomaticKeepAlives;

  /// How the list dismisses the on-screen keyboard while dragging.
  ///
  /// Passed to the underlying [ListView]. When `null`, the ambient
  /// [ScrollBehavior] decides.
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;

  /// Restoration ID for the underlying [ListView]'s scroll offset.
  ///
  /// Saves and restores the scroll position across state restoration; the
  /// loaded pages themselves are not restored.
  final String? restorationId;

  // Behavioral Features

  /// Specifies an interval at which a `null` value is inserted into the list.
  final int? interval;

  /// If `true`, real data items have their own index that ignores interval
  /// (`null`) items, meaning data items and interval items have independent
  /// indexes.
  ///
  /// The default is `true`.
  final bool useRealItemIndex;

  /// Determines if new items are fetched automatically on scroll.
  ///
  /// If `false`, a 'Load More' button will be displayed at the end of the
  /// list. Defaults to `true`.
  ///
  /// When the items do not fill the viewport, pages are fetched until they
  /// do. After 10 such pages in a row (e.g. because [itemBuilder] hides
  /// every item) the 'Load More' button is shown instead, and pressing it
  /// resumes automatic loading.
  final bool automaticLoading;

  /// Distance in pixels from the end of the list at which the next page
  /// starts loading. Defaults to `200`.
  final double loadMoreThreshold;

  // Error Handling

  /// Maximum number of retries after a failed data fetch.
  ///
  /// The first failure is not a retry, so `maxRetries: 2` allows up to three
  /// requests for the same page (one initial attempt plus two retries) before
  /// [retryLimitReached] is shown.
  ///
  /// With `0` the first failure is final: no retry trigger is offered and
  /// [ScrollInfinityController.retry] becomes a no-op. Pair it with
  /// `retryLimitReached: const SizedBox.shrink()` to fail silently, leaving
  /// error reporting to [onError].
  ///
  /// If `null`, retries will be attempted indefinitely. The default is `null`.
  final int? maxRetries;

  /// Called whenever a fetch fails: with the exception thrown by
  /// [loadData], or with a synthetic [Exception] when [loadData] returns
  /// `null` instead of throwing.
  ///
  /// Use this to log or report the real error; it does not build UI.
  /// `stackTrace` leads to where the exception was thrown, or, for the
  /// synthetic one, to [ScrollInfinity] itself.
  ///
  /// When `null`, failures are printed to the console in debug mode only.
  ///
  /// Calling [ScrollInfinityController.retry] from here retries right away.
  /// Set [maxRetries] when doing so, otherwise a permanent failure is
  /// retried forever.
  final void Function(
    Object error,
    StackTrace stackTrace,
  )?
  onError;

  // State-Specific Widgets

  /// Custom widget shown during the loading of additional data.
  final Widget? loading;

  /// Widget displayed when the initial data fetch returns an empty result.
  final Widget? empty;

  /// A builder that constructs a custom 'Try Again' widget when an error
  /// occurs.
  ///
  /// `error` is the failure that caused this state — the exception thrown
  /// by [loadData], or a synthetic [Exception] when [loadData] returned
  /// `null` — so the message can be tailored to the kind of failure.
  /// Calling `action` retries the failed page.
  ///
  /// This renders the error; use [onError] to log or report it.
  final Widget Function(
    Object error,
    VoidCallback action,
  )?
  tryAgainBuilder;

  /// A builder that constructs a custom 'Load More' widget when
  /// [automaticLoading] is `false`, or when it stopped before filling the
  /// viewport.
  final Widget Function(
    VoidCallback action,
  )?
  loadMoreBuilder;

  /// A widget to display when the [maxRetries] limit has been reached.
  ///
  /// If not provided, a default message is shown. Use
  /// `const SizedBox.shrink()` to show nothing at all.
  final Widget? retryLimitReached;

  @override
  State<ScrollInfinity<T>> createState() => _ScrollInfinityState<T>();
}
