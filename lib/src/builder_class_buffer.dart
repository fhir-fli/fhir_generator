// ignore_for_file: lines_longer_than_80_chars, missing_whitespace_between_adjacent_strings

import 'package:fhir_generator/fhir_generator.dart';

(StringBuffer, List<Field>) generateBuilderClassBuffer(
  Map<String, WritableClass> classes,
  StringBuffer fhirFieldMapBuffer,
  FhirVersionConfig config,
) {
  final fhirVersion = config.packageName;
  final utils = '${fhirVersion}_mapping'; // Utils package for builders
  final buffer =
      StringBuffer()
        ..writeln('// GENERATED CODE - DO NOT EDIT BY HAND.')
        ..writeln('//')
        ..writeln(
          '// FHIR resource Builder mirror emitted by fhir_generator '
          '(builder_class_buffer.dart).',
        )
        ..writeln(
          '// Regenerate via fhir_generator/generate.sh; do not edit the '
          'output directly.',
        )
        ..writeln()
        ..writeln("import 'dart:convert';");
  final show = <String>[];
  if (classes.values.first.isResource) {
    show.addAll(<String>[
      'fhirJsonDecode',
      'singleChoice',
      'yamlMapToJson',
      'yamlToJson',
      '${config.version.toUpperCase()}ResourceType',
      ...classes.values.map((e) => e.dartName),
    ]);
  } else {
    show.addAll(<String>[
      'fhirJsonDecode',
      'singleChoice',
      'yamlMapToJson',
      'yamlToJson',
      ...classes.values.map((e) => e.dartName),
    ]);
  }
  show.sort((a, b) => a.compareTo(b));
  buffer
    ..writeln(
      "import 'package:fhir_${config.version}/fhir_${config.version}.dart' show ${show.join(', ')};",
    )
    ..writeln(
      "import 'package:$utils/$utils.dart';",
    ) // Use utils instead of fhir
    ..writeln("import 'package:yaml/yaml.dart';");

  final polymorphicFields = <Field>[];
  for (final writableClass in classes.values) {
    _writeBuilderClassHeader(buffer, writableClass, fhirFieldMapBuffer, config);
    polymorphicFields.addAll(
      _writeBuilderConstructor(buffer, writableClass, config),
    );
    _writeBuilderEmptyConstructor(buffer, writableClass);
    _writeBuilderFromJson(buffer, writableClass);
    _writeBuilderFromYamlFactory(buffer, writableClass);
    _writeBuilderFromJsonStringFactory(buffer, writableClass);
    _writeBuilderFields(buffer, writableClass, fhirFieldMapBuffer);
    _writeBuilderToJson(buffer, writableClass);
    _writeBuilderClassFooter(buffer, writableClass);
  }

  return (buffer, polymorphicFields);
}

// Helper function to convert a type name to its Builder equivalent
String _toBuilderType(String typeName) {
  if (typeName.endsWith('Builder')) return typeName;
  return '${typeName}Builder';
}

// Helper function to convert a field type to its Builder equivalent
String _fieldToBuilderType(String fieldType) {
  // Handle lists like List<SomeType>
  if (fieldType.startsWith('List<') && fieldType.endsWith('>')) {
    final innerType = fieldType.substring(5, fieldType.length - 1);
    return 'List<${_toBuilderType(innerType)}>';
  }
  return _toBuilderType(fieldType);
}

void _writeBuilderClassHeader(
  StringBuffer buffer,
  WritableClass writableClass,
  StringBuffer fhirFieldMapBuffer,
  FhirVersionConfig config,
) {
  final builderName = '${writableClass.dartName}Builder';
  final formattedComment = formatComment(writableClass.comment);
  buffer.writeln('/// [$builderName]\n$formattedComment');

  // Convert extends clause to use Builder types
  final extendsClause = writableClass
      .extendsClause(config)
      .replaceAll('extends ', 'extends ')
      .replaceAllMapped(
        RegExp(r'\b([A-Z][a-zA-Z0-9_]*)\b'),
        (match) => '${match[1]}Builder',
      );

  buffer.writeln('class $builderName $extendsClause {');

  // Add to the fhirFieldMapBuffer
  fhirFieldMapBuffer.writeln("'$builderName': <String, FhirField>{");
}

