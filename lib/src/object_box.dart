// ignore_for_file: avoid_print, lines_longer_than_80_chars, missing_whitespace_between_adjacent_strings

import 'dart:io';

import 'package:fhir_generator/fhir_generator.dart';

void prepareObjectBox() {
  final objectBoxDir = Directory('$fhirAntDirectory/lib/object_box');
  _createOrPreserveFile(objectBoxDir, 'object_box_service.dart');

  final dataTypesDir = Directory('$fhirAntDirectory/lib/object_box/data_types');
  _createDirectoryIfNotExists(dataTypesDir);

  final resourceTypesDir = Directory('$objectBoxDirectory/resource_types');
  _createDirectoryIfNotExists(resourceTypesDir);

  File('$objectBoxDirectory/resource.dart').writeAsStringSync(resourceFile());
  File('$objectBoxDirectory/element.dart').writeAsStringSync(elementFile);
}

/// Creates a directory if it does not already exist.
void _createDirectoryIfNotExists(Directory dir) {
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
}

/// Creates the directory and preserves the content of a specific file.
void _createOrPreserveFile(Directory dir, String fileName) {
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  } else {
    final filePath = '${dir.path}/$fileName';
    final content = File(filePath).readAsStringSync();

    dir
      ..deleteSync(recursive: true)
      ..createSync(recursive: true);

    File(filePath).writeAsStringSync(content);
  }
}

void exportObjectBoxFiles() {
  _exportDirectoryFiles('data_types');
  _exportDirectoryFiles('resource_types');

  File('$objectBoxDirectory/object_box.dart').writeAsStringSync('''
export 'data_types.dart';
export 'element.dart';
export 'object_box_service.dart';
export 'resource.dart';
export 'resource_types.dart';
''');
}

/// Exports all files from a specific directory and writes them to a Dart file.
void _exportDirectoryFiles(String subDirectory) {
  final exportFiles = <String>[];
  final directory = Directory('$objectBoxDirectory/$subDirectory');

  if (directory.existsSync()) {
    for (final file in directory.listSync().whereType<File>()) {
      final fileName = file.path.split('/').last;
      exportFiles.add("export '$subDirectory/$fileName';\n");
    }
  }

  exportFiles.sort();
  File('$objectBoxDirectory/$subDirectory.dart')
      .writeAsStringSync(exportFiles.join());
}

void generateObjectBoxClasses(Map<String, WritableClass> classes) {
  final exportFile = <String>{};

  for (final entry in classes.entries) {
    final className = entry.key;
    final writableClass = entry.value;

    final buffer = StringBuffer();
    final officialClassName = writableClass.className.fhirToObjectBoxTypes;
    final dartClassName = writableClass.className.fhirToDartTypes;
    final extended =
        dartClassName.isResource ? 'extends ObjectBoxResource' : '';

    _generateClassHeader(buffer, officialClassName, extended);
    _generateConstructor(buffer, writableClass, officialClassName);
    _generateFromJson(buffer, officialClassName, writableClass);
    _generateFields(buffer, writableClass);
    _generateToFhir(buffer, className, writableClass);
    _generateToJson(buffer, className, writableClass);

    buffer.writeln('}');
    generateExtensions(buffer, writableClass);

    final fileName = _writeToFile(buffer, className, 'object_box');
    if (fileName.isNotEmpty) {
      exportFile.add("export '$fileName';\n");
    }
  }

  File('$objectBoxDirectory/object_box.dart')
      .writeAsStringSync(exportFile.join());
}

/// Generates the class header.
void _generateClassHeader(
  StringBuffer buffer,
  String className,
  String extended,
) {
  buffer
    ..writeln('\n@Entity()')
    ..writeln('class $className $extended {');
}

