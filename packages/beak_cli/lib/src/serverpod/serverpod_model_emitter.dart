import '../dart_string.dart';
import '../labels/project_labels.dart';
import '../naming.dart';
import '../project/beak_emitters.dart';
import '../schema/beak_reserved_names.dart';
import '../schema/beak_schema_emitter.dart';
import '../schema/beak_schema_ir.dart';
import 'generate_sync.dart';

/// Emits the Dart `beak generate` writes into a definitions package: the part
/// next to each definition class and the libraries of `lib/src/generated/`.
///
/// A part reads like the one `beak prepare` writes for a Beak-owned class
/// ([BeakSchemaEmitter.emit]); only the model class differs, because
/// Serverpod and the definition class decide its table and keys,
/// capabilities, permissions and admission.
abstract final class ServerpodModelEmitter {
  /// The part `beak generate` writes next to a Serverpod definition class.
  ///
  /// The body is what [BeakSchemaEmitter.emit] writes for a Beak-owned
  /// class, with the facts Serverpod and the definition class decide: table
  /// and keys, capabilities, permissions, admission and, when the class
  /// declares them, its behavior and rules.
  static String emitPart(
    BeakGeneratedModel model,
    List<BeakGeneratedModel> all, {
    BeakProjectLabels labels = BeakProjectLabels.none,
    required String package,
  }) {
    final schemas = [for (final other in all) other.schema];
    return BeakSchemaEmitter.emitPartWith(
      header: _partHeader(model.schema, package),
      schema: model.schema,
      all: schemas,
      labels: labels,
      writeModel: (buffer, names) =>
          _writeGeneratedModel(buffer, model, schemas, names),
    );
  }

  static String _partHeader(BeakSchemaIr schema, String package) =>
      '$beakGeneratedHeader\n'
      '\n'
      "part of 'package:$package/${schema.libraryPath}';\n"
      '\n';

  /// The one support library a definition class imports.
  ///
  /// It re-exports the enums and the write binding, so a class declares one
  /// generated import instead of one per file.
  static String emitDefinitionSupport({
    required bool enums,
    required bool writes,
  }) {
    final buffer = StringBuffer()
      ..writeln(beakGeneratedHeader)
      ..writeln()
      ..writeln('library;')
      ..writeln();
    if (enums) buffer.writeln("export 'enums.dart';");
    if (writes) buffer.writeln("export 'writes.dart';");
    return buffer.toString();
  }

  /// The Serverpod [enums] the models use, as one self-contained library.
  static String emitEnums(List<BeakGeneratedEnum> enums) {
    final buffer = StringBuffer()
      ..writeln(beakGeneratedHeader)
      ..writeln();
    for (final type in enums) {
      buffer
        ..writeln('/// Exact Serverpod wire names of `${type.name}`.')
        ..writeln('enum ${type.name} {');
      for (final (index, value) in type.values.indexed) {
        buffer
          ..writeln('  /// Serverpod value `${value.name}`.')
          ..writeln(
            '  ${value.name}${type.properties.isEmpty ? '' : '(${value.properties.join(', ')})'}'
            '${index == type.values.length - 1 ? ';' : ','}',
          );
      }
      if (type.properties.isNotEmpty) {
        buffer
          ..writeln()
          ..writeln(
            '  const ${type.name}(${type.properties.keys.map((key) => 'this.$key').join(', ')});',
          );
        for (final entry in type.properties.entries) {
          buffer
            ..writeln('  /// Serverpod enum property `${entry.key}`.')
            ..writeln('  final ${entry.value} ${entry.key};');
        }
      }
      buffer
        ..writeln('}')
        ..writeln();
    }
    return BeakEmitters.format(buffer.toString());
  }

  /// The part `beak generate` writes next to a `@CommandInput` class.
  static String emitInputPart(
    BeakGeneratedInput input,
    List<BeakGeneratedModel> models, {
    BeakProjectLabels labels = BeakProjectLabels.none,
    required String package,
  }) {
    final schema = input.schema;
    return BeakSchemaEmitter.emitPartWith(
      header: _partHeader(schema, package),
      schema: schema,
      all: [for (final model in models) model.schema],
      labels: labels,
      writeModel: (buffer, names) => _writeInputModel(buffer, schema, names),
    );
  }