List<Field> _writeBuilderConstructor(
  StringBuffer buffer,
  WritableClass writableClass,
  FhirVersionConfig config,
) {
  final builderName = '${writableClass.dartName}Builder';

  buffer
    ..writeln('/// Primary constructor for ')
    ..writeln('/// [$builderName]')
    ..writeln('\n  $builderName({'); // No const keyword

  final polymorphicFields = <Field>[];

  // Add regular fields and collect polymorphic fields
  for (final field in writableClass.fields) {
    if (field.fhirName != writableClass.dartName) {
      final fieldName =
          field.isPolymorphic
              ? '${field.dartName.split('X').first}X'
              : field.dartName;

      if (field.isPolymorphic) {
        // For polymorphic fields in builders, always optional (no required)
        // Don't use 'this.fieldName' since we'll handle them in initializer
        final fieldType = _toBuilderType(field.dartName.capitalize);
        buffer.writeln(
          '    ${field.isSuper ? 'super.' : "$fieldType? "}$fieldName,',
        );

        // Add specific polymorphic type parameters (constructor arguments only)
        final baseFieldName = field.dartName.split('X').first;
        for (final type in field.polymorphicTypes) {
          final specificFieldName = '$baseFieldName${type.capitalize}';
          final dartType = _toBuilderType(type.fhirToDartTypes.capitalize);
          buffer.writeln('    $dartType? $specificFieldName,');
        }

        polymorphicFields.add(field);
      } else {
        // Remove 'required' since all fields are optional in builders
        buffer.writeln('    ${field.isSuper ? 'super' : 'this'}.$fieldName,');
      }
    }
  }

  // Add FhirBase-specific fields
  buffer
    ..writelnIf(
      condition:
          !writableClass.isDomainResource &&
          !writableClass.isCanonicalResource &&
          !writableClass.isMetadataResource &&
          !writableClass.isResource,
      content: '    super.disallowExtensions,',
    )
    ..writelnIf(
      condition: !writableClass.isResource && !writableClass.isBackboneElement,
      content: 'super.objectPath = ',
    )
    ..writelnIf(
      condition: !writableClass.isResource && !writableClass.isBackboneElement,
      content: "'$builderName',",
    );

  // Close constructor with initialization logic
  if (polymorphicFields.isNotEmpty) {
    buffer.writeln('  }) ');
    var firstTime = true;

    // Add initialization logic for each polymorphic field (all are optional in builders)
    for (var i = 0; i < polymorphicFields.length; i++) {
      final field = polymorphicFields[i];
      if (firstTime) {
        buffer.write(' : ');
        firstTime = false;
      }
      final baseFieldName = field.dartName.split('X').first;
      final fieldName = '${baseFieldName}X';

      // formats.html#choice: one value per choice element; singleChoice
      // throws when more than one of the shortcuts is given.
      buffer.write(
        "        $fieldName = singleChoice<${field.dartName.capitalize}Builder>("
        "'$builderName.$baseFieldName[x]', [$fieldName",
      );
      for (final type in field.polymorphicTypes) {
        buffer.write(', $baseFieldName${type.capitalize}');
      }
      buffer.write('])');

      // Add comma if not the last field, or if we need to call super
      if (i < polymorphicFields.length - 1 ||
          writableClass.isResource ||
          writableClass.isBackboneElement) {
        buffer.writeln(',');
      } else {
        buffer.writeln();
      }
    }

    // Handle super constructor calls
    if (writableClass.isResource) {
      if (firstTime) {
        buffer.write(' : ');
      }
      buffer
        ..writeln('        super(')
        ..writeln("          objectPath: '${writableClass.classPath}',")
        ..writeln(
          '          resourceType: ${config.version.toUpperCase()}ResourceType.${writableClass.dartName},',
        )
        ..writeln('        );');
    } else if (writableClass.isBackboneElement) {
      if (firstTime) {
        buffer.write(' : ');
      }
      buffer
        ..writeln('        super(')
        ..writeln("          objectPath: '${writableClass.classPath}',")
        ..writeln('        );');
    } else {
      buffer.writeln(';');
    }
  } else {
    // No polymorphic fields, use original logic
    if (writableClass.isResource) {
      buffer
        ..writeln('  }) : super(')
        ..writeln("        objectPath: '${writableClass.classPath}',")
        ..writeln(
          '        resourceType: ${config.version.toUpperCase()}ResourceType.${writableClass.dartName},',
        )
        ..writeln('      );\n');
    } else if (writableClass.isBackboneElement) {
      buffer
        ..writeln('  }) : super(')
        ..writeln("        objectPath: '${writableClass.classPath}',")
        ..writeln('      );\n');
    } else {
      buffer.writeln('  });\n');
    }
  }

  if (polymorphicFields.isEmpty) {
    buffer.writeln();
  }

  return polymorphicFields;
}

void _writeBuilderEmptyConstructor(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final className = '${writableClass.dartName}Builder';

  buffer
    ..writeln('/// An empty constructor for partial usage.')
    ..writeln('/// For Builder classes, no fields are required');
  final requiredBuffer = StringBuffer();
  // For each field, if it's required, assign some placeholder value
  for (final field in writableClass.fields) {
    if (field.isRequired) {
      // Figure out an appropriate placeholder
      final placeholderValue = _placeholderForField(field, writableClass);
      final paramName =
          field.isPolymorphic
              ? '${field.dartName.split('X').first}X'
              : field.dartName;

      requiredBuffer.writeln('  $paramName: $placeholderValue,');
    }
  }

  if (requiredBuffer.isEmpty) {
    buffer.writeln('factory $className.empty() => $className();\n');
  } else {
    buffer
      ..writeln('factory $className.empty() => $className(')
      ..write(requiredBuffer.toString())
      ..writeln(');\n');
  }
}

String _placeholderForField(Field field, WritableClass writableClass) {
  // 1) If it's a list, return an empty list
  if (field.isList) {
    // e.g. List<SomeType>.
    // We'll remove any '?' from the type in case generator uses "SomeType?"
    final rawType = field.dartType.replaceAll('?', '');
    if (writableClass.dartName == 'ImplementationGuideManifest' &&
        rawType == 'ImplementationGuideResource') {
      return '<ImplementationGuideResource1Builder>[]';
    }
    return '<${rawType}Builder>[]';
  }

  // 2) If it's an enum, pick the first enumerated value
  if (field.isEnum) {
    // e.g. MyEnum.values.first
    return '${field.dartType}Builder.values.first';
  }

  // 3) If it's a known FHIR primitive like `FhirString` or `FhirUri`:
  //    provide some minimal initializer, e.g. FhirString(''), FhirUri(''), etc.
  //    If it's just `String`, you might do "''".
  if (field.isPrimitiveType) {
    // If it's `String`, just return "''"
    if (field.dartType == 'String') {
      return "''";
    }
    // For other FHIR primitives like FhirDateTime, FhirUri, Code, etc.
    // pick a minimal default
    return '${field.dartType}Builder.empty()';
  }

  // 4) If it’s a complex type (e.g. CodeableConcept, Patient, Period, etc.)
  //    you might call that type’s `.empty()` constructor *if it exists*
  //    or just instantiate it with minimal constructor.
  //    But you only can do this if you also generate `.empty()` for *every* class.
  //    Otherwise, provide something minimal.
  //
  //    For instance:
  return '${field.dartType}Builder.empty()';
}