void _generateConstructor(
  StringBuffer buffer,
  WritableClass writableClass,
  String officialClassName,
) {
  buffer.writeln('\n  $officialClassName({');

  // Loop through fields and add them to the constructor
  for (final field in writableClass.fields) {
    final actualFieldName = field.name.fhirFieldToDartName;
    final elementFieldName = _normalizeElementFieldName(actualFieldName);
    var objectBoxType =
        field.isEnum ? 'String' : field.type.fhirToObjectBoxTypes;

    // Adjust specific type if necessary
    if (objectBoxType == 'ObjectBoxEvidenceVariable') {
      objectBoxType = 'ObjectBoxEvidenceModelCharacteristicVariable';
    }

    // Handle relationships (ToOne/ToMany) and complex types
    if (!field.type.isPrimitiveType &&
        !field.isEnum &&
        field.name != 'id' &&
        objectBoxType != 'String') {
      final fieldType =
          field.isList ? 'List<$objectBoxType>?' : '$objectBoxType?';
      buffer.writeln('    $fieldType $actualFieldName,');
    } else {
      // Add primitive or enum fields to the constructor
      if (field.isRequired) {
        buffer.writeln('    required this.$actualFieldName,');
      } else {
        buffer.writeln('    this.$actualFieldName,');
      }

      // Add element fields for non-ID primitive fields
      if (actualFieldName != 'id') {
        final elementType =
            field.isList ? 'List<ObjectBoxElement>?' : 'ObjectBoxElement?';
        buffer.writeln('    $elementType ${elementFieldName}Element,');
      }
    }
  }

  // Close the constructor and add assignment logic
  buffer.writeln('  }) {');

  // Handle after-constructor assignments (ToOne/ToMany relationships)
  for (final field in writableClass.fields) {
    final actualFieldName = field.name.fhirFieldToDartName;
    final elementFieldName = _normalizeElementFieldName(actualFieldName);

    // Handle ToMany relationships
    if (!field.type.isPrimitiveType && !field.isEnum && field.isList) {
      buffer
          .writeln('    this.$actualFieldName.addAll($actualFieldName ?? []);');
    }
    // Handle ToOne relationships
    else if (!field.type.isPrimitiveType &&
        !field.isEnum &&
        !field.isList &&
        field.name != 'id' &&
        field.type.fhirToObjectBoxTypes != 'String') {
      buffer.writeln('    this.$actualFieldName.target = $actualFieldName;');
    }

    // Handle element fields for primitive or enum fields
    if ((field.isEnum ||
            field.type.isPrimitiveType ||
            field.type.fhirToObjectBoxTypes == 'String') &&
        actualFieldName != 'id') {
      if (field.isList) {
        buffer.writeln(
          '    this.${elementFieldName}Element.addAll(${elementFieldName}Element ?? []);',
        );
      } else {
        buffer.writeln(
          '    this.${elementFieldName}Element.target = ${elementFieldName}Element;',
        );
      }
    }
  }

  // Finalize the constructor
  buffer.writeln('  }\n');
}

void _generateFromJson(
  StringBuffer buffer,
  String className,
  WritableClass writableClass,
) {
  buffer
    ..writeln('\n  factory $className.fromJson(Map<String, dynamic> json) =>')
    ..writeln('    $className(');

  // Loop through fields to map JSON values to class fields
  for (final field in writableClass.fields) {
    final fieldName = field.name.fhirFieldToDartName;
    final elementFieldName = '${fieldName}Element';
    final jsonKey = _removeTrailingUnderscore(field.name);

    if (fieldName == 'id') {
      // Handle ID separately since it doesn't have an associated Element
      buffer.writeln("      id: json['$jsonKey'] as String?,");
    } else if (field.isList) {
      buffer.writeln(_generateListFieldFromJson(field, fieldName, jsonKey));
    } else if (field.isEnum) {
      buffer.writeln(_generateEnumFieldFromJson(field, fieldName, jsonKey));
    } else if (_isPrimitiveOrStringField(field)) {
      // Include both the primitive field and its corresponding Element
      buffer
        ..writeln(
          "      $fieldName: json['$jsonKey'] as ${field.type.fhirToObjectBoxTypes}${field.isRequired ? '' : '?'},",
        )
        ..writeln(_generateElementFieldFromJson(elementFieldName, jsonKey));
    } else {
      buffer.writeln(_generateComplexFieldFromJson(field, fieldName, jsonKey));
    }
  }

  buffer.writeln('    );');
}

