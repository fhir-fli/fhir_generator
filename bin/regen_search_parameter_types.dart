import 'package:fhir_generator/fhir_generator.dart';

/// Regenerates `search_parameter_types.dart` for one version, and nothing
/// else. `regen_db_search.dart` runs it too, but also rewrites the extractor,
/// which carries hand-fixes (generator-hand-fix-idiosyncrasies in the project
/// memory); this entry point exists so the types can be refreshed alone.
void main(List<String> args) {
  final version = args.isNotEmpty ? args.first : 'r4';
  if (!['r4', 'r5', 'r6'].contains(version)) {
    // ignore: avoid_print
    print('Usage: dart run bin/regen_search_parameter_types.dart [r4|r5|r6]');
    return;
  }
  generateSearchParameterTypes(FhirVersionConfig(version: version));
}
