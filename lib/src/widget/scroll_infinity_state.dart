part of 'scroll_infinity.dart';

class _ScrollInfinityState<T> extends State<ScrollInfinity<T>>
    implements ScrollInfinityControllerState {
  final _itemMapper = IntervalItemMapper<T>();

  /// Created only when the caller does not supply one, and disposed with
  /// this state. A caller-supplied controller is never disposed here.
  ScrollController? _ownedScrollController;

  /// Maximum number of consecutive fetches triggered solely to fill the
  /// viewport. Guards against an unbounded fetch loop when the list never
  /// becomes scrollable (e.g. items with zero extent), in which case
  /// `maxScrollExtent` stays at `0` no matter how many pages are loaded.
  static const _maxViewportFillFetches = 10;

  int _pageIndex = 0;
  int _retryCount = 0;
  int _fetchGeneration = 0;
  int _viewportFillFetches = 0;
  bool _isLoading = false;

  /// Whether the fetch in progress was started by pull-to-refresh, which
  /// keeps the items on screen until the new first page replaces them.
  bool _isRefreshing = false;

  bool _isEndOfList = false;
  bool _isDisposed = false;

  /// The list's latest metrics, or `null` until it is first laid out, which
  /// may take a while when another route covers it.
  ///
  /// Taken from notifications rather than from [_scrollController], whose
  /// position is unavailable when several lists share the controller.
  ScrollMetrics? _metrics;

  /// The scrollable around a list with [ScrollInfinity.shrinkWrap].
  ///
  /// Such a list takes the size of its content instead of scrolling, so the
  /// offset that brings its end into view is the one of this scrollable.
  ScrollableState? _enclosingScrollable;
  ScrollPosition? _enclosingPosition;

  /// The failure from the last fetch attempt, or `null` when it succeeded.
  /// Single source for both [hasError] and the error handed to
  /// `tryAgainBuilder`, so the two can never disagree.
  Object? _error;

  /// The controller driving the list: the caller's when supplied, otherwise
  /// one owned by this state.
  ScrollController get _scrollController =>
      widget.scrollController ??
      (_ownedScrollController ??= ScrollController());

  @override
  bool get isLoading => _isLoading;

  @override
  bool get hasError => _error != null && !_isRefreshing;

  @override
  bool get hasReachedEnd => _isEndOfList;

  @override
  void refresh() => unawaited(_reset());

  @override
  void retry() {
    if (!hasError) return;

    unawaited(_fetchNextPage());
  }

  _ScrollInfinityFooterType get _footerType {
    // The `RefreshIndicator` already shows the progress.
    if (_isRefreshing) return _ScrollInfinityFooterType.none;

    if (hasError) {
      return _retryLimitReached
          ? _ScrollInfinityFooterType.retryLimitReached
          : _ScrollInfinityFooterType.error;
    }
    if (_isLoading) return _ScrollInfinityFooterType.loading;
    if (!_isEndOfList && (!widget.automaticLoading || _fillLimitReached)) {
      return _ScrollInfinityFooterType.manualLoad;
    }
    if (_isEndOfList && _itemMapper.displayItems.isEmpty) {
      return _ScrollInfinityFooterType.empty;
    }
    return _ScrollInfinityFooterType.none;
  }

  Future<void> _initialize() async {
    _pageIndex = widget.initialPageIndex;

    if (widget.initialItems != null) {
      _itemMapper.addAll(widget.initialItems!, interval: widget.interval);
      _checkAfterLayout(_fillViewport);
    } else {
      await _fetchNextPage();
    }
  }

  Future<void> _reset() async {
    if (mounted) {
      setState(() {
        _fetchGeneration++;
        _isLoading = false;
        _isRefreshing = false;
        _clearPages();
      });

      await _initialize();
    }
  }

  /// Drops every loaded page and takes pagination back to its start.
  void _clearPages() {
    _itemMapper.clear();
    _pageIndex = widget.initialPageIndex;
    _retryCount = 0;
    _viewportFillFetches = 0;
    _isEndOfList = false;
    _error = null;
  }

  /// Fetches the first page again, replacing the list only once it arrives.
  Future<void> _pullToRefresh() async {
    // Nothing to wait for: the initial items replace the list right away.
    if (widget.initialItems != null) return _reset();

    setState(() {
      _fetchGeneration++;
      _isLoading = true;
      _isRefreshing = true;
    });

    await _fetchPage(widget.initialPageIndex);
  }

  /// Whether automatic loading gave up on filling the viewport.
  bool get _fillLimitReached => _viewportFillFetches >= _maxViewportFillFetches;

  /// Handles a change to the list's extents, such as its first layout or a
  /// resized viewport.
  bool _onMetricsChanged(ScrollMetricsNotification notification) {
    if (notification.depth == 0) {
      _metrics = notification.metrics;
      _fillViewport();
    }

    return false;
  }

  /// Handles a change to the scroll offset.
  bool _onScroll(ScrollUpdateNotification notification) {
    // Scrollables nested in the items report a greater depth.
    if (notification.depth == 0) {
      _metrics = notification.metrics;
      _loadIfNearEnd();
    }

    return false;
  }

  /// Whether the list changed since its last build, so [_metrics] still
  /// describes the previous content.
  ///
  /// Acting on them would fetch one page too many, e.g. when a page lands
  /// between a frame's layout and the delivery of its metrics.
  bool get _isRebuildPending => (context as Element).dirty;

  bool get _canLoadAutomatically =>
      mounted &&
      !_isRebuildPending &&
      widget.automaticLoading &&
      !_isLoading &&
      !_isEndOfList &&
      !hasError;

  /// Fetches the next page when the offset is within
  /// [ScrollInfinity.loadMoreThreshold] of the end.
  void _loadIfNearEnd() {
    final metrics = _metrics;

    if (metrics == null || !_canLoadAutomatically) return;
    if (metrics.extentAfter > widget.loadMoreThreshold) return;

    unawaited(_loadMore());
  }

  /// Fetches the next page when the list is too short to scroll, since no
  /// scroll event could then ask for it.
  void _fillViewport() {
    final metrics = _metrics;

    if (metrics == null || !_canLoadAutomatically || _fillLimitReached) return;

    if (metrics.maxScrollExtent > 0 || !_isEndNearEnclosingViewport(metrics)) {
      _viewportFillFetches = 0;
      return;
    }

    _viewportFillFetches++;
    unawaited(_fetchNextPage());
  }

  /// Whether the end of the list is within
  /// [ScrollInfinity.loadMoreThreshold] of what [_enclosingScrollable] shows.
  ///
  /// Always `true` without one, when the list's own viewport is what counts.
  bool _isEndNearEnclosingViewport(ScrollMetrics metrics) {
    final viewport = _enclosingScrollable?.context.findRenderObject();
    final list = context.findRenderObject();

    if (viewport is! RenderBox || list is! RenderBox) return true;

    final transform = list.getTransformTo(viewport);

    // A list kept alive out of the viewport has no place in it.
    if (transform.isZero()) return false;

    final bounds = MatrixUtils.transformRect(
      transform,
      Offset.zero & list.size,
    );
    final distance = switch (metrics.axisDirection) {
      AxisDirection.down => bounds.bottom - viewport.size.height,
      AxisDirection.up => -bounds.top,
      AxisDirection.right => bounds.right - viewport.size.width,
      AxisDirection.left => -bounds.left,
    };

    return distance <= widget.loadMoreThreshold;
  }

  /// Starts following the scrollable around the list, if it needs to.
  void _followEnclosingScrollable() {
    final scrollable = widget.shrinkWrap
        ? Scrollable.maybeOf(context, axis: widget.scrollDirection)
        : null;
    final position = scrollable?.position;

    _enclosingScrollable = scrollable;

    if (position != _enclosingPosition) {
      _enclosingPosition?.removeListener(_onEnclosingScroll);
      _enclosingPosition = position?..addListener(_onEnclosingScroll);
    }

    if (scrollable != null) {
      // Depends on the window size, since a larger one may reveal the end of
      // the list without any scrolling.
      MediaQuery.maybeSizeOf(context);
      _checkAfterLayout(_fillViewport);
    }
  }

  void _onEnclosingScroll() {
    if (!_isLoading && !_isEndOfList) _checkAfterLayout(_fillViewport);
  }

  /// Runs [check] once the coming frame is laid out and [_metrics] describes
  /// it.
  ///
  /// The framework delivers the frame's [ScrollMetricsNotification] in a
  /// microtask scheduled during layout, so the check waits for a later one.
  /// It cannot rely on the notification alone: none is sent when the metrics
  /// stay the same, as with a page of zero-extent items.
  void _checkAfterLayout(VoidCallback check) {
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => scheduleMicrotask(check),
    );
  }

  /// Fetches the next page on the user's initiative, by scrolling or through
  /// the "Load More" button, which renews the viewport-fill allowance.
  Future<void> _loadMore() {
    _viewportFillFetches = 0;

    return _fetchNextPage();
  }

  bool get _retryLimitReached =>
      widget.maxRetries != null && _retryCount > widget.maxRetries!;

  Future<void> _fetchNextPage() async {
    if (_isLoading || _isEndOfList || _isDisposed) return;

    if (hasError && _retryLimitReached) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    await _fetchPage(_pageIndex);
  }

  /// Requests [pageIndex] and applies the outcome, unless a reset or a
  /// refresh superseded this fetch in the meantime.
  Future<void> _fetchPage(int pageIndex) async {
    final generation = _fetchGeneration;

    List<T>? newItems;
    Object? error;
    StackTrace? stackTrace;

    try {
      newItems = await _loadPage(pageIndex);
    } on Object catch (exception, exceptionStackTrace) {
      error = exception;
      stackTrace = exceptionStackTrace;
    }

    if (_isDisposed || generation != _fetchGeneration) return;

    if (newItems == null && error == null) {
      error = Exception('loadData returned null for page $pageIndex.');
      stackTrace = StackTrace.current;
    }

    // The new state is applied before any callback runs, so a callback that
    // throws cannot leave it half updated and one that calls
    // `ScrollInfinityController.retry` finds the fetch already finished.
    setState(() {
      final isRefresh = _isRefreshing;

      _isLoading = false;
      _isRefreshing = false;

      if (isRefresh) {
        // A failed refresh leaves the items on screen as they were.
        if (newItems == null && _itemMapper.displayItems.isNotEmpty) return;

        _clearPages();
      }

      _error = error;

      if (newItems == null) {
        _retryCount++;
      } else {
        _retryCount = 0;
        _itemMapper.addAll(newItems, interval: widget.interval);
        _pageIndex++;
        _isEndOfList = newItems.length < widget.maxItems;
      }
    });

    _checkAfterLayout(_fillViewport);

    if (newItems == null) {
      _reportFailure(pageIndex, error!, stackTrace!);
      return;
    }

    _runCallback('onItemsLoaded', () => widget.onItemsLoaded?.call(newItems!));

    if (_isEndOfList) {
      _runCallback('onEndOfList', () => widget.onEndOfList?.call());
    }
  }

  /// Requests a page from [ScrollInfinity.loadData].
  ///
  /// Being `async`, it never completes synchronously, even when `loadData`
  /// throws right away or returns an already completed future. Callbacks
  /// therefore never run while the widget is being built.
  ///
  /// The page is copied so that a lazy list (e.g. one from [List.cast])
  /// fails here, before any of its items reach the display list.
  Future<List<T>?> _loadPage(int pageIndex) async {
    final items = await widget.loadData(pageIndex);

    return items == null ? null : List<T>.of(items);
  }

  /// Hands a failed fetch to [ScrollInfinity.onError] or, without one,
  /// prints it in debug mode so that it does not go unnoticed.
  ///
  /// It is not passed to [FlutterError.reportError]: crash reporters listen
  /// there, and would record every lost connection as a crash.
  void _reportFailure(int pageIndex, Object error, StackTrace stackTrace) {
    final onError = widget.onError;

    if (onError != null) {
      _runCallback('onError', () => onError(error, stackTrace));
    } else if (kDebugMode) {
      debugPrintStack(
        label: 'ScrollInfinity failed to load page $pageIndex: $error',
        stackTrace: stackTrace,
        maxFrames: 8,
      );
    }
  }

  /// Runs a caller-supplied callback, reporting anything it throws instead
  /// of treating it as a failed fetch.
  void _runCallback(String name, VoidCallback callback) {
    try {
      callback();
    } on Object catch (exception, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: exception,
          stack: stackTrace,
          library: 'scroll_infinity',
          context: ErrorDescription('while calling $name'),
        ),
      );
    }
  }

  /// The caller's physics, or, with pull-to-refresh, physics that accept the
  /// gesture even when the content is too short to scroll.
  ScrollPhysics? get _physics {
    if (widget.physics != null || !widget.enablePullToRefresh) {
      return widget.physics;
    }

    return const AlwaysScrollableScrollPhysics();
  }

  Widget _buildListView() {
    final hasHeader = widget.header != null;
    final headerCount = hasHeader ? 1 : 0;
    final footerType = _footerType;
    final hasFooter = footerType != _ScrollInfinityFooterType.none;
    final displayItems = _itemMapper.displayItems;
    final itemCount = headerCount + displayItems.length + (hasFooter ? 1 : 0);
    final separatorBuilder = widget.separatorBuilder;

    final cacheExtent = widget.cacheExtent == null
        ? null
        : ScrollCacheExtent.pixels(widget.cacheExtent!);

    Widget itemBuilder(BuildContext context, int index) {
      if (hasHeader && index == 0) {
        return widget.header!;
      }

      final itemIndex = index - headerCount;

      if (itemIndex < displayItems.length) {
        final finalIndex = _itemMapper.indexFor(
          itemIndex,
          useRealItemIndex: widget.useRealItemIndex,
          interval: widget.interval,
        );

        return widget.itemBuilder(displayItems[itemIndex], finalIndex);
      }

      return _buildFooter(footerType);
    }

    if (separatorBuilder == null) {
      return ListView.builder(
        controller: _scrollController,
        scrollDirection: widget.scrollDirection,
        reverse: widget.reverse,
        padding: widget.padding,
        physics: _physics,
        shrinkWrap: widget.shrinkWrap,
        scrollCacheExtent: cacheExtent,
        itemExtent: widget.itemExtent,
        prototypeItem: widget.prototypeItem,
        addAutomaticKeepAlives: widget.addAutomaticKeepAlives,
        keyboardDismissBehavior: widget.keyboardDismissBehavior,
        restorationId: widget.restorationId,
        itemCount: itemCount,
        itemBuilder: itemBuilder,
      );
    }

    return ListView.separated(
      controller: _scrollController,
      scrollDirection: widget.scrollDirection,
      reverse: widget.reverse,
      padding: widget.padding,
      physics: _physics,
      shrinkWrap: widget.shrinkWrap,
      scrollCacheExtent: cacheExtent,
      addAutomaticKeepAlives: widget.addAutomaticKeepAlives,
      keyboardDismissBehavior: widget.keyboardDismissBehavior,
      restorationId: widget.restorationId,
      itemCount: itemCount,
      separatorBuilder: (context, index) {
        if (hasHeader && index == 0) {
          return const SizedBox.shrink();
        }

        final itemIndex = index - headerCount;
        if (itemIndex >= 0 && itemIndex < displayItems.length - 1) {
          return separatorBuilder(context, itemIndex);
        }

        return const SizedBox.shrink();
      },
      itemBuilder: itemBuilder,
    );
  }

  /// Every change to the pagination state goes through here, so it is also
  /// where the controller learns about them.
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    widget.controller?.handleStateChange();
  }

  @override
  void initState() {
    super.initState();

    widget.controller?.attach(this);
    unawaited(_initialize());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    _followEnclosingScrollable();
  }

  @override
  void didUpdateWidget(covariant ScrollInfinity<T> oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.controller != oldWidget.controller) {
      oldWidget.controller?.detach(this);
      widget.controller?.attach(this);
    }

    if (widget.shrinkWrap != oldWidget.shrinkWrap ||
        widget.scrollDirection != oldWidget.scrollDirection) {
      _followEnclosingScrollable();
    }

    if (widget.scrollController != null) {
      _ownedScrollController?.dispose();
      _ownedScrollController = null;
    }

    if (widget.maxItems != oldWidget.maxItems ||
        widget.interval != oldWidget.interval ||
        widget.initialPageIndex != oldWidget.initialPageIndex) {
      unawaited(_reset());
    } else if (widget.automaticLoading && !oldWidget.automaticLoading) {
      // The list may already be at its end, where the "Load More" button was.
      _checkAfterLayout(_loadIfNearEnd);
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    widget.controller?.detach(this);
    _enclosingPosition?.removeListener(_onEnclosingScroll);
    _ownedScrollController?.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget child = ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        scrollbars: widget.scrollbars,
      ),
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: _onMetricsChanged,
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: _onScroll,
          child: _buildListView(),
        ),
      ),
    );

    if (widget.enablePullToRefresh) {
      child = RefreshIndicator(
        onRefresh: _pullToRefresh,
        child: child,
      );
    }

    return child;
  }
}