/// Helper function to generate JSON mapping logic for list fields.
String _generateListFieldFromJson(
  Field field,
  String fieldName,
  String jsonKey,
) {
  final required = field.isRequired;
  return '''
      $fieldName: (json['$jsonKey'] as List<dynamic>${required ? '' : '?'})
          ${required ? '' : '?'}.map((e) => ${_handleListFromJson(field)},).toList(),''';
}

/// Helper function to generate JSON mapping logic for enum fields.
String _generateEnumFieldFromJson(
  Field field,
  String fieldName,
  String jsonKey,
) {
  return field.isRequired
      ? "      $fieldName: json['$jsonKey'] as String,"
      : '''
      $fieldName: json['$jsonKey'] != null 
          ? json['$jsonKey'] as String 
          : null,''';
}

/// Helper function to generate JSON mapping logic for complex fields.
String _generateComplexFieldFromJson(
  Field field,
  String fieldName,
  String jsonKey,
) {
  final fieldType = field.type.fhirToObjectBoxTypes;
  return '''
      $fieldName: json['$jsonKey'] != null 
          ? $fieldType.fromJson(json['$jsonKey'] as Map<String, dynamic>,) 
          : null,''';
}

/// Generates logic for mapping Element objects from JSON.
String _generateElementFieldFromJson(
  String elementFieldName,
  String jsonKey,
) {
  final normalizedElementKey = '_$jsonKey';
  return '''
      ${elementFieldName.replaceAll('_', '')}: json['$normalizedElementKey'] != null 
          ? ObjectBoxElement.fromJson(json['$normalizedElementKey'] as Map<String, dynamic>,) 
          : null,''';
}

/// Helper function to handle lists when generating from JSON.
String _handleListFromJson(Field field) {
  if (field.isEnum) {
    return 'e as String';
  } else if (field.type.isPrimitiveType || field.type == 'String') {
    return 'e as ${field.type.fhirToObjectBoxTypes}';
  } else {
    final type = field.type.fhirToObjectBoxTypes == 'ObjectBoxEvidenceVariable'
        ? 'ObjectBoxEvidenceModelCharacteristicVariable'
        : field.type.fhirToObjectBoxTypes;
    return '$type.fromJson(e as Map<String, dynamic>,)';
  }
}

/// Helper function to remove trailing underscores from keys.
String _removeTrailingUnderscore(String fieldName) {
  return fieldName.endsWith('_')
      ? fieldName.substring(0, fieldName.length - 1)
      : fieldName;
}

/// Determines if a field is a primitive or string type.
bool _isPrimitiveOrStringField(Field field) {
  return field.type.isPrimitiveType ||
      field.type == 'String' ||
      field.type == 'FhirString' ||
      field.type.fhirToObjectBoxTypes == 'String';
}

void _generateFields(StringBuffer buffer, WritableClass writableClass) {
  final className = writableClass.className;
  final isCondition = className == 'Condition';

  // Handle overrides for Resource classes
  if (className.isResource) {
    buffer
      ..writeln('  @override @Transient()')
      ..writeln(
        '  ${isCondition ? "fhir." : ""}R4ResourceType get resourceType => '
        '${isCondition ? "fhir." : ""}R4ResourceType.${className.fhirToDartTypes};',
      )
      ..writeln('  @override');
  }

  // Add the ID field
  buffer.writeln('  @Id() int? dbId;');

  // Additional override if it's a Resource class
  if (className.isResource) {
    buffer.writeln('  @override');
  }

  // Loop through fields to generate class variables
  for (final field in writableClass.fields) {
    var objectBoxType =
        field.isEnum ? 'String' : field.type.fhirToObjectBoxTypes;

    // Handle special case for EvidenceVariable
    if (objectBoxType == 'ObjectBoxEvidenceVariable') {
      objectBoxType = 'ObjectBoxEvidenceModelCharacteristicVariable';
    }

    // Handle ToOne or ToMany relationships for complex types
    if (_isComplexType(field, objectBoxType)) {
      if (field.isList) {
        buffer.writeln(
          '  ToMany<$objectBoxType> ${field.name.fhirFieldToDartName} = ToMany<$objectBoxType>();',
        );
      } else {
        buffer.writeln(
          '  ToOne<$objectBoxType> ${field.name.fhirFieldToDartName} = ToOne<$objectBoxType>();',
        );
      }
    } else {
      // Handle primitive or enum fields
      _generatePrimitiveOrEnumField(buffer, field, objectBoxType);
    }
  }
}