void _writeBuilderFromJson(StringBuffer buffer, WritableClass writableClass) {
  final builderName = '${writableClass.dartName}Builder';

  buffer
    ..writeln(
      '/// Factory constructor that accepts [Map<String, dynamic>] as an argument',
    )
    ..writeln('factory $builderName.fromJson(')
    ..writeln('    Map<String, dynamic> json,) {')
    ..writeln(
      writableClass.isResource || writableClass.isBackboneElement
          ? '  const objectPath = '
          : '  final objectPath = ',
    )
    ..writeln(
      writableClass.isResource || writableClass.isBackboneElement
          ? "'${writableClass.classPath}';"
          : "    json['resourceType'] as String? ?? '${writableClass.dartName}';",
    )
    ..writeln('  return $builderName(');

  for (final field in writableClass.fields) {
    // Convert field type to Builder type
    var fieldType = _fieldToBuilderType(field.dartType);

    // Handle special cases
    if (fieldType == 'ImplementationGuideResourceBuilder' &&
        builderName == 'ImplementationGuideManifestBuilder') {
      fieldType = 'ImplementationGuideResource1Builder';
    }
    if (fieldType == 'ImplementationGuidePageBuilder' &&
        builderName == 'ImplementationGuideManifestBuilder') {
      fieldType = 'ImplementationGuidePage1Builder';
    }

    // Resolve field and JSON key names
    final fieldName =
        field.isPolymorphic
            ? '${field.dartName.split('X').first}X'
            : field.dartName;
    final jsonFieldName =
        fieldName.endsWith('_')
            ? fieldName.substring(0, fieldName.length - 1)
            : fieldName;

    if (field.isPolymorphic) {
      _writeBuilderPolymorphicField(buffer, field, fieldName);
    } else if (field.isPrimitiveType || field.isEnum) {
      _writeBuilderPrimitiveField(
        buffer,
        field,
        fieldType,
        fieldName,
        jsonFieldName,
        writableClass.isCanonicalResource,
      );
    } else if (field.isList) {
      _writeBuilderListField(
        buffer,
        field,
        fieldType,
        fieldName,
        jsonFieldName,
      );
    } else {
      _writeBuilderComplexField(
        buffer,
        field,
        fieldType,
        fieldName,
        jsonFieldName,
      );
    }
  }

  buffer
    ..writeln('  );')
    ..writeln('}');
}

void _writeBuilderPrimitiveField(
  StringBuffer buffer,
  Field field,
  String fieldType,
  String fieldName,
  String jsonFieldName,
  bool isCanonicalResource,
) {
  // All fields are optional in builders
  if (field.isList) {
    buffer.writeln(
      '    $fieldName: JsonParser.parsePrimitiveList<$fieldType>('
      "json, '$jsonFieldName', "
      '$fieldType.fromJson,'
      "'\$objectPath.$jsonFieldName',),",
    );
  } else {
    buffer.writeln(
      '    $fieldName: JsonParser.parsePrimitive<$fieldType>('
      "json, '$jsonFieldName', "
      '$fieldType.fromJson,'
      "'\$objectPath.$jsonFieldName',),",
    );
  }
}

void _writeBuilderListField(
  StringBuffer buffer,
  Field field,
  String fieldType,
  String fieldName,
  String jsonFieldName,
) {
  buffer.writeln(
    "$fieldName: (json['$jsonFieldName'] as List<dynamic>?)?"
    '.map<$fieldType>((v) => $fieldType.fromJson('
    '{...v as Map<String, dynamic>,'
    "'objectPath': '\$objectPath.$jsonFieldName',},),"
    ').toList(),',
  );
}

void _writeBuilderPolymorphicField(
  StringBuffer buffer,
  Field field,
  String fieldName,
) {
  // Convert the parent type to Builder type
  final parentBuilderType = _toBuilderType(field.dartName.capitalize);

  buffer
    ..writeln(
      '    $fieldName: JsonParser.parsePolymorphic<$parentBuilderType>(',
    )
    ..writeln('      json, {');

  for (final type in field.polymorphicTypes) {
    // Convert each polymorphic type to Builder type
    final typeBuilderName = _toBuilderType(type.capitalize.fhirToDartTypes);
    final jsonKey = '${fieldName.split('X').first}${type.capitalize}';
    buffer.writeln(
      "        '$jsonKey': $typeBuilderName.fromJson,",
    );
  }

  buffer.writeln('      },objectPath,),'); // No required marker
}

void _writeBuilderComplexField(
  StringBuffer buffer,
  Field field,
  String fieldType,
  String fieldName,
  String jsonFieldName,
) {
  buffer.writeln(
    '    $fieldName: JsonParser.parseObject<$fieldType>('
    "json, '$jsonFieldName', "
    '$fieldType.fromJson,'
    "'\$objectPath.$jsonFieldName',"
    '),', // No required marker
  );
}

void _writeBuilderFromYamlFactory(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final builderName = '${writableClass.dartName}Builder';

  buffer.writeln('''
  /// Deserialize [$builderName] 
  /// from a [String] or [YamlMap] object
  factory $builderName.fromYaml(dynamic yaml,) {
    if (yaml is String) {
      return $builderName.fromJson(
        yamlToJson(yaml),
      );
    } else if (yaml is YamlMap) {
      return $builderName.fromJson(
        yamlMapToJson(yaml),
      );
    } else {
      throw ArgumentError(
        '$builderName ''cannot be constructed from the provided input. '
        'It must be a YAML string or YAML map.',
      );
    }
  }
  ''');
}

void _writeBuilderFromJsonStringFactory(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final builderName = '${writableClass.dartName}Builder';

  buffer.writeln('''
  /// Factory constructor for 
  /// [$builderName] 
  /// that takes in a [String]
  /// Convenience method to avoid the json Encoding/Decoding normally required
  /// to get data from a [String]
  factory $builderName.fromJsonString(String source,) {
    final dynamic json = fhirJsonDecode(source);
    if (json is Map<String, dynamic>) {
      return $builderName.fromJson(json);
    } else {
      throw FormatException('FormatException: You passed \$json '
          'This does not properly decode to a Map<String, dynamic>.');
    }
  }
  ''');
}

