part of 'scroll_infinity.dart';

/// Maps each footer state to the caller's widget or to the default one.
extension _ScrollInfinityFooterBuilder<T> on _ScrollInfinityState<T> {
  Widget _buildFooter(_ScrollInfinityFooterType type) {
    return switch (type) {
      _ScrollInfinityFooterType.none => const SizedBox.shrink(),
      _ScrollInfinityFooterType.loading =>
        widget.loading ??
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
      _ScrollInfinityFooterType.error =>
        widget.tryAgainBuilder?.call(_error!, _fetchNextPage) ??
            ScrollInfinityActionButton(
              label: 'Try Again',
              onPressed: _fetchNextPage,
            ),
      _ScrollInfinityFooterType.retryLimitReached =>
        widget.retryLimitReached ??
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Retry limit has been reached.'),
              ),
            ),
      _ScrollInfinityFooterType.manualLoad =>
        widget.loadMoreBuilder?.call(_loadMore) ??
            ScrollInfinityActionButton(
              label: 'Load More',
              onPressed: _loadMore,
            ),
      _ScrollInfinityFooterType.empty =>
        widget.empty ?? const Center(child: Text('No items found.')),
    };
  }
}
