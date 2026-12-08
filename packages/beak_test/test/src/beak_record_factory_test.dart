import 'package:beak_core/beak_core.dart';
import 'package:beak_test/beak_test.dart';
import 'package:test/test.dart';

import '../support/contract_models.dart';

const _product = ProductModel();

/// The typed fields a generator would emit for the fixture products.
const _name = BeakScalarField<String>(
  model: _product,
  column: ProductColumns.name,
);
const _deletedAt = BeakScalarField<DateTime>(
  model: _product,
  column: ProductColumns.deletedAt,
);
const _category = BeakToOneField(
  model: _product,
  relation: ProductRelations.category,
  target: CategoryModel(),
);
const _categoryName = BeakScalarField<String>(
  model: CategoryModel(),
  column: CategoryColumns.name,
);

/// A model exercising the rule-derived value paths.
final class _AccountModel extends BeakModel {
  const _AccountModel();

  @override
  String get table => 'accounts';

  @override
  String get displayColumnKey => 'email';

  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'Id'),
    BeakStringColumn(key: 'email', label: 'Email', rules: [BeakEmail()]),
    BeakStringColumn(key: 'website', label: 'Website', rules: [BeakUrl()]),
    BeakStringColumn(
      key: 'plan',
      label: 'Plan',
      rules: [
        BeakInList<String>(['free', 'pro']),
      ],
    ),
    BeakStringColumn(
      key: 'code',
      label: 'Code',
      rules: [BeakMinLength(12), BeakMaxLength(14)],
    ),
    BeakTextColumn(key: 'bio', label: 'Bio'),
    BeakJsonColumn(key: 'meta', label: 'Meta'),
    BeakColorColumn(key: 'tint', label: 'Tint'),
    BeakBoolColumn(key: 'active', label: 'Active'),
    BeakDateTimeColumn(key: 'joined_at', label: 'Joined'),
    BeakImageColumn(key: 'avatar', label: 'Avatar', storagePath: 'avatars'),
    BeakCustomColumn(key: 'spark', label: 'Spark', tag: BeakColumnTag('spark')),
  ];
}

/// A model whose columns each carry a semantic with its own value shape.
final class _SemanticModel extends BeakModel {
  const _SemanticModel();

  @override
  String get table => 'semantics';

  @override
  String get displayColumnKey => 'slug';

  @override
  List<BeakColumn> get columns => const [
    BeakIntColumn(key: 'id', label: 'Id'),
    BeakStringColumn(
      key: 'contact',
      label: 'Contact',
      semantic: BeakSemantic.email(),
    ),
    BeakStringColumn(key: 'home', label: 'Home', semantic: BeakSemantic.url()),
    BeakStringColumn(
      key: 'phone',
      label: 'Phone',
      semantic: BeakSemantic.phone(),
    ),
    BeakStringColumn(key: 'slug', label: 'Slug', semantic: BeakSemantic.slug()),
    BeakStringColumn(key: 'ref', label: 'Ref', semantic: BeakSemantic.uuid()),
    BeakStringColumn(
      key: 'secret',
      label: 'Secret',
      semantic: BeakSemantic.password(),
    ),
    BeakStringColumn(
      key: 'born_on',
      label: 'Born on',
      semantic: BeakSemantic.calendarDate(),
    ),
    BeakStringColumn(
      key: 'opens_at',
      label: 'Opens at',
      semantic: BeakSemantic.time(),
    ),
    BeakIntColumn(
      key: 'runtime',
      label: 'Runtime',
      semantic: BeakSemantic.duration(),
    ),
    BeakIntColumn(
      key: 'price',
      label: 'Price',
      semantic: BeakSemantic.money(currency: 'EUR'),
    ),
    BeakIntColumn(
      key: 'weight',
      label: 'Weight',
      semantic: BeakSemantic.exactDecimal(scale: 3),
    ),
    BeakIntColumn(
      key: 'size_in_bytes',
      label: 'Size',
      semantic: BeakSemantic.fileSize(),
    ),
    BeakJsonColumn(
      key: 'labels',
      label: 'Labels',
      semantic: BeakSemantic.list(BeakPrimitiveType.string, minItems: 2),
    ),
    BeakJsonColumn(
      key: 'scores',
      label: 'Scores',
      semantic: BeakSemantic.list(BeakPrimitiveType.integer, minItems: 1),
    ),
    BeakJsonColumn(
      key: 'ratios',
      label: 'Ratios',
      semantic: BeakSemantic.list(BeakPrimitiveType.decimal, minItems: 1),
    ),
    BeakJsonColumn(
      key: 'flags',
      label: 'Flags',
      semantic: BeakSemantic.list(BeakPrimitiveType.boolean, minItems: 1),
    ),
    BeakJsonColumn(
      key: 'settings',
      label: 'Settings',
      semantic: BeakSemantic.object(BeakObjectSchema(columns: [])),
    ),
  ];
}

/// A soft-deleting model with its own marker and timestamp keys.
final class _ArchiveModel extends BeakModel {
  const _ArchiveModel();

  @override
  String get table => 'archives';

  @override
  String get displayColumnKey => 'id';

  @override
  bool get softDeletes => true;

  @override
  String get deletedAtColumnKey => 'archived_at';

  @override
  String get isDeletedColumnKey => 'archived';

  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'Id'),
    BeakDateTimeColumn(key: 'archived_at', label: 'Archived at'),
    BeakBoolColumn(key: 'archived', label: 'Archived'),
  ];
}

