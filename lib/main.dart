// ignore_for_file: avoid_print

import 'package:fhir_generator/fhir_generator.dart';
import 'package:fhir_generator/src/hive.dart';
import 'package:fhir_generator/terminologies/loinc.dart';
import 'package:fhir_generator/terminologies/snomed.dart';

import 'package:fhir_generator/src/drift.dart';

const String fhirVersion = 'fhir_r4';
const String fhirResourceType = 'R4ResourceType';
const String writeDirectory = '../fhir_r4';
const String fhirAntDirectory = '../fhir_ant';
const String objectBoxDirectory = '$fhirAntDirectory/lib/data';
const String isarDirectory = '$fhirAntDirectory/lib/data';
const String driftDirectory = '$fhirAntDirectory/lib/data';
const String hiveDirectory = '$fhirAntDirectory/lib/data';

/// Snomed GPS: https://www.snomed.org/gps
/// Snomed CT US: https://uts.nlm.nih.gov/uts/
/// Loinc: https://loinc.org/downloads/
/// RxNorm: https://www.nlm.nih.gov/research/umls/rxnorm/docs/rxnormfiles.html

Future<void> main() async {
  // await processSnomedGps();
  print('Snomed GPS processed');
  // await processLoincData();
  print('Loinc processed');
  final generator = Generator();
  await extract();
  print('FHIR extracted');
  moveTerminologies();
  print('Terminologies moved');

  generator
    ..addCodesAndVs(
      codesAndValueSets(
        valueSetPath,
        examplesPath,
        ndJsonExamplesPath,
      ),
    )
    ..addNames(populateNameMap(fhirSchemaPath));
  print('Codes and ValueSets added');
  classesFromStructureDefinitions(generator);
  print('Classes from StructureDefinitions added');
  exportFiles();
  print('Files exported');
  writeEnums(generator);
  print('Enums written');
  generateResourceUtils();
  print('Resource utils generated');
  parseSearchParameters();
  print('Search parameters parsed');
  simpleObjectBox();
  print('ObjectBox generated');
  print('Files exported');
  deleteDirectories();
  print('Directories deleted');
}
