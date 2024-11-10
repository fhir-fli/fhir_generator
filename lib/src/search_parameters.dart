import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/fhir_generator.dart';
import 'package:fhir_r4/fhir_r4.dart';

void main() {
  final bundleFile =
      File('fhir/search-parameters.json'); // Update with actual path
  final bundleContent =
      jsonDecode(bundleFile.readAsStringSync()) as Map<String, dynamic>;

  final requiredClasses = extractRequiredClasses(bundleContent);

  // Print out the fields for each class
  requiredClasses
      .forEach((String resourceType, Map<String, Set<String>> fields) {
    print('$resourceType:');
    fields.forEach((String classType, Set<String> classFields) {
      print('  $classType: ${classFields.join(', ')}');
    });
  });
}

/// Represents a FHIR Field with additional metadata for list and type
class FhirField {
  const FhirField(this.isList, this.type);

  final bool isList;
  final String type;
}

/// Extracts required classes and fields for each resource type based on SearchParameter expressions
Map<String, Map<String, Set<String>>> extractRequiredClasses(
    Map<String, dynamic> bundle,) {
  final requiredClasses = <String, Map<String, Set<String>>>{};

  final entries = bundle['entry'] as List<dynamic>;
  for (final entry in entries) {
    final searchParameter = entry['resource'] as Map<String, dynamic>;
    final base = searchParameter['base'] as List<dynamic>?;
    final expression = searchParameter['expression'] as String?;

    if (base != null && expression != null) {
      for (final dynamic resourceType in base) {
        final resourceTypeStr = resourceType as String;
        final fieldHierarchy = parseExpression(resourceTypeStr, expression)
          ..forEach((String classType, Set<String> classFields) {
            requiredClasses
                .putIfAbsent(resourceTypeStr, () => <String, Set<String>>{})
                .putIfAbsent(classType, () => <String>{})
                .addAll(classFields);
          });
      }
    }
  }

  return requiredClasses;
}

/// Parses an expression to identify all required fields for each class in the path
Map<String, Set<String>> parseExpression(
    String resourceType, String expression,) {
  final fieldHierarchy = <String, Set<String>>{};

  // Split by `|` to handle alternate paths separately
  final paths = expression.split('|').map((e) => e.trim()).toList();
  for (final path in paths) {
    final parsedPath = parsePath(path);
    fieldHierarchy.addAll(resolveFields(resourceType, parsedPath));
  }

  return fieldHierarchy;
}

/// Parses an individual path expression to remove `where` clauses and handle polymorphic `as` types
String parsePath(String path) {
  // Remove `.where(...)` clauses
  final sanitizedPath = path.replaceAll(RegExp(r'\.where\(.*?\)'), '');

  // Replace `(Field as Type)` with `FieldType`
  final polymorphicRegex = RegExp(r'\((.*?) as (.*?)\)');
  return sanitizedPath.replaceAllMapped(polymorphicRegex, (match) {
    final field = match.group(1);
    final type = match.group(2);
    return '$field${type?.replaceFirst(type[0], type[0].toUpperCase())}';
  });
}

/// Recursively resolves a parsed path, mapping required fields to each class in the path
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
      // Add the current field to the appropriate class in the hierarchy
      fieldHierarchy
          .putIfAbsent(currentType, () => <String>{})
          .add(currentPart);

      // Update current type to the field type if it exists in the map, else stop
      currentType =
          fhirFieldMap.containsKey(fhirField.type) ? fhirField.type : null;
    } else {
      break;
    }
  }

  return fieldHierarchy;
}