void _writeBuilderFields(
  StringBuffer buffer,
  WritableClass writableClass,
  StringBuffer fhirFieldMapBuffer,
) {
  final className = writableClass.className;
  final builderName = '${writableClass.dartName}Builder';

  // fhirType getter
  if (writableClass.isResource) {
    buffer
      ..writeln('@override')
      ..writeln("String get fhirType => '$className';\n");
  } else if (className == 'Quantity') {
    buffer
      ..writeln('@override')
      ..writeln("String get fhirType => 'Quantity';\n");
  } else {
    buffer
      ..writeln('@override')
      ..writeln("String get fhirType => '$className';\n");
  }

  for (final field in writableClass.fields) {
    // Add field details to fhirFieldMapBuffer
    final isList = field.isList;
    final fieldType =
        field.isEnum
            ? 'FhirCodeEnumBuilder'
            : _fieldToBuilderType(field.dartType);
    final fieldName =
        field.isPolymorphic
            ? '${field.dartName.split('X').first}X'
            : field.dartName;

    if (!field.isPolymorphic) {
      fhirFieldMapBuffer.writeln(
        "'${field.fhirName}': const FhirField($isList, '$fieldType'),",
      );
    } else {
      fhirFieldMapBuffer.writeln(
        "'${field.dartName.split('X').first}': const FhirField($isList, 'X'),",
      );
      for (final type in field.polymorphicTypes) {
        fhirFieldMapBuffer.writeln(
          "'${field.dartName.split('X').first}${type.capitalize}': const FhirField($isList, '${type.capitalize}'),",
        );
      }
    }

    // Handle fields that are not super fields
    if (!field.isSuper) {
      var thisType =
          field.isPolymorphic
              ? _toBuilderType(field.dartName.capitalize)
              : _fieldToBuilderType(field.dartType);

      if (thisType == 'ImplementationGuideResourceBuilder' &&
          builderName == 'ImplementationGuideManifestBuilder') {
        thisType = 'ImplementationGuideResource1Builder';
      }
      if (thisType == 'ImplementationGuidePageBuilder' &&
          builderName == 'ImplementationGuideManifestBuilder') {
        thisType = 'ImplementationGuidePage1Builder';
      }

      // All fields are nullable in builders
      final fieldDeclaration = field.isList ? 'List<$thisType>?' : '$thisType?';

      // Format field comment
      final formattedComment = formatComment(field.comment);

      buffer
        ..writeln('/// [$fieldName] \n$formattedComment')
        ..writeln('  $fieldDeclaration $fieldName;'); // No 'final' keyword
    }

    // Generate polymorphic getters
    if (field.isPolymorphic) {
      for (final type in field.polymorphicTypes) {
        final getterName =
            '${field.dartName.split('X').first}${type.capitalize}';
        // Update return type to Builder type
        final builderReturnType = _toBuilderType(
          type.fhirToDartTypes.capitalize,
        );
        buffer
          ..writeln(
            '/// Getter for [$getterName] as a $builderReturnType'
            '',
          )
          ..writeln('$builderReturnType? get $getterName => ')
          ..write('$fieldName?.isAs<$builderReturnType>();');
      }
    }
  }

  // Close the class definition in fhirFieldMapBuffer
  fhirFieldMapBuffer.writeln('},');
}

void _writeBuilderToJson(StringBuffer buffer, WritableClass writableClass) {
  buffer
    ..writeln('/// Converts a [${writableClass.dartName}Builder]')
    ..writeln('/// to [${writableClass.dartName}]')
    ..writeln('@override')
    ..writeln(
      '${writableClass.dartName} build() => ${writableClass.dartName}.fromJson(toJson());',
    )
    ..writeln('/// Converts a [${writableClass.dartName}Builder] ')
    ..writeln('/// to a [Map<String, dynamic>]')
    ..writeln('@override')
    ..writeln('Map<String, dynamic> toJson() {')
    ..writeln('  final json = <String, dynamic>{};')
    // Add a reusable helper function for field addition
    ..writeln('  void addField(String key, dynamic field) {')
    ..writeln(
      '    if (!(field is FhirBaseBuilder? || field is List<FhirBaseBuilder>?)) {',
    )
    ..writeln(
      "      throw ArgumentError('\"field\" must be a FhirBaseBuilder type');",
    )
    ..writeln('    }')
    ..writeln('    if (field == null) return;')
    ..writeln('    if (field is PrimitiveTypeBuilder) {')
    ..writeln("      json[key] = field.toJson()['value'];")
    ..writeln("      if (field.toJson()['_value'] != null) {")
    ..writeln(r"        json['_$key'] = field.toJson()['_value'];")
    ..writeln('      }')
    ..writeln('    } else if (field is List<FhirBaseBuilder>) {')
    ..writeln('      if (field.isEmpty) return;')
    ..writeln('      if (field.first is PrimitiveTypeBuilder) {')
    ..writeln(
      '        final fieldJson = field.map((e) => e.toJson()).toList();',
    )
    ..writeln("        json[key] = fieldJson.map((e) => e['value']).toList();")
    ..writeln("        if (fieldJson.any((e) => e['_value'] != null)) {")
    ..writeln(
      r"          json['_$key'] = fieldJson.map((e) => e['_value']).toList();",
    )
    ..writeln('        }')
    ..writeln('      } else {')
    ..writeln('        json[key] = field.map((e) => e.toJson()).toList();')
    ..writeln('      }')
    ..writeln('    } else if (field is FhirBaseBuilder) {')
    ..writeln('      json[key] = field.toJson();')
    ..writeln('    }')
    ..writeln('  }');

  // Add resourceType if the class represents a FHIR resource
  if (writableClass.isResource) {
    buffer.writeln("  json['resourceType'] = resourceType.toJson();");
  }

  // Process each field in the class
  for (final field in writableClass.fields) {
    final fieldName =
        field.isPolymorphic
            ? '${field.dartName.split('X').first}X'
            : field.dartName;
    final jsonFieldName =
        fieldName.endsWith('_')
            ? fieldName.substring(0, fieldName.length - 1)
            : fieldName;

    if (field.isPolymorphic) {
      // All fields are optional in builders
      buffer.writeln('''
        if ($fieldName != null) {
          final fhirType = $fieldName!.fhirType;
          addField('${jsonFieldName.split('X').first}\${fhirType.capitalizeFirstLetter()}', $fieldName);
        }
      ''');
    } else {
      // Use the helper function to add fields
      buffer.writeln("addField('$jsonFieldName', $fieldName);");
    }
  }

  buffer
    ..writeln('  return json;')
    ..writeln('}');
}

