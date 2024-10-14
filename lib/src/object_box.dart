// ignore_for_file: avoid_print, lines_longer_than_80_chars

import 'dart:io';

import 'package:fhir_generator/fhir_generator.dart';

void prepareObjectBox() {
  final objectBoxDir = Directory('$fhirAntDirectory/lib/object_box');
  if (!objectBoxDir.existsSync()) {
    objectBoxDir.createSync();
  } else {
    objectBoxDir
      ..deleteSync(recursive: true)
      ..createSync();
  }
  final dataTypes = Directory('$fhirAntDirectory/lib/object_box/data_types');
  if (!dataTypes.existsSync()) {
    dataTypes.createSync();
  }

  final resourceTypes = Directory('$objectBoxDirectory/resource_types');
  if (!resourceTypes.existsSync()) {
    resourceTypes.createSync();
  }

  File('$objectBoxDirectory/resource.dart').writeAsStringSync(resourceFile);

  File('$objectBoxDirectory/element.dart').writeAsStringSync(elementFile);
}

void exportObjectBoxFiles() {
  final exportFiles = <String>[];
  final dataTypes = Directory('$objectBoxDirectory/data_types');
  final files = dataTypes.listSync();
  for (final file in files) {
    final fileName = file.path.split('/').last;
    exportFiles.add("export 'data_types/$fileName';\n");
  }
  exportFiles.sort();
  File('$objectBoxDirectory/data_types.dart')
      .writeAsStringSync(exportFiles.join());
  exportFiles.clear();
  final resourceTypes = Directory('$objectBoxDirectory/resource_types');
  final resourceFiles = resourceTypes.listSync();
  for (final file in resourceFiles) {
    final fileName = file.path.split('/').last;
    exportFiles.add("export 'resource_types/$fileName';\n");
  }
  exportFiles.sort();
  File('$objectBoxDirectory/resource_types.dart')
      .writeAsStringSync(exportFiles.join());
  File('$objectBoxDirectory/object_box.dart').writeAsStringSync("""
export 'data_types.dart';
export 'element.dart';
export 'resource.dart';
export 'resource_types.dart';
""");
}

