import 'package:fhir_generator/fhir_generator.dart';

/// Regenerates `resource_element_summary.dart` for one version: which
/// top-level elements of each resource are summary, mandatory and modifier
/// elements (search.html 3.1.1.5.8 and 3.1.1.5.9).
void main(List<String> args) {
  final version = args.isNotEmpty ? args.first : 'r4';
  if (!['r4', 'r5', 'r6'].contains(version)) {
    // ignore: avoid_print
    print('Usage: dart run bin/regen_element_summary.dart [r4|r5|r6]');
    return;
  }
  generateElementSummary(FhirVersionConfig(version: version));
}
