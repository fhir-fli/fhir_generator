// ignore_for_file: avoid_print
import 'package:fhir_generator/fhir_generator.dart';

/// Regenerates `search_parameter_types.dart` for one version, and nothing
/// else. `regen_db_search.dart` runs it too, but also rewrites the extractor,
/// which carries hand-fixes (generator-hand-fix-idiosyncrasies in the project
/// memory); this entry point exists so the types can be refreshed alone.
///
/// The field map is loaded first: the mime check resolves element paths
/// through it, and without it `contenttype` lost its `mime: true`.
void main(List<String> args) {
  final version = args.isNotEmpty ? args.first : 'r4';
  if (!['r4', 'r5', 'r6'].contains(version)) {
    print('Usage: dart run bin/regen_search_parameter_types.dart [r4|r5|r6]');
    return;
  }
  if (loadFieldMap(version) == 0) {
    print('ERROR: No resource types found.');
    return;
  }
  generateSearchParameterTypes(FhirVersionConfig(version: version));
}
