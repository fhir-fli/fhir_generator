// ignore_for_file: avoid_print
import 'dart:io';

import 'package:fhir_generator/src/fhir_field_map_runtime.dart' as runtime;

/// Loads the generated `fhir_field_map.dart` of one version's core package
/// into the runtime field map the generators resolve paths against.
///
/// Every generator that resolves an element path needs this first:
/// `generateDbSearchParameters` for the extractor, and
/// `generateSearchParameterTypes` for the mime check, which resolves
/// `DocumentReference.content.attachment` to `Attachment` before asking
/// whether `Attachment.contentType` is bound to the mimetypes value set. An
/// entry point that skipped this (regen_search_parameter_types.dart on
/// 2026-09-06) silently dropped `mime: true` from `contenttype` and
/// `content-type`; the search test for `:below` on a mime type caught it.
///
/// Returns the number of resource types found; 0 means the map did not load.
int loadFieldMap(String version) {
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
      runtime.fhirFieldMap[typeName]![fieldName] = runtime.FhirField(
        isList,
        type,
      );
      fieldCount++;
    }
  }

  var resourceCount = 0;
  for (final entry in runtime.fhirFieldMap.entries) {
    if (entry.value.containsKey('meta')) resourceCount++;
  }
  print(
    '[$version] Loaded ${runtime.fhirFieldMap.length} types, $fieldCount '
    'fields, $resourceCount resource types',
  );
  return resourceCount;
}