  static void _writeInputModel(
    StringBuffer buffer,
    BeakSchemaIr schema,
    BeakSchemaLabels names,
  ) {
    buffer
      ..writeln('/// The ${schema.className} command input.')
      ..writeln('final class ${schema.modelClass} extends BeakModel {')
      ..writeln('  /// Creates the input model.')
      ..writeln('  const ${schema.modelClass}();')
      ..writeln()
      ..writeln('  /// Typed field references of this input.')
      ..writeln(
        '  static const ${schema.className}Fields fields = ${schema.className}Fields();',
      );
    for (final field in BeakSchemaEmitter.fieldNamesOf(schema)) {
      if (BeakReservedNames.model.contains(field)) continue;
      buffer
        ..writeln('  /// Typed reference to [$field].')
        ..writeln('  static final $field = fields.$field;');
    }
    buffer
      ..writeln()
      ..writeln('  @override')
      ..writeln("  String get table => '${schema.table}';")
      ..writeln()
      ..writeln('  @override')
      ..writeln(
        "  String get displayColumnKey => '${schema.displayColumnKey}';",
      );
    BeakSchemaEmitter.writeTranslationDisplay(buffer, schema);
    buffer
      ..writeln()
      ..writeln('  @override')
      ..writeln(
        '  List<BeakColumn> get columns => ${schema.columnsClass}.values;',
      )
      ..writeln()
      ..writeln('  @override')
      ..writeln(
        '  BeakPermissions get permissions => const BeakPermissions.allowAll();',
      );
    if (schema.relations.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('  @override')
        ..writeln(
          '  List<BeakModel> get relatedModels => const [${schema.relations.map((r) => '${r.relatedSchema}Model()').toSet().join(', ')}];',
        )
        ..writeln()
        ..writeln('  @override')
        ..writeln('  List<BeakRelationship> get relationships => const [');
      for (final relation in schema.relations) {
        buffer.writeln('    ${schema.relationsClass}.${relation.fieldName},');
      }
      buffer.writeln('  ];');
    }
    BeakSchemaEmitter.writeModelLabels(buffer, names);
    buffer
      ..writeln()
      ..writeln('  @override')
      ..writeln(
        '  List<Enum> get formSlots => ${BeakSchemaEmitter.slotEnumOf(schema)}.values;',
      )
      ..writeln('}')
      ..writeln();
    BeakSchemaEmitter.writeFormSlots(buffer, schema);
  }

  /// The write-binding enum, in its own library so generated models can import
  /// it without a cycle through the barrel.
  static String emitWrites(String prefix, List<String> writes) {
    final buffer = StringBuffer()
      ..writeln(beakGeneratedHeader)
      ..writeln()
      ..writeln('/// How the server persists each kind of write.')
      ..writeln('enum ${prefix}Write {')
      ..writeln('  ${writes.join(', ')},')
      ..writeln('}');
    return BeakEmitters.format(buffer.toString());
  }

  /// `lib/src/generated/models.dart`: every definition library, the enums,
  /// the write enum, the model list and the registry.
  static String emitModels({
    required String prefix,
    required String package,
    required List<BeakGeneratedModel> models,
    required List<BeakGeneratedEnum> enums,
    required List<String> writes,
    required List<BeakGeneratedInput> inputs,
  }) {
    final camel = lowerFirst(prefix);
    final relative = [
      for (final schema in [
        for (final model in models) model.schema,
        for (final input in inputs) input.schema,
      ])
        'package:$package/${schema.libraryPath}',
    ]..sort();
    final buffer = StringBuffer()
      ..writeln(beakGeneratedHeader)
      ..writeln()
      ..writeln(
        '/// The admin models, generated from the definition classes and the '
        'Serverpod models.',
      )
      ..writeln('library;')
      ..writeln()
      ..writeln("import 'package:beak_core/beak_core.dart';")
      ..writeln();
    for (final library in relative) {
      buffer.writeln("import '$library';");
    }
    buffer.writeln();
    for (final library in relative) {
      buffer.writeln("export '$library';");
    }
    if (enums.isNotEmpty) buffer.writeln("export 'enums.dart';");
    if (writes.isNotEmpty) buffer.writeln("export 'writes.dart';");
    buffer
      ..writeln()
      ..writeln(
        '/// Every exposed model and command input, in definition order.',
      )
      ..writeln('const List<BeakModel> ${camel}Models = [');
    for (final model in models) {
      buffer.writeln('  ${model.schema.modelClass}(),');
    }
    for (final input in inputs) {
      buffer.writeln('  ${input.schema.modelClass}(),');
    }
    buffer
      ..writeln('];')
      ..writeln()
      ..writeln('/// The registry of [${camel}Models].')
      ..writeln('BeakModelRegistry create${prefix}Registry() =>')
      ..writeln('    BeakModelRegistry.of(${camel}Models);');
    return BeakEmitters.format(buffer.toString());
  }