void _writeBuilderClassFooter(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final builderName = '${writableClass.dartName}Builder';

  _writeBuilderChildren(buffer, writableClass);
  _writeBuilderGetChildrenByName(buffer, writableClass);
  _writeBuilderGetChildByName(buffer, writableClass);
  _writeBuilderSetChildByName(buffer, writableClass);
  _writeBuilderTypeByElement(buffer, writableClass);
  _writeBuilderCreateProperty(buffer, writableClass);
  // _writeBuilderClearFunction(buffer, writableClass);

  buffer
    ..writeln('@override')
    ..writeln('$builderName clone() => throw UnimplementedError();');

  _writeBuilderCopyFunction(buffer, writableClass);
  _writeBuilderEqualsDeep(buffer, writableClass);

  buffer.writeln('}\n');
}

void _writeBuilderCopyFunction(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final builderName = '${writableClass.dartName}Builder';

  // Get polymorphic fields for this class
  final polymorphicFields =
      writableClass.fields.where((f) => f.isPolymorphic).toList();

  buffer
    ..writeln('@override')
    ..writeln('$builderName copyWith({');

  // Add each field as an optional parameter
  for (final field in writableClass.fields) {
    final fieldName =
        field.isPolymorphic
            ? '${field.dartName.split('X').first}X'
            : field.dartName;
    var fieldType =
        field.isPolymorphic
            ? _toBuilderType(field.dartName.capitalize)
            : _fieldToBuilderType(field.dartType);

    if (fieldType == 'ImplementationGuideResourceBuilder' &&
        builderName == 'ImplementationGuideManifestBuilder') {
      fieldType = 'ImplementationGuideResource1Builder';
    }
    if (fieldType == 'ImplementationGuidePageBuilder' &&
        builderName == 'ImplementationGuideManifestBuilder') {
      fieldType = 'ImplementationGuidePage1Builder';
    }

    final fieldDeclaration = field.isList ? 'List<$fieldType>?' : '$fieldType?';
    buffer.writeln('    $fieldDeclaration $fieldName,');
  }

  // Add specific polymorphic type parameters for copyWith
  for (final field in polymorphicFields) {
    final baseFieldName = field.dartName.split('X').first;
    for (final type in field.polymorphicTypes) {
      final specificFieldName = '$baseFieldName${type.capitalize}';
      final dartType = _toBuilderType(type.fhirToDartTypes.capitalize);
      buffer.writeln('    $dartType? $specificFieldName,');
    }
  }

  // Add FhirBase-specific fields
  buffer
    ..writeln('    Map<String, dynamic>? userData,')
    ..writeln('    List<String>? formatCommentsPre,')
    ..writeln('    List<String>? formatCommentsPost,')
    ..writeln('    List<dynamic>? annotations,')
    ..writelnIf(
      condition: !writableClass.isResource,
      content: '    String? objectPath,',
    )
    ..writeln('  }) {')
    ..writelnIf(
      condition: !writableClass.isResource && !writableClass.isBackboneElement,
      content: 'final newObjectPath = objectPath ?? this.objectPath;',
    )
    ..writelnIf(
      condition: writableClass.isBackboneElement,
      content: 'final newObjectPath = this.objectPath;',
    )
    ..writelnIf(
      condition: writableClass.isResource,
      content: 'final newObjectPath = objectPath;',
    )
    // Create new builder with updated fields
    ..writeln('    final newResult = $builderName(');

  // Assign each field in the constructor, handling polymorphic field precedence
  for (final field in writableClass.fields) {
    final fieldName =
        field.isPolymorphic
            ? '${field.dartName.split('X').first}X'
            : field.dartName;

    if (field.isPolymorphic) {
      // Handle polymorphic field with precedence logic
      final baseFieldName = field.dartName.split('X').first;
      buffer.write(
        "      $fieldName: singleChoice<${field.dartName.capitalize}Builder>("
        "'$builderName.$baseFieldName[x]', [$fieldName",
      );
      for (final type in field.polymorphicTypes) {
        buffer.write(', $baseFieldName${type.capitalize}');
      }
      buffer.writeln(']) ?? this.$fieldName,');
    } else {
      // Handle regular fields
      if (!writableClass.isResource &&
          !writableClass.isBackboneElement &&
          field.dartName == 'element') {
        buffer
          ..writeln('element: (element ?? this.element)?.copyWith(')
          ..writeln('userData: userData ?? this.element?.userData,')
          ..writeln(
            'formatCommentsPre: formatCommentsPre ?? this.element?.formatCommentsPre,',
          )
          ..writeln(
            'formatCommentsPost: formatCommentsPost ?? this.element?.formatCommentsPost,',
          )
          ..writeln('annotations: annotations ?? this.element?.annotations,')
          ..writeln('),');
      } else {
        if (field.isList) {
          if (field.dartType == 'ResourceBuilder') {
            buffer.writeln('$fieldName: $fieldName ?? this.$fieldName,');
          } else {
            buffer.writeln(
              '$fieldName:'
              ' $fieldName ?? this.$fieldName,',
            );
          }
        } else {
          if (field.dartType == 'ResourceBuilder') {
            buffer.writeln('$fieldName: $fieldName ?? this.$fieldName,');
          } else {
            buffer.writeln(
              '$fieldName:'
              ' $fieldName ?? this.$fieldName,',
            );
          }
        }
      }
    }
  }

  buffer
    ..writeln('    )..objectPath = newObjectPath;')
    ..writeln('    // Copy user data and annotations')
    ..writeln('    if (userData != null) {')
    ..writeln('      newResult.userData = userData;')
    ..writeln('    }')
    ..writeln('    if (formatCommentsPre != null) {')
    ..writeln('      newResult.formatCommentsPre = formatCommentsPre;')
    ..writeln('    }')
    ..writeln('    if (formatCommentsPost != null) {')
    ..writeln('      newResult.formatCommentsPost = formatCommentsPost;')
    ..writeln('    }')
    ..writeln('    if (annotations != null) {')
    ..writeln('      newResult.annotations = annotations;')
    ..writeln('    }')
    ..writeln()
    ..writeln('    return newResult;')
    ..writeln('  }');
}

