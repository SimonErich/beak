/// The case conversions every emitter names things with.
///
/// One place, so a table, the class generated for it and the file it lives
/// in cannot disagree about how `order_items` is spelled. The plurals live
/// next door in `inflection.dart`.
library;

/// The words of a `snake_case` name; empty segments (a leading, trailing or
/// doubled underscore) are dropped.
Iterable<String> _wordsOf(String snake) =>
    snake.split('_').where((word) => word.isNotEmpty);

/// [text] with its first letter in upper case.
///
/// ```dart
/// upperFirst('product'); // 'Product'
/// ```
String upperFirst(String text) =>
    text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

/// [text] with its first letter in lower case.
///
/// ```dart
/// lowerFirst('ProductVariant'); // 'productVariant'
/// ```
String lowerFirst(String text) =>
    text.isEmpty ? text : '${text[0].toLowerCase()}${text.substring(1)}';

/// `released_at` -> `releasedAt`, the Dart name of a column or table.
///
/// A name without a word (`_`, or the empty string) is returned unchanged.
///
/// ```dart
/// camelCaseOf('order_items'); // 'orderItems'
/// ```
String camelCaseOf(String snake) {
  final List<String> words = _wordsOf(snake).toList();
  if (words.isEmpty) {
    return snake;
  }
  return [words.first, ...words.skip(1).map(upperFirst)].join();
}

/// `stock_level` -> `StockLevel`, a type name, without singularizing.
///
/// ```dart
/// pascalCaseOf('product_status'); // 'ProductStatus'
/// ```
String pascalCaseOf(String snake) => _wordsOf(snake).map(upperFirst).join();

/// `OrderItem` -> `order_item`, the file and column spelling of a Dart name.
///
/// An underscore goes before every capital that follows a lower-case letter
/// or a digit, so a run of capitals stays one word: `HTTPServer` is
/// `httpserver`.
///
/// ```dart
/// snakeCaseOf('OrderItem'); // 'order_item'
/// snakeCaseOf('unitPrice'); // 'unit_price'
/// ```
String snakeCaseOf(String camel) => camel
    .replaceAllMapped(
      RegExp('(?<=[a-z0-9])[A-Z]'),
      (match) => '_${match.group(0)}',
    )
    .toLowerCase();

/// `released_at` -> `Released at`, the sentence a generated doc comment or
/// label starts from.
///
/// ```dart
/// sentenceCaseOf('add_status_to_products'); // 'Add status to products'
/// ```
String sentenceCaseOf(String snake) => upperFirst(snake.replaceAll('_', ' '));

/// `unitPrice` -> `Unit Price`, the label a field gets when it names none.
///
/// ```dart
/// titleCaseOf('unitPrice'); // 'Unit Price'
/// ```
String titleCaseOf(String identifier) => upperFirst(
  identifier.replaceAllMapped(
    RegExp('([a-z0-9])([A-Z])'),
    (match) => '${match[1]} ${match[2]}',
  ),
);

/// `acme_admin` -> `Acme Admin`, the title a package, folder or table name
/// reads as. Splits at underscores and hyphens.
///
/// ```dart
/// titleOfName('order_items'); // 'Order Items'
/// titleOfName('my-shop');     // 'My Shop'
/// ```
String titleOfName(String name) => name
    .split(RegExp('[_-]'))
    .where((word) => word.isNotEmpty)
    .map(upperFirst)
    .join(' ');
