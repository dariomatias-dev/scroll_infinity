import 'package:flutter/material.dart';

/// Mocks the `loadData` function for testing purposes.
///
/// Simulates loading a list of items based on the `pageIndex`.
Future<List<String>?> mockLoadData(
  int pageIndex, {
  int totalItems = 30,
  int maxItemsPerPage = 10,
  bool throwErrorOnPage = false,
  int errorPage = 0,
}) async {
  // Simulate network latency.
  await Future<void>.delayed(
    const Duration(
      milliseconds: 20,
    ),
  );

  if (throwErrorOnPage && pageIndex == errorPage) {
    throw Exception('Failed to load data');
  }

  final start = pageIndex * maxItemsPerPage;
  if (start >= totalItems) {
    return []; // End of the list.
  }

  final end = (start + maxItemsPerPage > totalItems)
      ? totalItems
      : start + maxItemsPerPage;

  return List.generate(end - start, (i) => 'Item ${start + i}');
}

/// Wraps a widget in a MaterialApp to make it testable.
///
/// This is used to ensure that MaterialApp and Scaffold context is
/// available during the test.
///
/// Pass [restorationScopeId] to make the subtree restorable, which state
/// restoration tests need.
Widget buildTestableWidget(Widget child, {String? restorationScopeId}) {
  return MaterialApp(
    restorationScopeId: restorationScopeId,
    home: Scaffold(
      body: Directionality(
        textDirection: TextDirection.ltr,
        child: child,
      ),
    ),
  );
}
