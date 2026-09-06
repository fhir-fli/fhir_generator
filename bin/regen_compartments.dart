import 'package:fhir_generator/fhir_generator.dart';

/// Regenerates `compartment_definitions.dart` for one version, and nothing
/// else. `regen_db_search.dart` runs it too, but that also rewrites the
/// 27k-line extractor, which carries hand-fixes (see
/// generator-hand-fix-idiosyncrasies in the project memory); this entry point
/// exists so the compartments can be refreshed on their own.
void main(List<String> args) {
  final version = args.isNotEmpty ? args.first : 'r4';
  if (!['r4', 'r5', 'r6'].contains(version)) {
    // ignore: avoid_print
    print('Usage: dart run bin/regen_compartments.dart [r4|r5|r6]');
    return;
  }
  generateCompartmentDefinitions(FhirVersionConfig(version: version));
}