/// Determines if a field is a complex type (ToOne/ToMany relationship).
bool _isComplexType(Field field, String objectBoxType) {
  return !field.type.isPrimitiveType &&
      !field.isEnum &&
      field.name != 'id' &&
      objectBoxType != 'String';
}

/// Generates a primitive or enum field, including element fields if necessary.
void _generatePrimitiveOrEnumField(
  StringBuffer buffer,
  Field field,
  String objectBoxType,
) {
  final fieldName = field.name.fhirFieldToDartName;
  final fieldType = field.isList ? 'List<$objectBoxType>' : objectBoxType;

  // Add the field declaration
  buffer.writeln('  $fieldType${field.isRequired ? '' : '?'} $fieldName;');

  // Generate element fields for non-ID primitive values
  if (fieldName != 'id') {
    final elementFieldName = _normalizeElementFieldName(fieldName);
    if (field.isList) {
      buffer.writeln(
        '  ToMany<ObjectBoxElement> ${elementFieldName}Element = ToMany<ObjectBoxElement>();',
      );
    } else {
      buffer.writeln(
        '  ToOne<ObjectBoxElement> ${elementFieldName}Element = ToOne<ObjectBoxElement>();',
      );
    }
  }
}

void _generateToFhir(
  StringBuffer buffer,
  String className,
  WritableClass writableClass,
) {
  if (writableClass.isResource) {
    buffer.writeln('  @override');
  }

  var officialClassName = writableClass.className.fhirToObjectBoxTypes
      .replaceFirst('ObjectBox', '');

  if (officialClassName.startsWith('Condition')) {
    officialClassName = 'fhir.$officialClassName';
  }

  buffer
    ..writeln('\n  $officialClassName toFhir() {')
    ..writeln('    return $officialClassName(');

  // Iterate through fields and generate the transformation logic
  for (final field in writableClass.fields) {
    final fieldName = field.name.fhirFieldToDartName;
    final elementFieldName = '${fieldName.replaceAll("_", "")}Element';
    final fieldType = field.type.fhirToDartTypes;

    if (fieldName == 'id') {
      buffer.writeln('      id: id?.toFhirString,');
    } else if (field.isList) {
      // Handle list fields with optional null safety
      final requiresNullCheck =
          !field.isRequired && (field.type.isPrimitiveType || field.isEnum);
      buffer.writeln(
        '      $fieldName: $fieldName${requiresNullCheck ? "?" : ""}'
        '.map((e) => ${_handleToFhir(field)}).toList(),',
      );

      // Handle associated Element list
      if (_isPrimitiveOrStringField(field)) {
        buffer.writeln(
          '      $elementFieldName: $elementFieldName.map((e) => e.toFhir()).toList(),',
        );
      }
    } else if (field.isEnum) {
      buffer.writeln(
        _generateEnumFieldToFhir(className, field, fieldName, fieldType),
      );
    } else if (_isPrimitiveOrStringField(field)) {
      // Handle primitive fields with their Element object
      buffer.writeln(
        '      $fieldName: $fieldName${_nullableHandling(field)}${_getPrimitiveExtension(fieldType)},',
      );

      if (!(className == 'Extension' &&
          elementFieldName == 'urlElement' &&
          field.type == 'http://hl7.org/fhirpath/System.String')) {
        buffer.writeln(
          '      $elementFieldName: $elementFieldName.target?.toFhir(),',
        );
      }
    } else {
      // Handle complex or nested fields
      buffer.writeln(
        '      $fieldName: $fieldName.target${field.isRequired ? "!" : "?"}.toFhir(),',
      );
    }
  }

  buffer
    ..writeln('    );')
    ..writeln('  }');
}

