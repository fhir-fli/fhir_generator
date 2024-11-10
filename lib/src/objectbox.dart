// ignore_for_file: lines_longer_than_80_chars, missing_whitespace_between_adjacent_strings

import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/fhir_generator.dart';
import 'package:fhir_r4/fhir_r4.dart';

StringBuffer generateObjectBoxBuffer(
  Map<String, WritableClass> classes,
) {
  final buffer = StringBuffer()
    ..writelnIf(
      condition: classes.keys.first.isResource,
      content: "import 'dart:convert';",
    )
    ..writeln("import 'package:fhir_ant/fhir_ant.dart' as fhir_ant;")
    ..writelnIf(
      condition: classes.keys.first.isResource,
      content: "import 'package:fhir_r4/fhir_r4.dart' as fhir;",
    )
    ..writeln("import 'package:objectbox/objectbox.dart';");

  for (final writableClass in classes.values) {
    _writeClassHeader(buffer, writableClass);
    _writeConstructor(buffer, writableClass);
    _writeFromJson(buffer, writableClass);
    _writeFields(buffer, writableClass);
    _writeClassFooter(buffer, writableClass);
  }

  return buffer;
}

void _writeClassHeader(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final writableName = writableClass.dartName;

  final formattedComment = formatComment(writableClass.comment);
  buffer
    ..writeln('/// [ObjectBox$writableName]\n$formattedComment')
    ..writeln('@Entity()');

  final extendsClause = writableClass.extendsObClause;
  buffer.writeln('class ObjectBox$writableName $extendsClause {');
}

void _writeFields(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  // Add dbId as the primary key if it’s a resource
  if (writableClass.isResource) {
    buffer
      ..writeln('/// Auto-incrementing ID for ObjectBox.')
      ..writeln('@Id()')
      ..writeln('int? dbId;')
      ..writeln()
      ..writeln('/// FHIR resource ID')
      ..writeln('@override')
      ..writeln('@Index()')
      ..writeln('  // ignore: overridden_fields')
      ..writeln('final String id;')
      ..writeln()
      ..writeln('/// Date the resource was last updated')
      ..writeln('@override')
      ..writeln('@Property(type: PropertyType.date)')
      ..writeln('  // ignore: overridden_fields')
      ..writeln('final DateTime lastUpdated;')
      ..writeln()
      ..writeln('/// JSON representation of the resource')
      ..writeln('@override')
      ..writeln('final String resource;');
  }

  for (final field in writableClass.fields) {
    if (field.isEnum ||
        field.isPrimitiveType &&
            !(writableClass.isResource && field.dartName == 'id')) {
      final thisType = field.isEnum ? 'String' : field.objectBoxType;
      final fieldDeclaration = field.isList
          ? 'List<$thisType>?'
          : '$thisType${field.isRequired ? '' : '?'}';

      // Format field comment
      final formattedComment = formatComment(field.comment);

      buffer
        ..writeln('/// [${field.dartName}] \n$formattedComment')
        ..writeln('final $fieldDeclaration ${field.dartName};');
    }
  }
}

void _writeConstructor(StringBuffer buffer, WritableClass writableClass) {
  final writableName = writableClass.dartName;

  buffer.writeln('/// Primary constructor for ObjectBox$writableName');

  // Determine if there are any fields to include in the constructor
  final hasFields = writableClass.isResource ||
      writableClass.fields.any(
        (field) =>
            field.isEnum ||
            (field.isPrimitiveType &&
                !(writableClass.isResource && field.dartName == 'id')),
      );

  // Start the constructor with `{` only if there are fields
  if (hasFields) {
    buffer.writeln('ObjectBox$writableName({');

    // Required resource fields, if applicable
    if (writableClass.isResource) {
      buffer.writeln(
        'required this.id, required this.lastUpdated, required this.resource,',
      );
    }

    // Add each field as a parameter
    for (final field in writableClass.fields) {
      if (field.isEnum ||
          (field.isPrimitiveType &&
              !(writableClass.isResource && field.dartName == 'id'))) {
        buffer.writeln(
          '    ${field.isRequired ? 'required ' : ''}this.${field.dartName},',
        );
      }
    }

    // Close constructor with braces
    buffer.writeln('})\n');
  } else {
    // If there are no fields, use a simple constructor without braces
    buffer.writeln('ObjectBox$writableName()\n');
  }

  if (writableClass.isResource) {
    buffer.writeln(
      '    : super(id: id, lastUpdated: lastUpdated, resource: resource)',
    );
  }

  buffer.writeln(';');
}