void _writeBuilderEqualsDeep(StringBuffer buffer, WritableClass writableClass) {
  final builderName = '${writableClass.dartName}Builder';

  buffer
    ..writeln('/// Performs a deep comparison between two instances.')
    ..writeln('@override')
    ..writeln('bool equalsDeep(FhirBaseBuilder? o) {')
    ..writeln('  if (o is! $builderName){ return false;}')
    ..writeln('  if (identical(this, o)) return true;')
    ..writeln('  if (runtimeType != o.runtimeType) return false;');

  // Compare all fields
  for (final field in writableClass.fields) {
    final fieldName =
        field.isPolymorphic
            ? '${field.dartName.split('X').first}X'
            : field.dartName;

    if (field.isList) {
      buffer.writeln(
        '  if (!listEquals<${_fieldToBuilderType(field.dartType)}>($fieldName, o.$fieldName,)) {return false;}',
      );
    } else if (field.isPolymorphic) {
      buffer.writeln(
        '  if (!equalsDeepWithNull($fieldName,o.$fieldName,)) {return false;}',
      );
    } else {
      buffer.writeln(
        '  if (!equalsDeepWithNull($fieldName,o.$fieldName,)) {return false;}',
      );
    }
  }

  buffer
    ..writeln('  return true;')
    ..writeln('}');
}

void _writeBuilderChildren(StringBuffer buffer, WritableClass writableClass) {
  buffer
    ..writeln('/// Lists the JSON keys for the object.')
    ..writeln('@override')
    ..writeln('List<String> listChildrenNames() {')
    ..writeln('  return [');
  for (final field in writableClass.fields) {
    buffer.writeln(
      field.isPolymorphic
          ? "    '${field.dartName.split('X').first}X',"
          : "    '${field.fhirName}',",
    );
  }
  buffer
    ..writeln('  ];')
    ..writeln('}');
}

void _writeBuilderGetChildrenByName(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  buffer
    ..writeln(
      '/// Retrieves all matching child fields by name. \n///Optionally validates the name.',
    )
    ..writeln('@override')
    ..writeln(
      'List<FhirBaseBuilder> getChildrenByName(String fieldName, [bool checkValid = false,]) {',
    )
    ..writeln('  final fields = <FhirBaseBuilder>[];')
    ..writeln('  switch (fieldName) {');

  for (final field in writableClass.fields) {
    if (field.isPolymorphic) {
      final fieldName = field.dartName.split('X').first;
      buffer
        ..writeln(
          "    case '$fieldName':",
        )
        ..writeln('        if (${fieldName}X != null) {')
        ..writeln('          fields.add(${fieldName}X!);')
        ..writeln('        }')
        ..writeln(
          "    case '${fieldName}X':",
        )
        ..writeln('        if (${fieldName}X != null) {')
        ..writeln('          fields.add(${fieldName}X!);')
        ..writeln('        }');
      for (final type in field.polymorphicTypes) {
        buffer
          ..writeln(
            "    case '$fieldName${type.capitalize}':",
          )
          ..writeln(
            '      if (${fieldName}X is ${_toBuilderType(type.fhirToDartTypes.capitalize)}) {',
          )
          ..writeln(
            '        fields.add(${fieldName}X!);',
          )
          ..writeln('      }');
      }
    } else {
      buffer.writeln("    case '${field.fhirName}':");
      if (field.isList) {
        buffer
          ..writeln('      if (${field.dartName} != null) {')
          ..writeln('        fields.addAll(${field.dartName}!);')
          ..writeln('      }');
      } else {
        buffer
          ..writeln('      if (${field.dartName} != null) {')
          ..writeln('        fields.add(${field.dartName}!);')
          ..writeln('      }');
      }
    }
  }

  buffer
    ..writeln('    default:')
    ..writeln('      if (checkValid) {')
    ..writeln(r"        throw ArgumentError('Invalid name: $fieldName');")
    ..writeln('      }')
    ..writeln('  }')
    ..writeln('  return fields;')
    ..writeln('}');
}

void _writeBuilderGetChildByName(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  buffer
    ..writeln('/// Retrieves a single field value by its name.')
    ..writeln('@override')
    ..writeln('FhirBaseBuilder? getChildByName(String name) {')
    ..writeln('  final values = getChildrenByName(name);')
    ..writeln('  if (values.length > 1) {')
    ..writeln(r"    throw StateError('Too many values for $name found');")
    ..writeln('  }')
    ..writeln('  return values.isNotEmpty ? values.first : null;')
    ..writeln('}');
}

