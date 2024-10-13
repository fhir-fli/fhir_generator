import 'package:fhir_generator/fhir_generator.dart';

const String fhirVersion = 'fhir_r4';
const String fhirResourceType = 'R4ResourceType';
const bool objectBox = true;
const bool isar = false;
const String writeDirectory = '../fhir_r4';

Future<void> main() async {
  final generator = Generator();
  await extract();
  prepareObjectBox();
  prepareIsar();
  generator
    ..addCodesAndVs(codesAndValueSets(valueSetPath))
    ..addNames(populateNameMap(fhirSchemaPath));
  classesFromStructureDefinitions(generator);
  exportFiles();
  writeEnums(generator);
  generateResourceUtils();
  parseSearchParameters();
  exportObjectBoxFiles();
  exportIsarFiles();
  deleteDirectories();
}