void _writeFromJson(StringBuffer buffer, WritableClass writableClass) {
  final writableName = writableClass.dartName;

  buffer
    ..writeln(
      '/// Factory constructor that accepts [Map<String, dynamic>] as an argument',
    )
    ..writeln(
      'factory ObjectBox$writableName.fromJson(Map<String, dynamic> json) {',
    )
    ..writelnIf(
      condition: writableClass.isResource,
      content: 'json..ensureId()..ensureMeta();',
    )
    ..writeln('return ObjectBox$writableName(')
    ..writelnIf(
      condition: writableClass.isResource,
      content: "id: json['id'] as String,",
    )
    ..writelnIf(
      condition: writableClass.isResource,
      content:
          "      lastUpdated: DateTime.parse((json['meta'] as Map<String, dynamic>)['lastUpdated'] as String),",
    )
    ..writelnIf(
      condition: writableClass.isResource,
      content: 'resource: jsonEncode(json),',
    );

  for (final field in writableClass.fields) {
    if (field.isEnum || field.isPrimitiveType) {
      final fieldName = field.dartName;
      final jsonFieldName = fieldName.endsWith('_')
          ? fieldName.substring(0, fieldName.length - 1)
          : fieldName;

      if (fieldName == 'id') continue;
      final thisType = field.isEnum ? 'String' : field.objectBoxType;

      if (field.isList) {
        buffer.writeln(
          "$fieldName: (json['$jsonFieldName'] as List<$thisType>?)?.map((e) => e as $thisType).toList(),",
        );
      } else {
        buffer.writeln(
          "$fieldName: json['$jsonFieldName'] as $thisType${field.isRequired ? '' : '?'},",
        );
      }
    }
  }

  buffer.writeln(');');
  buffer.writeln('}');
}

void _writeClassFooter(StringBuffer buffer, WritableClass writableClass) {
  buffer.writeln('}');
}

/// Reads a FHIR bundle and extracts required classes and fields based on
/// SearchParameter expressions.
/// Provide the bundle JSON content as input and receive the structured data
/// for generating code.
Map<String, Map<String, Set<String>>> extractRequiredClassesAndFieldsFromFile(
  String filePath,
) {
  final bundleFile = File(filePath);
  final bundleContent =
      jsonDecode(bundleFile.readAsStringSync()) as Map<String, dynamic>;
  return extractRequiredClassesAndFields(bundleContent);
}

/// Extracts required classes and fields for each resource type based on
/// SearchParameter expressions
Map<String, Map<String, Set<String>>> extractRequiredClassesAndFields(
  Map<String, dynamic> bundle,
) {
  final requiredClassesAndFields = <String, Map<String, Set<String>>>{};

  final entries = bundle['entry'] as List<dynamic>;
  for (final entry in entries) {
    final searchParameter =
        (entry as Map<String, dynamic>)['resource'] as Map<String, dynamic>;
    final base = searchParameter['base'] as List<dynamic>?;
    final expression = searchParameter['expression'] as String?;

    if (base != null && expression != null) {
      for (final dynamic resourceType in base) {
        final resourceTypeStr = resourceType as String;
        parseExpression(resourceTypeStr, expression)
            .forEach((String classType, Set<String> classFields) {
          requiredClassesAndFields
              .putIfAbsent(resourceTypeStr, () => <String, Set<String>>{})
              .putIfAbsent(classType, () => <String>{})
              .addAll(classFields);
        });
      }
    }
  }

  return requiredClassesAndFields;
}

/// Parses an expression to identify all required fields for each class in the
/// path
Map<String, Set<String>> parseExpression(
  String resourceType,
  String expression,
) {
  final fieldHierarchy = <String, Set<String>>{};

  final paths = expression.split('|').map((e) => e.trim()).toList();
  for (final path in paths) {
    final parsedPath = parsePath(path);
    fieldHierarchy.addAll(resolveFields(resourceType, parsedPath));
  }

  return fieldHierarchy;
}

/// Parses an individual path expression to remove `where` clauses and handle
/// polymorphic `as` types
String parsePath(String path) {
  final sanitizedPath = path.replaceAll(RegExp(r'\.where\(.*?\)'), '');
  final polymorphicRegex = RegExp(r'\((.*?) as (.*?)\)');
  return sanitizedPath.replaceAllMapped(polymorphicRegex, (match) {
    final field = match.group(1);
    final type = match.group(2);
    return '$field${type?.replaceFirst(type[0], type[0].toUpperCase())}';
  });
}

/// Recursively resolves a parsed path, mapping required fields to each class
/// in the path
Map<String, Set<String>> resolveFields(String resourceType, String path) {
  final parts = path.split('.')..removeAt(0);
  final fieldHierarchy = <String, Set<String>>{};

  String? currentType = resourceType.fhirToDartTypes;
  for (final part in parts) {
    final currentPart = part.fhirToDartTypes;

    if (currentType == null || !fhirFieldMap.containsKey(currentType)) {
      break;
    }

    final fieldMap = fhirFieldMap[currentType];
    final fhirField = fieldMap?[currentPart];

    if (fhirField != null) {
      fieldHierarchy
          .putIfAbsent(currentType, () => <String>{})
          .add(currentPart);
      currentType =
          fhirFieldMap.containsKey(fhirField.type) ? fhirField.type : null;
    } else {
      break;
    }
  }

  return fieldHierarchy;
}
