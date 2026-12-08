import 'package:test/test.dart';

import '../support/beak_cli_internals.dart';

void main() {
  group('naming', () {
    test('camelCaseOf joins snake_case words, dropping empty ones', () {
      expect(camelCaseOf('released_at'), 'releasedAt');
      expect(camelCaseOf('order__items_'), 'orderItems');
      expect(camelCaseOf('name'), 'name');
      expect(camelCaseOf('_'), '_');
    });

    test('pascalCaseOf capitalises every word without singularizing', () {
      expect(pascalCaseOf('product_status'), 'ProductStatus');
      expect(pascalCaseOf('order_items'), 'OrderItems');
      expect(pascalCaseOf(''), '');
    });

    test('snakeCaseOf splits before a capital after a lower case letter', () {
      expect(snakeCaseOf('OrderItem'), 'order_item');
      expect(snakeCaseOf('unitPrice2Tax'), 'unit_price2_tax');
      expect(snakeCaseOf('HTTPServer'), 'httpserver');
    });

    test('upperFirst and lowerFirst change only the first letter', () {
      expect(upperFirst('product'), 'Product');
      expect(lowerFirst('ProductVariant'), 'productVariant');
      expect(upperFirst(''), '');
      expect(lowerFirst(''), '');
    });

    test('sentence, title and name casing read as words', () {
      expect(
        sentenceCaseOf('add_status_to_products'),
        'Add status to products',
      );
      expect(titleCaseOf('unitPrice'), 'Unit Price');
      expect(titleOfName('acme_admin'), 'Acme Admin');
      expect(titleOfName('my-shop'), 'My Shop');
    });
  });
}
