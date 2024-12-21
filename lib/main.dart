// ignore_for_file: avoid_print

import 'package:fhir_generator/fhir_generator.dart';
import 'package:fhir_generator/src/export.dart';
// import 'package:fhir_generator/terminologies/loinc.dart';
// import 'package:fhir_generator/terminologies/snomed.dart';

const String fhirVersion = 'fhir_r4';
const String fhirResourceType = 'R4ResourceType';
const String writeDirectory = '../fhir_r4';
// const String fhirAntDirectory = '../fhir_ant';

/// Snomed GPS: https://www.snomed.org/gps
/// Snomed CT US: https://uts.nlm.nih.gov/uts/
/// Loinc: https://loinc.org/downloads/
/// RxNorm: https://www.nlm.nih.gov/research/umls/rxnorm/docs/rxnormfiles.html

Future<void> main() async {
  await processTerminologies();
  await extractFhirResources();
  generateClasses();
  finalizeExports();
}

Future<void> processTerminologies() async {
  // Add Snomed and LOINC processing here
  print('Terminologies processed');
}

Future<void> extractFhirResources() async {
  await extract();
  print('FHIR extracted');
  moveTerminologies();
  print('Terminologies moved');
}

void generateClasses() {
  final generator = Generator()
    ..addCodesAndVs(
      codesAndValueSets(valueSetPath, examplesPath, ndJsonExamplesPath),
    )
    ..addNames(populateNameMap(fhirSchemaPath));
  print('Classes and ValueSets added');
  final enumMap = classesFromStructureDefinitions(generator);
  print('EnumMap: $enumMap');
  print('Classes generated');
  writeEnums(generator);
  print('Enums written');
  writePolymorphicEnum(enumMap, generator);
  generateResourceUtils();
  print('Resource utils generated');
  parseSearchParameters();
  print('Search parameters parsed');
}

void finalizeExports() {
  exportFiles();
  deleteDirectories();
  print('Export and cleanup complete');
}
