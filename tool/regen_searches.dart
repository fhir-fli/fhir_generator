// Targeted regeneration of ONLY the fhir_r*_at_rest search classes
// (lib/src/searches/) for all three versions. Run from the fhir_generator
// root: `dart run tool/regen_searches.dart`. Requires the extracted
// definitions (fhir_r*/definitions.json/search-parameters.json).
import 'package:fhir_generator/fhir_generator.dart';

void main() {
  for (final v in ['r4', 'r5', 'r6']) {
    parseSearchParameters(FhirVersionConfig(version: v));
    // ignore: avoid_print
    print('regenerated searches for $v');
  }
}
