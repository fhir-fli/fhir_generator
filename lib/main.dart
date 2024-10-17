import 'package:fhir_generator/fhir_generator.dart';
import 'package:fhir_generator/terminologies/etl_terminology.dart';

const String fhirVersion = 'fhir_r4';
const String fhirResourceType = 'R4ResourceType';
const bool objectBox = false;
const bool isar = false;
const String writeDirectory = '../fhir_r4';
const String fhirAntDirectory = '../fhir_ant';
const String objectBoxDirectory = '$fhirAntDirectory/lib';

Future<void> main() async {
  await processSnomedGps();
  // final generator = Generator();
  // await extract();
  // if (objectBox) {
  //   prepareObjectBox();
  // }
  // if (isar) {
  //   prepareIsar();
  // }
  // generator
  //   ..addCodesAndVs(codesAndValueSets(valueSetPath))
  //   ..addNames(populateNameMap(fhirSchemaPath));
  // classesFromStructureDefinitions(generator);
  // exportFiles();
  // writeEnums(generator);
  // generateResourceUtils();
  // parseSearchParameters();
  // if (objectBox) {
  //   exportObjectBoxFiles();
  // }
  // simpleObjectBox();
  // if (isar) {
  //   exportIsarFiles();
  // }
  // deleteDirectories();
}