/// Generates transformation logic for enum fields.
String _generateEnumFieldToFhir(
  String className,
  Field field,
  String fieldName,
  String fieldType,
) {
  final isCondition = className == 'Condition';
  return field.isRequired
      ? '      $fieldName: $fieldType.fromString($fieldName),'
      : "      $fieldName: $fieldName != null ? ${isCondition ? 'fhir.' : ''}$fieldType.fromString($fieldName!) : null,";
}

/// Helper function to handle list elements.
String _handleToFhir(Field field) {
  if (field.isEnum) {
    return '${field.type.fhirToDartTypes}.fromString(e)';
  } else if (field.type.isPrimitiveType) {
    return 'e${_getPrimitiveExtension(field.type.fhirToDartTypes)}';
  } else {
    return 'e.toFhir()';
  }
}

/// Adds optional handling based on field requirements.
String _nullableHandling(Field field) {
  return field.isRequired ? '' : '?';
}

/// Maps primitive types to their respective FHIR extensions.
String _getPrimitiveExtension(String fieldType) {
  switch (fieldType) {
    case 'FhirBase64Binary':
      return '.toFhirBase64Binary';
    case 'FhirBoolean':
      return '.toFhirBoolean';
    case 'FhirCanonical':
      return '.toFhirCanonical';
    case 'FhirCode':
      return '.toFhirCode';
    case 'FhirDate':
      return '.toFhirDate';
    case 'FhirDateTime':
      return '.toFhirDateTime';
    case 'FhirDecimal':
      return '.toFhirDecimal';
    case 'FhirId':
      return '.toFhirId';
    case 'FhirInstant':
      return '.toFhirInstant';
    case 'FhirInteger':
      return '.toFhirInteger';
    case 'FhirMarkdown':
      return '.toFhirMarkdown';
    case 'FhirOid':
      return '.toFhirOid';
    case 'FhirPositiveInt':
      return '.toFhirPositiveInt';
    case 'FhirString':
      return '.toFhirString';
    case 'FhirTime':
      return '.toFhirTime';
    case 'FhirUnsignedInt':
      return '.toFhirUnsignedInt';
    case 'FhirUri':
      return '.toFhirUri';
    case 'FhirUrl':
      return '.toFhirUrl';
    case 'FhirUuid':
      return '.toFhirUuid';
    default:
      return '';
  }
}

void generateExtensions(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final writableName = writableClass.className.fhirToDartTypes;

  // Write extension header
  buffer
    ..writeln('extension ${writableName}ToObjectBox on '
        '${writableName.toLowerCase().startsWith("condition") ? "fhir.$writableName" : writableName} {')

    // Generate the toObjectBox method
    ..writeln('  ObjectBox$writableName toObjectBox() {')
    ..writeln('    return ObjectBox$writableName(');

  // Loop through fields to map FHIR fields to ObjectBox fields
  for (final field in writableClass.fields) {
    _generateFieldMapping(buffer, field);
  }

  buffer
    ..writeln('    );')
    ..writeln('  }')
    ..writeln('}');
}