void _writeBuilderSetChildByName(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final builderName = '${writableClass.dartName}Builder';

  buffer
    ..writeln('  @override')
    ..writeln('  void setChildByName(String childName, dynamic child) {')
    ..writeln('    // child must be null, or a (List of) FhirBaseBuilder(s).')
    ..writeln('    if (child == null) {')
    ..writeln('      return; // In builders, setting to null is allowed')
    ..writeln('    }')
    ..writeln(
      '    if (child is! FhirBaseBuilder && child is! List<FhirBaseBuilder>) {',
    )
    ..writeln(
      r"      throw Exception('Cannot set child value for $childName');",
    )
    ..writeln('    }')
    ..writeln()
    ..writeln('    switch (childName) {');

  for (final field in writableClass.fields) {
    final fieldName =
        field.isPolymorphic
            ? '${field.dartName.split('X').first}X'
            : field.dartName;
    final fieldFhirName = field.fhirName;
    var innerType =
        field.isPolymorphic
            ? _toBuilderType(field.dartName.capitalize)
            : _fieldToBuilderType(field.dartType);

    // Special edge cases
    if (innerType == 'ImplementationGuideResourceBuilder' &&
        builderName == 'ImplementationGuideManifestBuilder') {
      innerType = 'ImplementationGuideResource1Builder';
    }
    if (innerType == 'ImplementationGuidePageBuilder' &&
        builderName == 'ImplementationGuideManifestBuilder') {
      innerType = 'ImplementationGuidePage1Builder';
    }

    // Check if this is a number type
    final isNumberType =
        innerType == 'FhirIntegerBuilder' ||
        innerType == 'FhirDecimalBuilder' ||
        innerType == 'FhirUnsignedIntBuilder' ||
        innerType == 'FhirPositiveIntBuilder';

    if (!field.isPolymorphic) {
      // NON-POLYMORPHIC FIELD
      buffer.writeln("      case '$fieldFhirName': {");

      if (field.isList) {
        // List field handling
        buffer
          ..writeln('        if (child is List<$innerType>) {')
          ..writeln('          // Replace or create new list')
          ..writeln('          $fieldName = child;')
          ..writeln('          return;')
          ..writeln('        } else if (child is $innerType) {')
          ..writeln(
            '          // Add single element to existing list or create new list',
          )
          ..writeln('          $fieldName = [...($fieldName ?? []), child,];')
          ..writeln('          return;');

        // Add primitive conversion for list elements if field is primitive or enum
        if (field.isPrimitiveType || field.isEnum) {
          buffer
            ..writeln(
              '        } else if (child is List<PrimitiveTypeBuilder>) {',
            )
            ..writeln('          // Try to convert list of primitive types')
            ..writeln('          final convertedList = <$innerType>[];')
            ..writeln('          for (final element in child) {')
            ..writeln('              final stringValue = element.toString();');

          if (isNumberType) {
            buffer
              ..writeln('              // For number types,')
              ..writeln(
                '              // first parse to num then pass the number directly',
              )
              ..writeln(
                '              final numValue = num.tryParse(stringValue);',
              )
              ..writeln('              if (numValue != null) {')
              ..writeln(
                '                final converted = $innerType.tryParse(numValue);',
              )
              ..writeln('                if (converted != null) {')
              ..writeln('                  convertedList.add(converted);')
              ..writeln('                }')
              ..writeln('              }');
          } else if (field.isEnum) {
            buffer
              ..writeln(
                '              // For enums, try to create directly from the string value',
              )
              ..writeln('              try {')
              ..writeln(
                '                final converted = $innerType(stringValue);',
              )
              ..writeln('                convertedList.add(converted);')
              ..writeln('              } on FormatException {')
              ..writeln(
                '                // Not a FHIR code (_validateCode); try the next shape',
              )
              ..writeln('              }');
          } else {
            buffer
              ..writeln(
                '              final converted = $innerType.tryParse(stringValue);',
              )
              ..writeln('              if (converted != null) {')
              ..writeln('                convertedList.add(converted);')
              ..writeln('              }');
          }

          buffer
            ..writeln('          }')
            ..writeln('          if (convertedList.isNotEmpty) {')
            ..writeln('            $fieldName = convertedList;')
            ..writeln('            return;')
            ..writeln('          }')
            ..writeln('        } else if (child is PrimitiveTypeBuilder) {')
            ..writeln('          // Try to convert a single primitive')
            ..writeln('            final stringValue = child.toString();');

          if (isNumberType) {
            buffer
              ..writeln('              // For number types,')
              ..writeln(
                '              // first parse to num then pass the number directly',
              )
              ..writeln(
                '            final numValue = num.tryParse(stringValue);',
              )
              ..writeln('            if (numValue != null) {')
              ..writeln(
                '              final converted = $innerType.tryParse(numValue);',
              )
              ..writeln('              if (converted != null) {')
              ..writeln(
                '                $fieldName = [...($fieldName ?? []), converted,];',
              )
              ..writeln('                return;')
              ..writeln('              }')
              ..writeln('            }');
          } else if (field.isEnum) {
            buffer
              ..writeln(
                '            // For enums, try to create directly from the string value',
              )
              ..writeln('            try {')
              ..writeln(
                '              final converted = $innerType(stringValue);',
              )
              ..writeln(
                '              $fieldName = [...($fieldName ?? []), converted,];',
              )
              ..writeln('              return;')
              ..writeln('            } on FormatException {')
              ..writeln(
                '              // Not a FHIR code (_validateCode); try the next shape',
              )
              ..writeln('            }');
          } else {
            buffer
              ..writeln(
                '            final converted = $innerType.tryParse(stringValue);',
              )
              ..writeln('            if (converted != null) {')
              ..writeln(
                '              $fieldName = [...($fieldName ?? []), converted,];',
              )
              ..writeln('              return;')
              ..writeln('            }');
          }
        }

        buffer
          ..writeln('        }')
          ..writeln(
            r"        throw Exception('Invalid child type for $childName');",
          );
      } else {
        // Single-value field handling
        buffer
          ..writeln('        if (child is $innerType) {')
          ..writeln('          $fieldName = child;')
          ..writeln('          return;');

        // Add primitive conversion for single value if field is primitive or enum
        if (field.isPrimitiveType || field.isEnum) {
          buffer
            ..writeln('        } else if (child is PrimitiveTypeBuilder) {')
            ..writeln(
              '          // Try to convert from one primitive type to another',
            )
            ..writeln('            final stringValue = child.toString();');

          if (isNumberType) {
            buffer
              ..writeln('              // For number types,')
              ..writeln(
                '              // first parse to num then pass the number directly',
              )
              ..writeln(
                '            final numValue = num.tryParse(stringValue);',
              )
              ..writeln('            if (numValue != null) {')
              ..writeln(
                '              final converted = $innerType.tryParse(numValue);',
              )
              ..writeln('              if (converted != null) {')
              ..writeln('                $fieldName = converted;')
              ..writeln('                return;')
              ..writeln('              }')
              ..writeln('            }');
          } else if (field.isEnum) {
            buffer
              ..writeln(
                '            // For enums, try to create directly from the string value',
              )
              ..writeln('            try {')
              ..writeln(
                '              final converted = $innerType(stringValue);',
              )
              ..writeln('              $fieldName = converted;')
              ..writeln('              return;')
              ..writeln('            } on FormatException {')
              ..writeln(
                '              // Not a FHIR code (_validateCode); try the next shape',
              )
              ..writeln('            }');
          } else {
            buffer
              ..writeln(
                '            final converted = $innerType.tryParse(stringValue);',
              )
              ..writeln('            if (converted != null) {')
              ..writeln('              $fieldName = converted;')
              ..writeln('              return;')
              ..writeln('            }');
          }
        }

        buffer
          ..writeln('        }')
          ..writeln(
            r"        throw Exception('Invalid child type for $childName');",
          );
      }

      buffer.writeln('      }');
    } else {
      // POLYMORPHIC FIELD - Handle specific type parameters
      final baseName = field.dartName.split('X').first;
      final subTypes = field.polymorphicTypes;

      // Handle the "umbrella" case
      buffer
        ..writeln("      case '$baseName':")
        ..writeln("      case '${baseName}X': {")
        ..writeln('        if (child is $innerType) {')
        ..writeln('          $fieldName = child;')
        ..writeln('          return;')
        ..writeln('        } else {');

      // Handle when a specific subtype is passed to the umbrella field
      for (final subtype in subTypes) {
        final capitalSubtype = _toBuilderType(
          subtype.fhirToDartTypes.capitalize,
        );
        buffer
          ..writeln('          if (child is $capitalSubtype) {')
          ..writeln('            $fieldName = child;')
          ..writeln('            return;')
          ..writeln('          }');
      }

      buffer
        ..writeln('        }')
        ..writeln(
          r"        throw Exception('Invalid child type for $childName');",
        )
        ..writeln('      }');

      // Handle each subtype case
      for (final subtype in subTypes) {
        final capitalSubtype = _toBuilderType(
          subtype.fhirToDartTypes.capitalize,
        );
        final typedCaseName = '$baseName${subtype.capitalize}';

        buffer
          ..writeln("      case '$typedCaseName': {")
          ..writeln('        if (child is $capitalSubtype) {')
          ..writeln('          $fieldName = child;')
          ..writeln('          return;')
          ..writeln('        } else {')
          ..writeln(
            r"          throw Exception('Invalid child type for $childName');",
          )
          ..writeln('        }')
          ..writeln('      }');
      }
    }
  }

  // Default - unknown name
  buffer
    ..writeln('      default:')
    ..writeln(
      r"        throw Exception('Cannot set child value for $childName');",
    )
    ..writeln('    }') // end switch
    ..writeln('  }') // end method
    ..writeln();
}

