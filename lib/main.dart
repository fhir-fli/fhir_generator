import 'package:fhir_generator/fhir_generator.dart';

const String fhirVersion = 'fhir_r4';
const String fhirResourceType = 'R4ResourceType';
const bool objectBox = true;
const bool isar = false;
const String writeDirectory = '../fhir_r4';
const String objectBoxDirectory = '../fhir_ant/lib/src/object_box';

Future<void> main() async {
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
  // if (isar) {
  //   exportIsarFiles();
  // }
  deleteDirectories();
}