/// Generates the mapping logic for individual fields.
void _generateFieldMapping(StringBuffer buffer, Field field) {
  final fieldName = field.name.fhirFieldToDartName;
  final elementFieldName = '${fieldName.replaceAll("_", "")}Element';
  final isRequired = field.isRequired;

  if (field.name == 'id') {
    // Handle the ID field
    buffer.writeln('      id: id?.toString(),');
  } else if (_isPrimitiveOrString(field)) {
    // Handle primitive or string types and their Element objects
    _generatePrimitiveOrStringMapping(
      buffer,
      field,
      fieldName,
      elementFieldName,
      isRequired,
    );
  } else if (field.isEnum) {
    // Handle enums
    _generateEnumMapping(buffer, field, fieldName, isRequired);
  } else {
    // Handle complex/nested types
    _generateComplexTypeMapping(buffer, field, fieldName, isRequired);
  }
}

/// Checks if a field is a primitive or string type.
bool _isPrimitiveOrString(Field field) {
  return field.type.isPrimitiveType ||
      field.type == 'http://hl7.org/fhirpath/System.String' ||
      field.type == 'String' ||
      field.type == 'FhirString';
}

/// Generates the mapping logic for primitive or string fields and their associated Elements.
void _generatePrimitiveOrStringMapping(
  StringBuffer buffer,
  Field field,
  String fieldName,
  String elementFieldName,
  bool isRequired,
) {
  if (field.isList) {
    // Map lists of primitive values and their corresponding Elements
    buffer
      ..writeln(
        '      $fieldName: $fieldName${isRequired ? "" : "?"}'
        '.map((e) => e${field.type == "decimal" ? ".value" : ".toJson()"}).toList(),',
      )
      ..writeln(
        '      $elementFieldName: $elementFieldName?.map((e) => e.toObjectBox()).toList(),',
      );
  } else {
    // Map a single primitive value and its corresponding Element
    buffer
      ..writeln(
        '      $fieldName: $fieldName${isRequired ? "" : "?"}${field.type == "decimal" ? ".value" : ".toJson()"},',
      )
      ..writeln(
        '      $elementFieldName: $elementFieldName?.toObjectBox(),',
      );
  }
}

/// Generates the mapping logic for enum fields.
void _generateEnumMapping(
  StringBuffer buffer,
  Field field,
  String fieldName,
  bool isRequired,
) {
  if (field.isList) {
    buffer.writeln(
      '      $fieldName: $fieldName${isRequired ? "" : "?"}.map((e) => e.toString()).toList(),',
    );
  } else {
    buffer.writeln('      $fieldName: $fieldName.toString(),');
  }
}

/// Generates the mapping logic for complex types.
void _generateComplexTypeMapping(
  StringBuffer buffer,
  Field field,
  String fieldName,
  bool isRequired,
) {
  if (field.isList) {
    buffer.writeln(
      '      $fieldName: $fieldName${isRequired ? "" : "?"}.map((e) => e.toObjectBox()).toList(),',
    );
  } else {
    buffer.writeln(
      '      $fieldName: $fieldName${isRequired ? "" : "?"}.toObjectBox(),',
    );
  }
}

void _generateToJson(
  StringBuffer buffer,
  String className,
  WritableClass writableClass,
) {
  if (writableClass.isResource) {
    buffer.writeln('  @override');
  }

  buffer
    ..writeln('\n  Map<String, dynamic> toJson() {')
    ..writeln('    final Map<String, dynamic> json = {};');

  // Add resourceType if it's a resource
  if (writableClass.isResource) {
    buffer.writeln(
      "    json['resourceType'] = '${className.fhirToDartTypes}';",
    );
  }

  // Loop through fields and add to JSON
  for (final field in writableClass.fields) {
    final fieldName = field.name.fhirFieldToDartName;
    final elementFieldName = '${fieldName}Element'; // For Element fields
    final jsonKey = _removeTrailingUnderscore(field.name);

    if (field.isList) {
      buffer.writeln(_generateListFieldToJson(field, fieldName, jsonKey));
    } else if (field.isEnum) {
      buffer.writeln(_generateEnumFieldToJson(field, fieldName, jsonKey));
    } else if (_isPrimitiveOrStringField(field) && fieldName != 'id') {
      // Only add Element objects for non-ID primitive fields
      buffer
        ..writeln(
          _generatePrimitiveOrStringFieldToJson(field, fieldName, jsonKey),
        )
        ..writeln(_generateElementFieldToJson(elementFieldName, jsonKey));
    } else {
      buffer.writeln(_generateNestedObjectFieldToJson(fieldName, jsonKey));
    }
  }

  buffer
    ..writeln('    return json;')
    ..writeln('  }');
}

