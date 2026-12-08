import 'package:beak_core/beak_core.dart';

/// The smallest model a panel can list, show, create and edit.
final class ProductModel extends BeakModel {
  /// Creates the fixture model.
  const ProductModel();

  @override
  String get table => 'products';

  @override
  String get displayColumnKey => 'name';

  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'Id'),
    BeakStringColumn(key: 'name', label: 'Name'),
    BeakDecimalColumn(key: 'price', label: 'Price'),
  ];
}
