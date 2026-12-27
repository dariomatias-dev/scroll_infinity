/// @docImport 'package:example/playground/config_screen.dart';
library;

import 'dart:async';
import 'dart:developer' as dev;
import 'dart:math';

import 'package:example/playground/example_config.dart';
import 'package:flutter/material.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

/// Displays a [ScrollInfinity] widget assembled from an [ExampleConfig].
class DisplayScreen extends StatefulWidget {
  /// Creates a [DisplayScreen].
  const DisplayScreen({
    required this.config,
    super.key,
  });

  /// The options selected on [ConfigScreen].
  final ExampleConfig config;

  @override
  State<DisplayScreen> createState() => _DisplayScreenState();
}

class _DisplayScreenState extends State<DisplayScreen> {
  static const _totalPages = 5;

  final _controller = ScrollInfinityController();
  final _scrollController = ScrollController();
  final _random = Random();

  ExampleConfig get _config => widget.config;

  bool get _isVertical => _config.scrollDirection == Axis.vertical;

  /// An icon that points to where the first item is.
  IconData get _scrollToStartIcon {
    if (_isVertical) {
      return _config.reverse
          ? Icons.vertical_align_bottom
          : Icons.vertical_align_top;
    }

    return _config.reverse ? Icons.last_page : Icons.first_page;
  }

  @override
  void dispose() {
    _controller.dispose();
    // ScrollInfinity never disposes a caller-supplied controller.
    _scrollController.dispose();

    super.dispose();
  }

  void _scrollToStart() {
    unawaited(
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      ),
    );
  }

  /// Simulates a network request to fetch paginated data.
  ///
  /// Always succeeds on the first page so the list renders, may fail
  /// randomly afterwards (alternating between throwing and returning
  /// `null`), and deterministically ends after [_totalPages] pages by
  /// returning a partial page.
  Future<List<Color>?> _loadData(int pageIndex) async {
    await Future<void>.delayed(const Duration(milliseconds: 1500));

    if (_config.enableEmptyList) return [];

    final page = pageIndex - _config.initialPageIndex;

    if (_config.simulateErrors && page > 0 && _random.nextInt(3) == 0) {
      if (_random.nextBool()) {
        throw Exception('Network failure on page $pageIndex.');
      }

      return null;
    }

    final isLastPage = page >= _totalPages - 1;
    final itemCount = isLastPage ? _config.maxItems ~/ 2 : _config.maxItems;

    return List.generate(itemCount, (index) {
      return Color.fromARGB(
        255,
        _random.nextInt(256),
        _random.nextInt(256),
        _random.nextInt(256),
      );
    });
  }

  void _onError(Object error, StackTrace stackTrace) {
    dev.log(
      'ScrollInfinity fetch failed.',
      name: 'example',
      error: error,
      stackTrace: stackTrace,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$error'),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _onItemsLoaded(List<Color?> items) {
    dev.log('ScrollInfinity loaded ${items.length} items.', name: 'example');
  }

  void _onEndOfList() {
    dev.log('ScrollInfinity reached the end of the list.', name: 'example');
  }

  List<Color> _generateInitialItems() {
    return List.generate(
      _config.maxItems,
      (index) => Colors.primaries[index % Colors.primaries.length],
    );
  }

  Widget _buildItem(Color? value, int index) {
    final width = _isVertical ? double.infinity : 200.0;
    final height = _isVertical ? 100.0 : double.infinity;

    if (value == null) {
      return Container(
        width: width,
        height: height,
        color: Colors.grey.shade200,
        alignment: Alignment.center,
        child: Text('Interval Widget $index'),
      );
    }

    return Container(
      width: width,
      height: height,
      color: value,
      alignment: Alignment.center,
      child: Text(
        'Item $index',
        style: TextStyle(
          color: value.computeLuminance() > 0.5 ? Colors.black : Colors.white,
        ),
      ),
    );
  }

  Widget _buildScrollInfinity() {
    final customBuilders = _config.enableCustomBuilders;

    return ScrollInfinity<Color?>(
      // Core
      maxItems: _config.maxItems,
      initialPageIndex: _config.initialPageIndex,
      initialItems: _config.enableInitialItems ? _generateInitialItems() : null,
      loadData: _loadData,
      itemBuilder: _buildItem,
      controller: _controller,
      scrollController: _scrollController,
      onError: _onError,
      onItemsLoaded: _onItemsLoaded,
      onEndOfList: _onEndOfList,
      // Layout
      scrollDirection: _config.scrollDirection,
      reverse: _config.reverse,
      scrollbars: _config.scrollbars,
      enablePullToRefresh: _config.enablePullToRefresh,
      itemExtent: !_config.enableFixedExtent
          ? null
          : _isVertical
          ? 100
          : 200,
      // The parent keeps short lists draggable, which pull-to-refresh needs.
      physics: _config.enableBouncingPhysics
          ? const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            )
          : null,
      header: _config.enableHeader
          ? Container(
              color: Colors.red.withAlpha(204),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(8),
              height: 52,
              child: const Text(
                'Header',
                style: TextStyle(
                  color: Colors.white,
                ),
              ),
            )
          : null,
      separatorBuilder: _config.enableSeparators
          ? (context, index) => _isVertical
                ? const Divider(height: 1)
                : const VerticalDivider(width: 1)
          : null,
      // Behavior
      interval: _config.enableInterval ? _config.interval : null,
      useRealItemIndex: _config.useRealItemIndex,
      automaticLoading: _config.automaticLoading,
      loadMoreThreshold: _config.loadMoreThreshold,
      // Error Handling
      // `maxRetries: 0` makes the first failure final, which is how a list
      // opts out of retrying entirely.
      maxRetries: !_config.enableRetry
          ? 0
          : _config.enableRetryLimit
          ? _config.maxRetries
          : null,
      // Custom State Widgets
      loading: customBuilders
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(
                  strokeWidth: 6,
                  valueColor: AlwaysStoppedAnimation(
                    Colors.orange,
                  ),
                ),
              ),
            )
          : null,
      empty: customBuilders
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Nothing here yet.'),
              ),
            )
          : null,
      loadMoreBuilder: customBuilders
          ? (action) {
              return TextButton.icon(
                onPressed: action,
                icon: const Icon(Icons.add),
                label: const Text('Load More'),
              );
            }
          : null,
      tryAgainBuilder: customBuilders
          ? (error, action) {
              return Padding(
                padding: const EdgeInsets.all(8),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      // The mock alternates between throwing and returning
                      // `null`, so the message differs per failure.
                      Text(
                        '$error',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: action,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Please Try Again'),
                      ),
                    ],
                  ),
                ),
              );
            }
          : null,
      // With retrying off there is no limit to announce, so the slot is
      // emptied to fail silently.
      retryLimitReached: !_config.enableRetry
          ? const SizedBox.shrink()
          : customBuilders
          ? const Card(
              margin: EdgeInsets.all(16),
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Retry limit reached. Please try again later.',
                ),
              ),
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scrollInfinity = _buildScrollInfinity();

    return Scaffold(
      appBar: AppBar(
        title: const Text('ScrollInfinity Example'),
        actions: <Widget>[
          IconButton(
            icon: Icon(_scrollToStartIcon),
            onPressed: _scrollToStart,
            tooltip: 'Scroll To Start',
          ),
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              return IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _controller.isLoading ? null : _controller.refresh,
                tooltip: 'Reset List',
              );
            },
          ),
        ],
      ),
      body: _isVertical
          ? scrollInfinity
          : Center(
              child: SizedBox(
                height: 140,
                child: scrollInfinity,
              ),
            ),
    );
  }
}