/// Generates JSON mapping logic for primitive or string fields.
String _generatePrimitiveOrStringFieldToJson(
  Field field,
  String fieldName,
  String jsonKey,
) {
  if (field.isRequired) {
    return '''
    json['$jsonKey'] = $fieldName;''';
  }
  return '''
    if ($fieldName != null) {
      json['$jsonKey'] = $fieldName;
    }''';
}

/// Generates JSON mapping logic for Element fields associated with primitives.
String _generateElementFieldToJson(String elementFieldName, String jsonKey) {
  final elementFieldNameNormalized = elementFieldName.replaceAll('_', '');
  return '''
    if ($elementFieldNameNormalized.target != null) {
      json['_$jsonKey'] = $elementFieldNameNormalized.target!.toJson();
    }''';
}

/// Generates JSON logic for nested object fields.
String _generateNestedObjectFieldToJson(String fieldName, String jsonKey) {
  if (fieldName == 'id') {
    return '''
    if (id != null) {
      json['$jsonKey'] = id;
    }''';
  }
  return '''
    if ($fieldName.target != null) {
      json['$jsonKey'] = $fieldName.target!.toJson();
    }''';
}

/// Generates JSON logic for enum fields.
String _generateEnumFieldToJson(Field field, String fieldName, String jsonKey) {
  return field.isRequired
      ? "    json['$jsonKey'] = $fieldName;"
      : '''
    if ($fieldName != null) {
      json['$jsonKey'] = $fieldName;
    }''';
}

/// Generates JSON logic for list fields.
String _generateListFieldToJson(Field field, String fieldName, String jsonKey) {
  final isNullable = !field.isRequired &&
      (field.isEnum || field.type.isPrimitiveType || field.type == 'String');

  return '''
    if (${isNullable ? '$fieldName?.isNotEmpty ?? false' : '$fieldName.isNotEmpty'}) {
      json['$jsonKey'] = $fieldName${isNullable ? "!" : ""}.map((e) => ${_handleToJson(field)}).toList();
    }''';
}

/// Helper function to handle lists when generating JSON.
String _handleToJson(Field field) {
  if (field.type.isPrimitiveType || field.isEnum) {
    return 'e'; // Handle primitive types directly.
  } else {
    return 'e.toJson()'; // Use `toJson` for nested objects.
  }
}

/// Normalizes the field name to generate the corresponding element field name.
///
/// If the field name ends with '_', remove it to form the element field name.
/// Otherwise, return the field name as-is.
String _normalizeElementFieldName(String fieldName) {
  return fieldName.endsWith('_')
      ? fieldName.substring(0, fieldName.length - 1)
      : fieldName;
}

String _writeToFile(
  StringBuffer buffer,
  String className,
  String targetDirectory,
) {
  final baseFilePath = className.split('.').first;

  final filePath = baseFilePath.isResource || baseFilePath.isDomainResource
      ? '$objectBoxDirectory/resource_types/${baseFilePath.properFileName}.dart'
      : baseFilePath.isDataType ||
              baseFilePath.isQuantity ||
              baseFilePath.isBackboneType
          ? '$objectBoxDirectory/data_types/${baseFilePath.properFileName}.dart'
          : '$objectBoxDirectory/object_box_${baseFilePath.properFileName}.dart';

  final fileToWrite = File(filePath);

  var fileContent = '';

  if (!fileToWrite.existsSync()) {
    try {
      fileToWrite.createSync();
      fileContent +=
          '// ignore_for_file: public_member_api_docs, always_put_required_named_parameters_first, lines_longer_than_80_chars, overridden_fields\n';
      fileContent += "import 'package:fhir_ant/object_box/object_box.dart';\n";
      if (filePath.contains('condition')) {
        fileContent += "import 'package:fhir_r4/fhir_r4.dart' as fhir;\n";
      } else {
        fileContent += "import 'package:fhir_r4/fhir_r4.dart';\n";
      }
      fileContent += "import 'package:objectbox/objectbox.dart';\n";
    } catch (e) {
      print('Error: Failed to create file for class $className. Error: $e');
      return '';
    }
  } else {
    fileContent = fileToWrite.readAsStringSync();
  }

  fileContent += buffer.toString();

  try {
    File(filePath).writeAsStringSync(fileContent);
    // print('Successfully wrote to: $filePath');
  } catch (e) {
    print('Error: Failed to write file for class $className. Error: $e');
  }
  return '$baseFilePath.dart';
}