void generateObjectBoxClasses(Map<String, WritableClass> classes) {
  final exportFile = <String>{};

  classes.forEach((String className, WritableClass writableClass) {
    final buffer = StringBuffer();
    final officialClassName = writableClass.className.fhirToObjectBoxTypes;
    final extended =
        officialClassName.isResource ? 'extends ObjectBoxResource' : '';

    // Write class header
    buffer
      ..writeln('\n@Entity()')
      ..writeln('class $officialClassName $extended {')
      ..writeln('\n  $officialClassName({');

    // Loop through the fields and add them to the constructor
    for (final field in writableClass.fields) {
      final actualFieldName = field.name.fhirFieldToDartName;
      final elementFieldName = _normalizeElementFieldName(actualFieldName);
      var objectBoxType =
          field.isEnum ? 'String' : field.type.fhirToObjectBoxTypes;

      objectBoxType = objectBoxType == 'ObjectBoxEvidenceVariable'
          ? 'ObjectBoxEvidenceModelCharacteristicVariable'
          : objectBoxType;

      // Handle ToOne or ToMany relationships (complex types)
      if (!field.type.isPrimitiveType &&
          !field.isEnum &&
          field.name != 'id' &&
          objectBoxType != 'String') {
        final fieldType =
            field.isList ? 'List<$objectBoxType>?' : '$objectBoxType?';
        buffer.writeln('    $fieldType $actualFieldName,');
      }
      // Handle primitive or enum fields
      else {
        // Add the field to the constructor with required if necessary
        if (field.isRequired) {
          buffer.writeln('    required this.$actualFieldName,');
        } else {
          buffer.writeln('    this.$actualFieldName,');
        }

        // For primitive fields (except 'id'), add a matching element field
        if (actualFieldName != 'id') {
          final elementType =
              field.isList ? 'List<ObjectBoxElement>?' : 'ObjectBoxElement?';
          buffer.writeln('    $elementType ${elementFieldName}Element,');
        }
      }
    }

    // Close the constructor and begin the assignment logic
    buffer.writeln('  }) {');

    // After-constructor assignments for ToOne and ToMany relationships
    for (final field in writableClass.fields) {
      final actualFieldName = field.name.fhirFieldToDartName;
      final elementFieldName = _normalizeElementFieldName(actualFieldName);

      // Handle ToMany relationships
      if (!field.type.isPrimitiveType && !field.isEnum && field.isList) {
        buffer.writeln(
          '    this.$actualFieldName.addAll($actualFieldName ?? []);',
        );
      }
      // Handle ToOne relationships
      else if (!field.type.isPrimitiveType &&
          !field.isEnum &&
          !field.isList &&
          field.name != 'id' &&
          field.type.fhirToObjectBoxTypes != 'String') {
        buffer.writeln('    this.$actualFieldName.target = $actualFieldName;');
      }

      // Handle matching element fields for primitive values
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

    final thisClassName = writableClass.className;
    final isObs = thisClassName == 'Condition';

    if (thisClassName.isResource) {
      buffer
        ..writeln('  @Transient()')
        ..writeln(
          '  ${isObs ? "fhir." : ""}R4ResourceType get resourceType => ${isObs ? "fhir." : ""}R4ResourceType.${writableClass.className.fhirToDartTypes};',
        );
    }

    buffer.writeln('  @Id() int? dbId;');

    // Loop through the fields and add them as class variables
    for (final field in writableClass.fields) {
      var objectBoxType =
          field.isEnum ? 'String' : field.type.fhirToObjectBoxTypes;
      objectBoxType = objectBoxType == 'ObjectBoxEvidenceVariable'
          ? 'ObjectBoxEvidenceModelCharacteristicVariable'
          : objectBoxType;

      // Handle complex types (ToOne or ToMany relations)
      if (!field.type.isPrimitiveType &&
          !field.isEnum &&
          field.name != 'id' &&
          objectBoxType != 'String') {
        if (field.isList) {
          buffer.writeln(
            '  ToMany<$objectBoxType> '
            '${field.name.fhirFieldToDartName} = ToMany<$objectBoxType>();',
          );
        } else {
          buffer.writeln(
            '  ToOne<$objectBoxType> '
            '${field.name.fhirFieldToDartName} = ToOne<$objectBoxType>();',
          );
        }
      } else {
        // Handle primitive types or enums
        final fieldType = field.isList ? 'List<$objectBoxType>' : objectBoxType;
        final actualFieldName = field.name.fhirFieldToDartName;
        buffer.writeln(
          '  $fieldType${field.isRequired ? '' : '?'} $actualFieldName;',
        );

        final finalFieldName = actualFieldName.endsWith('_')
            ? actualFieldName.substring(0, actualFieldName.length - 1)
            : actualFieldName;

        if (field.isList) {
          buffer.writeln(
            '  ToMany<ObjectBoxElement> ${finalFieldName}Element = ToMany<ObjectBoxElement>();',
          );
        } else {
          buffer.writeln(
            '  ToOne<ObjectBoxElement> ${finalFieldName}Element = ToOne<ObjectBoxElement>();',
          );
        }
      }
    }

    // 5. Call the Generate Transformation Functions Here
    _generateToFhir(buffer, className, writableClass);

    // 6. Call the Generate JSON Functions Here
    _generateToJson(buffer, className, writableClass);

    // Close class
    buffer.writeln('}');

    generateExtensions(buffer, writableClass);

    // Write to a separate file per class
    final fileName = _writeToFile(buffer, className, 'object_box');
    if (fileName.isNotEmpty) {
      exportFile.add("export '$fileName';\n");
    }
  });

  // Export all generated files
  File('$objectBoxDirectory/object_box.dart')
      .writeAsStringSync(exportFile.join());
}

void _generateToFhir(
  StringBuffer buffer,
  String className,
  WritableClass writableClass,
) {
  var officialClassName = writableClass.className.fhirToObjectBoxTypes
      .replaceFirst('ObjectBox', '');
  if (officialClassName.startsWith('Condition')) {
    officialClassName = 'fhir.$officialClassName';
  }
  buffer
    ..writeln('\n  $officialClassName toFhir() {')
    ..writeln('    return $officialClassName(');

  for (final field in writableClass.fields) {
    final fieldName = field.name.fhirFieldToDartName;
    final fieldType = field.type.fhirToDartTypes;

    if (fieldName == 'id') {
      // Special handling for `id` field, converting to FhirString
      buffer.writeln(
        '      id: id?.toFhirString,',
      );
    } else if (field.isList) {
      final nullable =
          !field.isRequired && (field.type.isPrimitiveType || field.isEnum);

      // Handle lists with proper null handling
      buffer.writeln(
        '      $fieldName: $fieldName${nullable ? "?" : ""}.map((e) => ${_handleToFhir(field)}).toList(),',
      );
    } else if (field.isEnum) {
      if (field.isRequired) {
        buffer.writeln(
          '      $fieldName: $fieldType.fromString($fieldName),',
        );
      } else {
        final isCondition = className == 'Condition';
        buffer.writeln(
          '      $fieldName: $fieldName != null ? ${isCondition ? "fhir." : ""}$fieldType.fromString($fieldName!) : null,',
        );
      }
    } else if (field.type.isPrimitiveType ||
        field.name == 'id' ||
        field.type == 'http://hl7.org/fhirpath/System.String') {
      // Handle primitive types with appropriate extension usage
      buffer.writeln(
        '      $fieldName: $fieldName${_nullableHandling(field)}${_getPrimitiveExtension(fieldType)},',
      );
    } else {
      // Handle nested objects with optional access
      buffer.writeln(
        '      $fieldName: $fieldName.target${field.isRequired ? "!" : "?"}.toFhir(),',
      );
    }
  }

  buffer
    ..writeln('    );')
    ..writeln('  }');
}

/// Helper function for handling nullable fields properly.
String _nullableHandling(Field field) {
  return field.isRequired ? '' : '?';
}

/// Generates transformation logic for individual list elements.
String _handleToFhir(Field field) {
  if (field.isEnum) {
    return '${field.type.fhirToDartTypes}.fromString(e)';
  } else if (field.type.isPrimitiveType) {
    return 'e${_getPrimitiveExtension(field.type.fhirToDartTypes)}';
  } else {
    return 'e.toFhir()';
  }
}

/// Returns the correct extension for FHIR primitive types.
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
    case 'FhirInteger64':
      return '.toFhirInteger64';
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
    case 'FhirXhtml':
      return '.toFhirXhtml';
    case 'String':
      return '.toFhirString';
    default:
      return '';
  }
}