  static void _writeGeneratedModel(
    StringBuffer buffer,
    BeakGeneratedModel modelToEmit,
    List<BeakSchemaIr> all,
    BeakSchemaLabels names,
  ) {
    final schema = modelToEmit.schema;
    final capabilities = modelToEmit.capabilities
        .map((operation) => 'BeakOperation.$operation')
        .join(', ');
    final admission = modelToEmit.admission;
    BeakSchemaEmitter.writeDoc(
      buffer,
      schema.docComment ?? 'The ${schema.table} resource.',
    );
    buffer
      ..writeln('final class ${schema.modelClass} extends BeakModel {')
      ..writeln('  /// Creates the ${schema.table} model.')
      ..writeln('  const ${schema.modelClass}();')
      ..writeln()
      ..writeln(
        '  /// Typed field and relation references, including reserved names.',
      )
      ..writeln(
        '  static const ${schema.className}Fields fields = ${schema.className}Fields();',
      );
    for (final field in BeakSchemaEmitter.fieldNamesOf(schema)) {
      if (BeakReservedNames.model.contains(field)) continue;
      buffer
        ..writeln('  /// Typed reference to [$field] in this model.')
        ..writeln('  static final $field = fields.$field;');
    }
    buffer
      ..writeln()
      ..writeln('  @override')
      ..writeln("  String get table => '${schema.table}';")
      ..writeln()
      ..writeln('  @override')
      ..writeln(
        "  String get displayColumnKey => '${schema.displayColumnKey}';",
      );
    BeakSchemaEmitter.writeTranslationDisplay(buffer, schema);
    buffer
      ..writeln()
      ..writeln('  @override')
      ..writeln(
        '  List<BeakColumn> get columns => ${schema.columnsClass}.values;',
      )
      ..writeln()
      ..writeln('  @override')
      ..writeln(
        '  Set<BeakOperation> get capabilities => const {$capabilities};',
      )
      ..writeln()
      ..writeln('  @override')
      ..writeln(
        schema.hasPermissions
            ? '  BeakPermissions get permissions => ${schema.className}.permissions;'
            : '  BeakPermissions get permissions => ${_permissionsSource(modelToEmit.permissions)};',
      )
      ..writeln()
      ..writeln('  @override')
      ..writeln(
        '  BeakAdmission get admission => ${_admissionSource(admission, schema)};',
      );
    if (schema.hasBehavior) {
      buffer
        ..writeln()
        ..writeln('  @override')
        ..writeln(
          '  BeakModelBehavior get behavior => ${schema.className}.behavior;',
        );
    }
    if (schema.hasValidationRules) {
      buffer
        ..writeln()
        ..writeln('  @override')
        ..writeln(
          '  List<BeakRecordRule> get validationRules => ${schema.className}.validationRules;',
        );
    }
    if (schema.relations.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('  @override')
        ..writeln(
          '  List<BeakModel> get relatedModels => const [${schema.relations.map((r) => '${r.relatedSchema}Model()').toSet().join(', ')}];',
        );
    }
    final inverses = BeakSchemaEmitter.emittedInverses(schema, all);
    if (schema.relations.isNotEmpty || inverses.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('  @override')
        ..writeln('  List<BeakRelationship> get relationships => const [');
      for (final relation in schema.relations) {
        buffer.writeln('    ${schema.relationsClass}.${relation.fieldName},');
      }
      for (final (owner, relation) in inverses) {
        buffer.writeln(
          '    ${schema.relationsClass}.${BeakSchemaEmitter.inverseNameOf(owner, relation)},',
        );
      }
      buffer.writeln('  ];');
    }
    if (schema.softDeletes) {
      buffer
        ..writeln()
        ..writeln('  @override')
        ..writeln('  bool get softDeletes => true;');
    }
    BeakSchemaEmitter.writeTimestampKeyOverrides(buffer, schema);
    BeakSchemaEmitter.writeModelLabels(buffer, names);
    buffer
      ..writeln()
      ..writeln('  @override')
      ..writeln(
        '  List<Enum> get formSlots => ${BeakSchemaEmitter.slotEnumOf(schema)}.values;',
      )
      ..writeln('}')
      ..writeln();
    BeakSchemaEmitter.writeFormSlots(buffer, schema);
  }

  static String _permissionsSource(BeakPermissionsIr permissions) {
    String? access(List<String>? roles) =>
        roles == null ? null : _accessSource(roles);
    final read = _accessSource(permissions.read);
    final write = _accessSource(permissions.write);
    final create = access(permissions.create);
    final update = access(permissions.update);
    final delete = access(permissions.delete);
    return 'BeakPermissions(read: $read, write: $write'
        '${create == null ? '' : ', create: $create'}'
        '${update == null ? '' : ', update: $update'}'
        '${delete == null ? '' : ', delete: $delete'})';
  }

  static String _accessSource(List<String> roles) => roles.isEmpty
      ? 'null'
      : roles.length == 1
      ? 'BeakAccess.role(${dartString(roles.single)})'
      : 'BeakAccess.all([${roles.map((role) => 'BeakAccess.role(${dartString(role)})').join(', ')}])';

  static String _admissionSource(
    BeakAdmissionIr admission,
    BeakSchemaIr schema,
  ) {
    String column(String field) => '${schema.columnsClass}.$field';
    return 'BeakAdmission('
        '${admission.writable.isEmpty ? '' : 'writable: [${admission.writable.map(column).join(', ')}], '}'
        '${admission.hidden.isEmpty ? '' : 'hidden: [${admission.hidden.map(column).join(', ')}], '}'
        '${admission.restoreKey.isEmpty ? '' : 'restoreKey: [${admission.restoreKey.map(column).join(', ')}], '}'
        '${admission.writeValue == null ? '' : 'write: ${admission.writeValue}, '}'
        '${admission.translationOwner == null ? '' : 'translation: BeakTranslationSpec(owner: ${schema.columnsClass}.${admission.translationOwner}, locale: ${schema.columnsClass}.${admission.translationLocale}), '}'
        '${admission.reason == null ? '' : 'reason: ${dartString(admission.reason!)}'})';
  }
}