void main() {
  group('build', () {
    test('populates every declared column', () {
      final record = beakFakeRecord(const _AccountModel());
      for (final column in const _AccountModel().columns) {
        expect(
          record[column.key],
          isNotNull,
          reason: '${column.key} was not populated',
        );
      }
    });

    test('is deterministic under a fixed seed', () {
      expect(
        beakFakeRecord(_product, seed: 42).toRow(),
        beakFakeRecord(_product, seed: 42).toRow(),
      );
    });

    test('a typed override wins over the generated value', () {
      final record = beakFakeRecord(
        _product,
        overrides: [_name.to('Espresso')],
      );
      expect(_name.readFrom(record), 'Espresso');
    });

    test('refuses an override for a field of another model', () {
      expect(
        () => beakFakeRecord(_product, overrides: [_categoryName.to('Tea')]),
        throwsA(isA<BeakConfigurationException>()),
      );
    });

    test('a link writes the foreign key of its belongs-to field', () {
      final record = beakFakeRecord(
        _product,
        links: [
          _category.linkTo(BeakRecordRef.of(const CategoryModel(), 'c1')),
        ],
      );
      expect(record[ProductRelations.category.foreignKey]?.raw, 'c1');
    });

    test('refuses a link to a draft record', () {
      expect(
        () => beakFakeRecord(
          _product,
          links: [
            _category.linkTo(
              BeakRecordRef.draftOf(const CategoryModel(), 'new-category'),
            ),
          ],
        ),
        throwsA(isA<BeakConfigurationException>()),
      );
    });

    test('leaves the soft-delete marker unset', () {
      // A fixture that arrives deleted is invisible to every query.
      final record = beakFakeRecord(_product);
      expect(record[ProductColumns.deletedAt.key], isNull);
    });

    test('sets the soft-delete marker when asked explicitly', () {
      final deleted = beakFakeRecord(
        _product,
        overrides: [_deletedAt.to(DateTime.utc(2026))],
      );
      expect(_deletedAt.readFrom(deleted), DateTime.utc(2026));
    });

    test('reads the soft-delete keys the model declares', () {
      final record = beakFakeRecord(const _ArchiveModel());
      expect(record['archived_at'], isNull);
      expect(record['archived']?.raw, isFalse);
    });

    test('numbers an integer primary key', () {
      final factory = BeakRecordFactory();
      final first = factory.build(const _SemanticModel());
      final second = factory.build(const _SemanticModel());
      expect(first['id'], const BeakIntValue(1));
      expect(second['id'], const BeakIntValue(2));
    });

    test('derives the primary key from the table', () {
      expect('${beakFakeRecord(_product)['id']?.raw}', startsWith('products-'));
    });
  });

  group('values satisfy their column rules', () {
    late BeakRecord record;

    setUp(() => record = beakFakeRecord(const _AccountModel()));

    test('an email column gets an address', () {
      expect('${record['email']?.raw}', contains('@'));
    });

    test('a url column gets a URL', () {
      expect('${record['website']?.raw}', startsWith('https://'));
    });

    test('an in-list column picks a declared option', () {
      expect(['free', 'pro'], contains('${record['plan']?.raw}'));
    });

    test('length rules bound the generated text', () {
      final String code = '${record['code']?.raw}';
      expect(code.length, greaterThanOrEqualTo(12));
      expect(code.length, lessThanOrEqualTo(14));
    });

    test('numeric bounds are respected', () {
      final product = beakFakeRecord(_product);
      final double price = ProductColumns.price.require(product);
      final int stock = ProductColumns.stock.require(product);
      expect(price, inInclusiveRange(1, 500));
      expect(stock, inInclusiveRange(0, 99));
    });

    test('an enum column picks a declared value', () {
      expect(
        ProductColumns.status.readFrom(beakFakeRecord(_product)),
        isA<ProductStatus>(),
      );
    });

    test('an upload column points inside its storage path', () {
      expect('${record['avatar']?.raw}', startsWith('avatars/'));
    });

    test('a colour column gets a hex value', () {
      expect('${record['tint']?.raw}', matches(RegExp(r'^#[0-9a-f]{6}$')));
    });

    test('a semantic column gets a value its own validation accepts', () {
      const model = _SemanticModel();
      final factory = BeakRecordFactory(seed: 3);
      for (var index = 0; index < 30; index++) {
        final record = factory.build(model);
        expect(const BeakValidation().validate(model, record), isEmpty);
        for (final column in model.columns) {
          expect(
            () => column.semantic.decode(record[column.key]),
            returnsNormally,
            reason: '${column.key} is not in its semantic shape',
          );
        }
      }
    });

    test('a list semantic gets at least its minimum items', () {
      final record = beakFakeRecord(const _SemanticModel());
      final Object? labels = const BeakSemantic.list(
        BeakPrimitiveType.string,
      ).decode(record['labels']);
      expect(labels, hasLength(2));
    });

    test('the values round-trip through their own typed readers', () {
      // The strongest statement of correctness available: what the factory
      // wrote, the column can read back as its declared type.
      for (final column in const _AccountModel().columns) {
        if (column case final BeakTypedColumn<Object> typed) {
          expect(
            typed.readFrom(record),
            isNotNull,
            reason: '${column.key} produced a value its own column cannot read',
          );
        }
      }
    });
  });

  group('buildMany', () {
    test('produces distinct records', () {
      final records = BeakRecordFactory().buildMany(_product, 3);
      final ids = {for (final record in records) '${record['id']?.raw}'};
      expect(records, hasLength(3));
      expect(ids, hasLength(3), reason: 'each record needs its own key');
    });

    test('applies the same overrides to each', () {
      final records = BeakRecordFactory().buildMany(
        _product,
        3,
        overrides: [_name.to('Same')],
      );
      expect(records.map(_name.readFrom), everyElement('Same'));
    });

    test('zero records is an empty list, not an error', () {
      expect(BeakRecordFactory().buildMany(_product, 0), isEmpty);
    });
  });
}
