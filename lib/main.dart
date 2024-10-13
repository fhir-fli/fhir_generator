import 'dart:io';

import 'package:args/args.dart';
import 'package:fhir_generator/fhir_generator.dart';

const String fhirVersion = 'fhir_r4';
const String fhirResourceType = 'R4ResourceType';
const bool objectBox = true;
const bool isar = false;
const String writeDirectory = '../fhir_r4';

Future<void> main(List<String> arguments) async {
  exitCode = 0; // Presume success
  final parser = ArgParser()
    ..addFlag('line-number', negatable: false, abbr: 'n');

  final argResults = parser.parse(arguments);
  final paths = argResults.rest;
  print('PATHS: $paths');
  final generator = Generator();
  await extract();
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
  if (isar) {
    exportIsarFiles();
  }
  deleteDirectories();
}
