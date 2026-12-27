/// The categories a [Product] can belong to.
enum ProductCategory {
  /// Printed and digital books.
  books('Books', 'Book'),

  /// Video games.
  games('Games', 'Game'),

  /// Music albums.
  music('Music', 'Album');

  const ProductCategory(this.label, this.itemName);

  /// The name of the category.
  final String label;

  /// What a single product of the category is called.
  final String itemName;
}

/// An item of the catalog.
class Product {
  /// Creates a [Product].
  const Product({
    required this.name,
    required this.price,
  });

  /// The name shown in the list, which the search matches.
  final String name;

  /// The price, in dollars.
  final int price;
}

/// Stands in for a remote catalog that is filtered and paginated by the
/// server.
class ProductRepository {
  /// Creates a [ProductRepository].
  const ProductRepository();

  static const _productsPerCategory = 45;

  /// Fetches the page at [pageIndex] of the products of [category] whose
  /// name contains [query].
  Future<List<Product>> fetchPage({
    required ProductCategory category,
    required String query,
    required int pageIndex,
    required int pageSize,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 800));

    final normalizedQuery = query.toLowerCase();

    return [
          for (var i = 1; i <= _productsPerCategory; i++)
            Product(name: '${category.itemName} $i', price: 10 + i * 7 % 50),
        ]
        .where(
          (product) => product.name.toLowerCase().contains(normalizedQuery),
        )
        .skip(pageIndex * pageSize)
        .take(pageSize)
        .toList();
  }
}
