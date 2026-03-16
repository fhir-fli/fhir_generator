import 'dart:io';
import 'package:fhir_generator/fhir_generator.dart';
import 'package:fhir_generator/src/fhir_field_map_runtime.dart' as runtime;

void main(List<String> args) {
  final version = args.isNotEmpty ? args.first : 'r4';
  if (!['r4', 'r5', 'r6'].contains(version)) {
    print('Usage: dart run bin/regen_db_search.dart [r4|r5|r6]');
    return;
  }

  final fieldMapFile = File(
    '../fhir_$version/packages/fhir_$version/lib/src/utils/fhir_field_map.dart',
  );
  final content = fieldMapFile.readAsStringSync();

  final typePattern = RegExp(r"'(\w+)': <String, FhirField>\{");
  final fieldPattern =
      RegExp(r"'(\w+)': const FhirField\((true|false), '(\w+)'\)");

  // Clear any previous state
  runtime.fhirFieldMap.clear();

  String? currentType;
  int fieldCount = 0;
  for (final line in content.split('\n')) {
    final typeMatch = typePattern.firstMatch(line);
    if (typeMatch != null) {
      currentType = typeMatch.group(1);
      runtime.fhirFieldMap[currentType!] = {};
      continue;
    }
    if (currentType != null) {
      final fieldMatch = fieldPattern.firstMatch(line);
      if (fieldMatch != null) {
        final fieldName = fieldMatch.group(1)!;
        final isList = fieldMatch.group(2) == 'true';
        final type = fieldMatch.group(3)!;
        runtime.fhirFieldMap[currentType]![fieldName] =
            runtime.FhirField(isList, type);
        fieldCount++;
      }
      if (line.trimRight() == '  },') {
        currentType = null;
      }
    }
  }

  print('[$version] Loaded ${runtime.fhirFieldMap.length} types, '
      '$fieldCount fields');

  var resourceCount = 0;
  for (final entry in runtime.fhirFieldMap.entries) {
    if (entry.value.containsKey('meta')) resourceCount++;
  }
  print('[$version] Resource types: $resourceCount');

  if (resourceCount == 0) {
    print('ERROR: No resource types found.');
    return;
  }

  final config = FhirVersionConfig(version: version);
  generateDbSearchParameters(config);
}