void _writeBuilderTypeByElement(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  buffer
    ..writeln(
      '/// Return the possible Dart types for the field named [fieldName].\n'
      '/// For polymorphic fields, multiple types are possible.\n'
      '@override\n'
      'List<String> typeByElementName(String fieldName) {',
    )
    ..writeln('  switch (fieldName) {');

  for (final field in writableClass.fields) {
    if (field.isPolymorphic) {
      final baseName = field.dartName.split('X').first;
      final allSubTypes =
          field.polymorphicTypes
              .map((t) => _toBuilderType(t.fhirToDartTypes.capitalize))
              .toList();

      final joinedAllSubTypes = allSubTypes.map((s) => "'$s'").join(', ');
      buffer
        ..writeln("    case '$baseName':")
        ..writeln("    case '${baseName}X':")
        ..writeln('      return [$joinedAllSubTypes,];');

      for (final type in field.polymorphicTypes) {
        final subtypeName = '$baseName${type.capitalize}';
        final dartType =
            field.isList
                ? 'List<${_toBuilderType(type.fhirToDartTypes.capitalize)}>'
                : _toBuilderType(type.fhirToDartTypes.capitalize);
        buffer
          ..writeln("    case '$subtypeName':")
          ..writeln("      return ['$dartType'];");
      }
    } else {
      final fieldFhirName = field.fhirName;
      final cleanType =
          field.isEnum
              ? 'FhirCodeEnumBuilder'
              : _fieldToBuilderType(field.dartType).replaceAll('?', '');

      buffer
        ..writeln("    case '$fieldFhirName':")
        ..writeln("      return ['$cleanType'];");
    }
  }

  buffer
    ..writeln('    default:')
    ..writeln('      return <String>[];')
    ..writeln('  }')
    ..writeln('}');
}

void _writeBuilderCreateProperty(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final builderName = '${writableClass.dartName}Builder';

  buffer
    ..writeln('/// Creates a new [$builderName]')
    ..writeln('///  with a chosen field set to an empty object.')
    ..writeln('@override')
    ..writeln('void createProperty(String propertyName) {')
    ..writeln('  switch (propertyName) {');

  for (final field in writableClass.fields) {
    final fhirFieldName = field.fhirName;
    final dartFieldName =
        field.isPolymorphic
            ? '${field.dartName.split('X').first}X'
            : field.dartName;

    if (field.isPolymorphic) {
      final baseName = field.dartName.split('X').first;
      final subTypes = field.polymorphicTypes;

      buffer
        ..writeln("    case '$baseName':")
        ..writeln("    case '${baseName}X':");

      for (final subtype in subTypes) {
        final subtypeName = '$baseName${subtype.capitalize}';
        final subtypeDartType = _toBuilderType(
          subtype.fhirToDartTypes.capitalize,
        );
        final finalType =
            field.isList ? '<$subtypeDartType>[]' : '$subtypeDartType.empty()';

        buffer
          ..writeln("    case '$subtypeName': {")
          ..writeln('      $dartFieldName = $finalType;')
          ..writeln('      return;')
          ..writeln('    }');
      }
    } else {
      buffer.writeln("    case '$fhirFieldName': {");
      var fieldType = _fieldToBuilderType(field.dartType).replaceAll('?', '');

      if (fieldType == 'ImplementationGuideResourceBuilder' &&
          builderName == 'ImplementationGuideManifestBuilder') {
        fieldType = 'ImplementationGuideResource1Builder';
      }
      if (fieldType == 'ImplementationGuidePageBuilder' &&
          builderName == 'ImplementationGuideManifestBuilder') {
        fieldType = 'ImplementationGuidePage1Builder';
      }

      final placeholder =
          field.isList ? '<$fieldType>[]' : '$fieldType.empty()';

      buffer
        ..writeln('      $dartFieldName = $placeholder;')
        ..writeln('      return;')
        ..writeln('    }');
    }
  }

  buffer
    ..writeln('    default:')
    ..writeln(
      r"      throw ArgumentError('No matching property: $propertyName');",
    )
    ..writeln('  }')
    ..writeln('}');
}
