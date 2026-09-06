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
  // Tolerant of line wrapping. `dart format` breaks the longer entries across
  // lines, and a single-line pattern silently could not see 208 of the 17,071
  // fields in the R4 map — enough to lose whole search parameters, because a
  // field the loader cannot see makes the accessor compiler throw
  // "Field not found".
  final fieldPattern = RegExp(
    r"'(\w+)':\s*const FhirField\(\s*(true|false),\s*'(\w+)',?\s*\)",
    multiLine: true,
  );

  // Clear any previous state
  runtime.fhirFieldMap.clear();

  // Split into per-type blocks first, then scan each block whole, so an entry
  // wrapped across lines is still found.
  var fieldCount = 0;
  final typeMatches = typePattern.allMatches(content).toList();
  for (var i = 0; i < typeMatches.length; i++) {
    final typeName = typeMatches[i].group(1)!;
    final blockStart = typeMatches[i].end;
    final blockEnd =
        i + 1 < typeMatches.length ? typeMatches[i + 1].start : content.length;
    final block = content.substring(blockStart, blockEnd);

    runtime.fhirFieldMap[typeName] = {};
    for (final fieldMatch in fieldPattern.allMatches(block)) {
      final fieldName = fieldMatch.group(1)!;
      final isList = fieldMatch.group(2) == 'true';
      final type = fieldMatch.group(3)!;
      runtime.fhirFieldMap[typeName]![fieldName] =
          runtime.FhirField(isList, type);
      fieldCount++;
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
  generateSearchParameterTypes(config);
  generateCompartmentDefinitions(config);
}
