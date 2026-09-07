// ignore_for_file: avoid_print
import 'package:fhir_generator/fhir_generator.dart';

void main(List<String> args) {
  final version = args.isNotEmpty ? args.first : 'r4';
  if (!['r4', 'r5', 'r6'].contains(version)) {
    print('Usage: dart run bin/regen_db_search.dart [r4|r5|r6]');
    return;
  }
  if (loadFieldMap(version) == 0) {
    print('ERROR: No resource types found.');
    return;
  }
  final config = FhirVersionConfig(version: version);
  generateDbSearchParameters(config);
  generateSearchParameterTypes(config);
  generateCompartmentDefinitions(config);
}
