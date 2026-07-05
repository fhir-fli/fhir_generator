// ignore_for_file: avoid_print

import 'package:fhir_generator/fhir_generator.dart';

/// Regenerates only `lib/src/utils/fhir_type_hierarchy.dart` in the core
/// package(s), from the already-extracted profiles-types.json /
/// profiles-resources.json — without running the full class generator.
void main(List<String> args) {
  final versions = args.isNotEmpty ? args : ['r4', 'r5', 'r6'];
  for (final version in versions) {
    if (!['r4', 'r5', 'r6'].contains(version)) {
      print('Usage: dart run bin/regen_type_hierarchy.dart [r4|r5|r6]...');
      return;
    }
  }
  for (final version in versions) {
    generateTypeHierarchy(FhirVersionConfig(version: version));
  }
}