const String elementFile = '''
// ignore_for_file: public_member_api_docs

import 'package:fhir_ant/object_box/object_box.dart';
import 'package:fhir_r4/fhir_r4.dart';
import 'package:objectbox/objectbox.dart';

@Entity()
class ObjectBoxElement {
  ObjectBoxElement({
    this.id,
    List<ObjectBoxFhirExtension>? extension_,
  }) {
    this.extension_.addAll(extension_ ?? []);
  }

  factory ObjectBoxElement.fromJson(Map<String, dynamic> json) {
    return ObjectBoxElement(
      id: json['id'] as String?,
      extension_: (json['extension_'] as List)
          .map(
            (e) => ObjectBoxFhirExtension.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }

  @Id()
  int? dbId;
  String? id;
  ToMany<ObjectBoxFhirExtension> extension_ = ToMany<ObjectBoxFhirExtension>();

  Element toFhir() {
    return Element(
      id: id?.toFhirString,
      extension_: extension_.map((e) => e.toFhir()).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'extension_': extension_.map((e) => e.toJson()).toList(),
    };
  }
}

extension ElementToObjectBox on Element {
  ObjectBoxElement toObjectBox() {
    return ObjectBoxElement(
      id: id?.toString(),
      extension_: extension_?.map((e) => e.toObjectBox()).toList(),
    );
  }
}
''';

String resourceFile() {
  final buffer = StringBuffer()..writeln('''
// ignore_for_file: public_member_api_docs

import 'package:fhir_ant/object_box/object_box.dart';
import 'package:fhir_r4/fhir_r4.dart' as fhir;
import 'package:objectbox/objectbox.dart';

@Entity()
class ObjectBoxResource {
  @Id()
  int? dbId;

  final String? id = null;

  @Transient()
  fhir.R4ResourceType? get resourceType => null;

  fhir.Resource toFhir() => throw UnimplementedError();

  Map<String, dynamic> toJson() => throw UnimplementedError();

  /// Acts like a constructor, returns an [ObjectBoxResource], accepts a
  /// [Map<String, Dynamic>] as an argument
  static ObjectBoxResource fromJson(Map<String, dynamic> json) {
    final dynamic resourceType = json['resourceType'];
    switch (resourceType) {''');
  // Parse the schema and get the resource types
  final resourceTypes = extractResourceTypes();
  ignoredClasses.forEach(resourceTypes.remove);
  resourceTypes
    ..removeWhere((String element) => classNamesAdjusted.contains(element))
    ..addAll(classNamesAdjusted.map((String e) => 'Fhir$e'))
    ..sort();

  for (final resourceType in resourceTypes) {
    buffer.writeln('''
      case '${resourceType.fhirToDartTypes}':
        return ObjectBox${resourceType.fhirToDartTypes}.fromJson(json);''');
  }

  buffer.writeln(r'''
      default:
        throw UnsupportedError(
          'You have passed Resource.fromJson a type which does not exist or is '
          'null. In this case, the resourceType is $resourceType.');
    }
  }
}

extension ResourceToObjectBox on fhir.Resource {
  ObjectBoxResource toObjectBox() => ObjectBoxResource();
}''');

  return buffer.toString();
}
