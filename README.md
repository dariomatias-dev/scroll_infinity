<br>
<div align="center">
  <img src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart">
</div>
<br>

<p align="center">
  <strong>Language:</strong>
  <strong>English</strong> | <a href="README.es.md">Español</a> | <a href="README.pt-BR.md">Português (BR)</a>
</p>

<h1 align="center">Scroll Infinity</h1>

<p align="center">
  A Flutter widget that provides an infinite scrollable list with built-in support for paginated data loading, state handling, and flexible customization.
  <br>
  <a href="#about-the-project"><strong>Explore the docs »</strong></a>
  <br><br>
  <a href="https://pub.dev/packages/scroll_infinity">View on pub.dev</a>
  ·
  <a href="https://dariomatias-dev.github.io/scroll_infinity/">Live Demo</a>
  ·
  <a href="https://github.com/dariomatias-dev/scroll_infinity/issues">Report Bug</a>
  ·
  <a href="https://github.com/dariomatias-dev/scroll_infinity/issues">Request Feature</a>
</p>

<div align="center">
  <a href="https://pub.dev/packages/scroll_infinity"><img src="https://img.shields.io/pub/v/scroll_infinity.svg" alt="pub.dev version"></a>
  <a href="https://pub.dev/packages/scroll_infinity/score"><img src="https://img.shields.io/pub/likes/scroll_infinity" alt="pub.dev likes"></a>
  <a href="https://pub.dev/packages/scroll_infinity/score"><img src="https://img.shields.io/pub/points/scroll_infinity" alt="pub.dev points"></a>
  <a href="https://github.com/dariomatias-dev/scroll_infinity/actions/workflows/ci.yml"><img src="https://github.com/dariomatias-dev/scroll_infinity/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI status"></a>
</div>

## Table of Contents

