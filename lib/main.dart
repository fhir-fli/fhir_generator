import 'package:fhir_generator/fhir_generator.dart';
import 'package:fhir_generator/terminologies/loinc.dart';
import 'package:fhir_generator/terminologies/snomed.dart';

const String fhirVersion = 'fhir_r4';
const String fhirResourceType = 'R4ResourceType';
const bool objectBox = false;
const bool isar = false;
const String writeDirectory = '../fhir_r4';
const String fhirAntDirectory = '../fhir_ant';
const String objectBoxDirectory = '$fhirAntDirectory/lib';

/// Snomed GPS: https://www.snomed.org/gps
/// Snomed CT US: https://uts.nlm.nih.gov/uts/
/// Loinc: https://loinc.org/downloads/
/// RxNorm: https://www.nlm.nih.gov/research/umls/rxnorm/docs/rxnormfiles.html

Future<void> main() async {
  await processSnomedGps();
  await processLoincData();
  final generator = Generator();
  await extract();
  moveTerminologies();
  if (objectBox) {
    prepareObjectBox();
  }
  if (isar) {
    prepareIsar();
  }
  generator
    ..addCodesAndVs(codesAndValueSets(valueSetPath))
    ..addNames(populateNameMap(fhirSchemaPath));
  classesFromStructureDefinitions(generator);
  exportFiles();
  writeEnums(generator);
  generateResourceUtils();
  parseSearchParameters();
  if (objectBox) {
    exportObjectBoxFiles();
  }
  // simpleObjectBox();
  if (isar) {
    exportIsarFiles();
  }
  deleteDirectories();
}
