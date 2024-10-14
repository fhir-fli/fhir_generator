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

  File('$objectBoxDirectory/resource.dart').writeAsStringSync("""
// ignore_for_file: public_member_api_docs

import 'package:objectbox/objectbox.dart';

@Entity()
class ObjectBoxResource {
  @Id()
  int? dbId;
}""");

  File('$objectBoxDirectory/element.dart').writeAsStringSync('''
// ignore_for_file: public_member_api_docs

import 'package:fhir_ant/object_box/object_box.dart';
import 'package:objectbox/objectbox.dart';

@Entity()
class ObjectBoxElement {
  ObjectBoxElement({
    this.id,
    List<ObjectBoxFhirExtension>? extension_,
    }){
    this.extension_.addAll(extension_ ?? []);
    }

  @Id()
  int? dbId;
  String? id;
  ToMany<ObjectBoxFhirExtension> extension_ = ToMany<ObjectBoxFhirExtension>();
  }''');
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
    buffer
      ..writeln('  }\n')
      ..writeln('  @Id() int? dbId;');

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
    _generateTransformFunctions(buffer, writableClass);

    // Close class
    buffer.writeln('}');

    // Write to a separate file per class
    final fileName = _writeToFile(buffer, className, 'object_box');
    if (fileName.isNotEmpty) {
      exportFile.add("export '$fileName';\n");
    }
  });
}

void _generateTransformFunctions(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final className = writableClass.className;

  // Extension from FHIR to ObjectBox
  buffer
    ..writeln('extension FhirToObjectBox on $className {')
    ..writeln('  ObjectBox$className toObjectBox() {')
    ..writeln('    return ObjectBox$className(');
  for (final field in writableClass.fields) {
    final fieldName = field.name.fhirFieldToDartName;
    buffer.writeln('      $fieldName: $fieldName,');
  }
  buffer
    ..writeln('    );')
    ..writeln('  }')
    ..writeln('}')

    // Extension from ObjectBox to FHIR
    ..writeln('extension ObjectBoxToFhir on ObjectBox$className {')
    ..writeln('  $className toFhir() {')
    ..writeln('    return $className(');
  for (final field in writableClass.fields) {
    final fieldName = field.name.fhirFieldToDartName;
    buffer.writeln('      $fieldName: $fieldName,');
  }
  buffer
    ..writeln('    );')
    ..writeln('  }')
    ..writeln('}');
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