- [About The Project](#about-the-project)
- [Preview](#preview)
- [Features](#features)
- [Built With](#built-with)
- [Getting Started](#getting-started)
  - [Requirements](#requirements)
  - [Installation](#installation)
- [Usage](#usage)
  - [Basic Vertical Scroll](#basic-vertical-scroll)
  - [Basic Horizontal Scroll](#basic-horizontal-scroll)
  - [Vertical Scroll with Interval](#vertical-scroll-with-interval)
  - [Controller (Refresh & Retry)](#controller-refresh--retry)
  - [Switching Data Sources](#switching-data-sources)
  - [Pull-to-Refresh](#pull-to-refresh)
  - [Manual Loading](#manual-loading)
  - [Error and Analytics Callbacks](#error-and-analytics-callbacks)
- [Properties](#properties)
- [Contributing](#contributing)
- [License](#license)
- [Author](#author)

## About The Project

ScrollInfinity simplifies implementing infinite scroll lists in Flutter. It handles paginated loading, state management (loading, empty, error), and user interactions, letting developers focus on building item UIs.

It offers customization for manual/automatic loading, custom state widgets, and both vertical and horizontal layouts.

### Development Environment

| Tool        | Version Used |
| ----------- | ------------ |
| Flutter SDK | 3.44.6       |
| Dart SDK    | 3.12.2       |

## Preview

<p align="center">
  <img src="screenshots/catalog.gif" alt="Product catalog loading pages while it scrolls" width="270">
</p>

The product catalog of the [example](example): pages loading on scroll, categories, and search. [Try it in the browser](https://dariomatias-dev.github.io/scroll_infinity/).

## Features

- Infinite scroll with pagination
- Manual or automatic data loading
- Custom "Load More" and "Try Again" builders
- Loading, error, and empty states handling
- Optional scrollbars, header widget, and separators
- Vertical and horizontal scrolling support
- Reversed scroll direction (e.g. chat-style lists)
- Initial items support
- Insert null values at intervals (ads/dividers)
- Retry attempts limit on error
- Real item index mapping with intervals
- `ScrollInfinityController` for external refresh/retry, with listeners for the loading state
- External `ScrollController` for scroll-to-top and offset reading
- Pull-to-refresh that keeps the items on screen until the new ones arrive
- Configurable load-more trigger threshold
- `onError`, with the stack trace, and `onItemsLoaded` callbacks for logging/analytics
- `onEndOfList` callback and `hasReachedEnd` getter for the last page
- The failure that caused the error state is handed to `tryAgainBuilder`
- Passthrough of `physics`, `shrinkWrap`, `cacheExtent`, `itemExtent`, `prototypeItem`, `addAutomaticKeepAlives`, `keyboardDismissBehavior`, and `restorationId` to the underlying `ListView`

## Built With

- **[Flutter](https://flutter.dev/)** - A UI toolkit by Google for building beautiful, natively compiled applications for mobile, web, and desktop from a single codebase.  
- **[Dart](https://dart.dev/)** - The programming language used for Flutter, optimized for building fast apps on any platform.

## Getting Started

### Requirements

| Requirement | Version |
| ----------- | ------- |
| Dart SDK    | >=3.12.0 <4.0.0 |
| Flutter SDK | >=3.44.0 |

Supports Android, iOS, web, Windows, Linux, and macOS.

> **Heads up:** the minimum SDK was raised to **Dart 3.12 / Flutter 3.44**. On older SDKs (such as Flutter 3.35) `flutter pub get` will fail to resolve. Upgrade the SDK first, or stay on `scroll_infinity: 0.5.2`.

### Installation

```bash
flutter pub add scroll_infinity
```

## Usage

A new page is requested when the scroll gets within `loadMoreThreshold` pixels of the end of the list (200 by default), or right away while the items do not fill the screen.
A page with fewer items than `maxItems`, even an empty one, ends the list.
If `loadData` throws or returns `null`, the error state is shown.

**Note:** Use a nullable type `T?` when using `interval`, as null values are inserted.

The [example](example) directory contains an app with a product catalog, with search and categories, and a playground to try most properties.

### Basic Vertical Scroll

```dart

import 'package:flutter/material.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

void main() {
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  static const _maxItems = 20;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ScrollInfinity<int>(
          maxItems: _maxItems,
          loadData: (page) async {
            await Future<void>.delayed(const Duration(seconds: 2));

            return List.generate(
              _maxItems,
              (index) => page * _maxItems + index + 1,
            );
          },
          itemBuilder: (value, index) {
            return ListTile(
              title: Text('Item $value'),
              subtitle: Text('Subtitle $value'),
            );
          },
        ),
      ),
    );
  }
}
```

### Basic Horizontal Scroll

```dart

import 'package:flutter/material.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

void main() {
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  static const _maxItems = 10;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SizedBox(
          height: 100.0,
          child: ScrollInfinity<int>(
            scrollDirection: Axis.horizontal,
            maxItems: _maxItems,
            loadData: (page) async {
              await Future<void>.delayed(const Duration(seconds: 2));

              return List.generate(
                _maxItems,
                (index) => page * _maxItems + index + 1,
              );
            },
            itemBuilder: (value, index) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Text('Item $value'),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
```

### Vertical Scroll with Interval

```dart

import 'package:flutter/material.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

void main() {
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  static const _maxItems = 20;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ScrollInfinity<int?>(
          maxItems: _maxItems,
          interval: 2,
          loadData: (page) async {
            await Future<void>.delayed(const Duration(seconds: 2));

            return List.generate(
              _maxItems,
              (index) => page * _maxItems + index + 1,
            );
          },
          itemBuilder: (value, index) {
            if (value == null) return const Divider();

            return ListTile(
              title: Text('Item $value'),
            );
          },
        ),
      ),
    );
  }
}
```

### Controller (Refresh & Retry)

Use a `ScrollInfinityController` to trigger `refresh()`/`retry()` from outside the widget (e.g. a button) and to read `isLoading`/`hasError`. Dispose it in `dispose()` since you created it.

`retry()` re-requests the page that failed. It is a no-op when the last fetch succeeded or once `maxRetries` is exhausted: use `refresh()` to restart the list instead.

To drive the scroll position instead of pagination, pass a plain `ScrollController` to `scrollController`. The list uses an internal one when you omit it, and never disposes the one you pass. In the `body` of a `NestedScrollView`, pass `PrimaryScrollController.of(context)` so that the header collapses with the list.

```dart
final _scrollController = ScrollController();

void _scrollToTop() {
  _scrollController.animateTo(
    0,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
  );
}
```

```dart
final _controller = ScrollInfinityController();

@override
void dispose() {
  _controller.dispose();
  super.dispose();
}

@override
Widget build(BuildContext context) {
  return ScrollInfinity<int>(
    controller: _controller,
    maxItems: _maxItems,
    loadData: _loadData,
    itemBuilder: _itemBuilder,
  );
}

// Elsewhere, e.g. a FloatingActionButton:
onPressed: () => _controller.refresh(),
```

The controller notifies its listeners whenever `isLoading`, `hasError` or `hasReachedEnd` changes. Use a `ListenableBuilder` to follow it, e.g. to disable a button during a fetch:

```dart
ListenableBuilder(
  listenable: _controller,
  builder: (context, _) {
    return IconButton(
      icon: const Icon(Icons.refresh),
      onPressed: _controller.isLoading ? null : _controller.refresh,
    );
  },
)
```

### Switching Data Sources

`loadData` is a `Function`, so passing an inline closure (e.g. `loadData: (page) => ...`) creates a new instance on every rebuild. Comparing it by identity would reset the list on every parent `setState`, which is rarely what you want. Because of that, changing `loadData` alone does **not** reset the list.

To load a different data set (e.g. switching category or search query), either:

- Call `_controller.refresh()` explicitly when the source changes, or
- Give the `ScrollInfinity` a new `Key` (e.g. `ValueKey(category)`) so Flutter remounts it from scratch. A `ScrollInfinityController` can be kept: it drives the new list.

```dart
ScrollInfinity<int>(
  key: ValueKey(_category),
  maxItems: _maxItems,
  loadData: (page) => _loadData(_category, page),
  itemBuilder: _itemBuilder,
)
```

### Pull-to-Refresh

Set `enablePullToRefresh` to wrap the list in a `RefreshIndicator` that restarts pagination from `initialPageIndex`. It requires a vertical list.

The items stay on screen until the new first page replaces them. If that fetch fails, they are kept and only `onError` is called. The gesture also works on short, empty, and failed lists, unless you pass your own `physics`: in that case, use `AlwaysScrollableScrollPhysics` or set it as the `parent`.

```dart
ScrollInfinity<int>(
  enablePullToRefresh: true,
  maxItems: _maxItems,
  loadData: _loadData,
  itemBuilder: _itemBuilder,
)
```

### Manual Loading

Set `automaticLoading` to `false` to show a "Load More" button instead of fetching automatically on scroll. Customize it with `loadMoreBuilder`.

With automatic loading, the button also appears when 10 pages in a row do not fill the screen, e.g. because `itemBuilder` hides every item. Pressing it resumes automatic loading.

```dart
ScrollInfinity<int>(
  automaticLoading: false,
  loadMoreBuilder: (action) {
    return TextButton(
      onPressed: action,
      child: const Text('Load more'),
    );
  },
  maxItems: _maxItems,
  loadData: _loadData,
  itemBuilder: _itemBuilder,
)
```

### Error and Analytics Callbacks

Use `onError` to log/report failures and `onItemsLoaded` to observe successfully fetched items (e.g. analytics). Neither affects the build, and an exception thrown by them is reported to `FlutterError` without affecting the list.

`onError` receives the exception thrown by `loadData` and its stack trace, or a synthetic `Exception` when `loadData` returns `null` instead of throwing. Without `onError`, failures are printed to the console in debug mode.

`onEndOfList` fires once the last page arrives, that is, when `loadData` returns fewer items than `maxItems`. A reset starts a new cycle that can reach the end again. To read the same state instead of reacting to it, use `ScrollInfinityController.hasReachedEnd`.

```dart
ScrollInfinity<int>(
  onError: (error, stackTrace) {
    log('Failed to load items', error: error, stackTrace: stackTrace);
  },
  onItemsLoaded: (items) => analytics.logEvent('items_loaded', {'count': items.length}),
  onEndOfList: () => log('All pages loaded'),
  maxItems: _maxItems,
  loadData: _loadData,
  itemBuilder: _itemBuilder,
)
```

## Properties

**Core Data Handling**

| Name             | Type                                  | Default | Description |
| ---------------- | ------------------------------------- | ------- | ----------- |
| loadData         | `Future<List<T>?> Function(int)`      | -       | Fetch data for each page |
| itemBuilder      | `Widget Function(T value, int index)` | -       | Builds each item. `index` is mapped by `useRealItemIndex`/`interval` |
| maxItems         | `int`                                 | -       | Max items per request. Must be greater than zero |
| initialItems     | `List<T>?`                            | null    | Items before first fetch. Does not advance pagination: set `initialPageIndex` past them to avoid refetching the same page. Applied on init and on reset only |
| initialPageIndex | `int`                                 | 0       | Starting page index. Changing it resets the list |
| controller       | `ScrollInfinityController?`           | null    | External refresh/retry and loading/error state, with listeners |
| scrollController | `ScrollController?`                   | null    | External scroll position (scroll-to-top, offset). Owned by the caller; internal one is used when null |
| onItemsLoaded    | `void Function(List<T> items)?`       | null    | Called with fetched items on each successful load |
| onEndOfList      | `VoidCallback?`                       | null    | Called once the last page has been loaded |

**Layout & Appearance**

| Name                    | Type                                  | Default  | Description |
| ----------------------- | ------------------------------------- | -------- | ----------- |
| scrollDirection         | `Axis`                                | vertical | Scroll direction |
| reverse                 | `bool`                                | false    | Reverses scroll/growth direction (e.g. chat lists) |
| padding                 | `EdgeInsetsGeometry?`                 | null     | Internal padding |
| header                  | `Widget?`                             | null     | Header widget |
| separatorBuilder        | `Widget Function(BuildContext, int)?` | null     | Separators. `index` is the raw display position, unaffected by `useRealItemIndex`/`interval` |
| scrollbars              | `bool`                                | true     | Show scrollbars |
| enablePullToRefresh     | `bool`                                | false    | Wraps list in a `RefreshIndicator`. Vertical lists only |
| physics                 | `ScrollPhysics?`                      | null     | Passed to the underlying `ListView`. With `enablePullToRefresh`, defaults to `AlwaysScrollableScrollPhysics` |
| shrinkWrap              | `bool`                                | false    | Passed to the underlying `ListView`. Inside another scroll view, pages are fetched as that one nears the end of the list |
| cacheExtent             | `double?`                             | null     | Passed to the underlying `ListView` |
| itemExtent              | `double?`                             | null     | Fixed extent for every child, header and footer included. Not allowed with `prototypeItem` or `separatorBuilder` |
| prototypeItem           | `Widget?`                             | null     | Sizes every child after this widget. Same restrictions as `itemExtent` |
| addAutomaticKeepAlives  | `bool`                                | true     | Passed to the underlying `ListView` |
| keyboardDismissBehavior | `ScrollViewKeyboardDismissBehavior?`  | null     | Keyboard dismissal while dragging; falls back to the ambient `ScrollBehavior` |
| restorationId           | `String?`                             | null     | Restores the scroll offset (not the loaded pages) |

**Behavioral Features**

| Name              | Type     | Default | Description |
| ----------------- | -------- | ------- | ----------- |
| interval          | `int?`   | null    | Null item insertion interval |
| useRealItemIndex  | `bool`   | true    | Independent indexing |
| automaticLoading  | `bool`   | true    | Auto-fetch on scroll |
| loadMoreThreshold | `double` | 200     | Distance from list end that triggers the next page |

**Error Handling**

| Name       | Type                                 | Default | Description |
| ---------- | ------------------------------------ | ------- | ----------- |
| maxRetries | `int?`                               | null    | Retries allowed after a failed fetch, not counting the initial attempt. `0` makes the failure final; pair it with `retryLimitReached: const SizedBox.shrink()` to fail silently |
| onError    | `void Function(Object, StackTrace)?` | null    | Called on failure, with the thrown exception or a synthetic one when `loadData` returns `null`, and its stack trace |

**State-Specific Widgets**

| Name              | Type                                     | Default | Description |
| ----------------- | ---------------------------------------- | ------- | ----------- |
| loading           | `Widget?`                                | null    | Loading state widget |
| empty             | `Widget?`                                | null    | Empty state widget |
| tryAgainBuilder   | `Widget Function(Object, VoidCallback)?` | null    | "Try Again" widget, built with the failure that caused the error state |
| loadMoreBuilder   | `Widget Function(VoidCallback)?`         | null    | "Load More" widget |
| retryLimitReached | `Widget?`                                | null    | Retry limit reached widget |

## Contributing

1. Fork the project
2. Create a feature branch:

   ```bash
   git checkout -b feature/AmazingFeature
   ```

3. Commit changes:

   ```bash
   git commit -m 'Add some AmazingFeature'
   ```

4. Push to branch:

   ```bash
   git push origin feature/AmazingFeature
   ```

5. Open a Pull Request

## License

Distributed under the MIT License. See the [LICENSE](LICENSE) file for more information.

## Author

Developed by **Dário Matias**:

- Portfolio: [https://dariomatias-dev.com](https://dariomatias-dev.com)
- GitHub: [https://github.com/dariomatias-dev](https://github.com/dariomatias-dev)
- Email: [dariomatias.dev@gmail.com](mailto:dariomatias.dev@gmail.com)
- Instagram: [https://instagram.com/dariomatias_dev](https://instagram.com/dariomatias_dev)
- LinkedIn: [https://linkedin.com/in/dariomatias-dev](https://linkedin.com/in/dariomatias-dev)