void generateExtensions(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final writableName = writableClass.className.fhirToDartTypes;
  buffer
    // Write extension header
    ..writeln('extension ${writableName}ToObjectBox on '
        '${writableName.toLowerCase().startsWith("condition") ? "fhir.$writableName" : writableName} {')

    // Generate the toObjectBox method
    ..writeln(
      '  ObjectBox$writableName toObjectBox() {',
    )
    ..writeln('    return ObjectBox$writableName(');

  // Loop through fields to map FHIR fields to ObjectBox fields
  for (final field in writableClass.fields) {
    if (field.name == 'id') {
      buffer.writeln('      id: id?.toString(),');
    } else {
      final fieldName = field.name.fhirFieldToDartName;
      final isRequired = field.isRequired;

      if (field.type.isPrimitiveType ||
          field.type == 'http://hl7.org/fhirpath/System.String' ||
          field.type == 'String' ||
          field.type == 'FhirString') {
        if (field.isList) {
          buffer.writeln(
            '      $fieldName: $fieldName${isRequired ? "" : "?"}.map((e) => '
            'e${field.type == "decimal" ? ".value" : ".toJson()"}).toList(),',
          );
        } else {
          buffer.writeln(
            '      $fieldName: $fieldName${isRequired ? "" : "?"}'
            '${field.type == "decimal" ? ".value" : ".toJson()"},',
          );
        }
      } else if (field.isEnum) {
        if (field.isList) {
          buffer.writeln(
            '      $fieldName: $fieldName${isRequired ? "" : "?"}.map((e) => e.toString()).toList(),',
          );
        } else {
          buffer.writeln('      $fieldName: $fieldName.toString(),');
        }
      } else {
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
    }
  }

  buffer
    ..writeln('    );')
    ..writeln('  }')
    ..writeln('}');
}

void _generateToJson(
  StringBuffer buffer,
  String className,
  WritableClass writableClass,
) {
  buffer
    ..writeln('\n  Map<String, dynamic> toJson() {')
    ..writeln('    return {');

  for (final field in writableClass.fields) {
    final fieldName = field.name.fhirFieldToDartName;

    if (field.isList) {
      final required = field.isRequired ||
          (!field.type.isPrimitiveType &&
              field.type != 'http://hl7.org/fhirpath/System.String' &&
              !field.isEnum);
      // Handle list fields with null check
      buffer.writeln(
        "      '$fieldName': $fieldName${required ? "" : "?"}.map((e) => ${_handleToJson(field)}).toList(),",
      );
    } else if (field.isEnum) {
      // Handle enums by converting to string
      buffer.writeln(
        "      '$fieldName': $fieldName${field.isRequired ? "" : "?"}.toString(),",
      );
    } else if (field.type.isPrimitiveType ||
        field.name == 'id' ||
        field.type == 'http://hl7.org/fhirpath/System.String') {
      // Handle primitive fields directly
      buffer.writeln(
        "      '$fieldName': $fieldName,",
      );
    } else {
      // Handle nested objects with optional access
      buffer.writeln(
        "      '$fieldName': $fieldName.target?.toJson(),",
      );
    }
  }

  buffer
    ..writeln('    };')
    ..writeln('  }');
}

/// Helper function to handle lists when generating JSON.
String _handleToJson(Field field) {
  if (field.isEnum) {
    return 'e.toString()';
  } else if (field.type.isPrimitiveType) {
    return 'e';
  } else {
    return 'e.toJson()';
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
      fileContent += '// ignore_for_file: public_member_api_docs\n\n';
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

const String resourceFile = '''
// ignore_for_file: public_member_api_docs

import 'package:fhir_r4/fhir_r4.dart';
import 'package:objectbox/objectbox.dart';

@Entity()
class ObjectBoxResource {
  @Id()
  int? dbId;

  @Transient()
  R4ResourceType? get resourceType => null;

  Resource toFhir() => throw UnimplementedError();

  Map<String, dynamic> toJson() => throw UnimplementedError();
}

extension ResourceToObjectBox on Resource {
  ObjectBoxResource toObjectBox() => ObjectBoxResource();
}
''';
