import 'dart:async';

import 'package:example/catalog/product_repository.dart';
import 'package:flutter/material.dart';
import 'package:scroll_infinity/scroll_infinity.dart';

/// A product list that is filtered by category and by a search field.
class CatalogScreen extends StatefulWidget {
  /// Creates a [CatalogScreen].
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  static const _pageSize = 20;
  static const _searchDelay = Duration(milliseconds: 400);

  final _repository = const ProductRepository();
  final _controller = ScrollInfinityController();
  Timer? _searchTimer;

  ProductCategory _category = ProductCategory.books;
  String _query = '';

  @override
  void dispose() {
    _searchTimer?.cancel();
    _controller.dispose();

    super.dispose();
  }

  /// Waits for a pause in the typing, so that not every letter is searched.
  void _onSearchChanged(String text) {
    _searchTimer?.cancel();
    _searchTimer = Timer(_searchDelay, () {
      setState(() => _query = text.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Catalog'),
        actions: <Widget>[
          // The controller notifies its listeners whenever a fetch starts or
          // ends.
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              return IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: _controller.isLoading ? null : _controller.refresh,
                tooltip: 'Refresh',
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'Search',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: _onSearchChanged,
              ),
            ),
            SegmentedButton<ProductCategory>(
              segments: [
                for (final category in ProductCategory.values)
                  ButtonSegment(value: category, label: Text(category.label)),
              ],
              selected: {_category},
              onSelectionChanged: (selection) {
                setState(() => _category = selection.single);
              },
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ScrollInfinity<Product>(
                // A new key replaces the list with one that starts over, at
                // the first page of the new filters. Changing `loadData`
                // alone would keep the items already loaded.
                key: ValueKey((_category, _query)),
                controller: _controller,
                maxItems: _pageSize,
                enablePullToRefresh: true,
                loadData: (pageIndex) {
                  return _repository.fetchPage(
                    category: _category,
                    query: _query,
                    pageIndex: pageIndex,
                    pageSize: _pageSize,
                  );
                },
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (product, index) {
                  return ListTile(
                    title: Text(product.name),
                    trailing: Text('\$${product.price}'),
                  );
                },
                empty: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    'No ${_category.label.toLowerCase()} match "$_query".',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
