// ignore_for_file: avoid_print

import 'package:args/args.dart';
import 'package:fhir_generator/fhir_generator.dart';
import 'package:fhir_generator/src/fhir_version_config.dart';

Future<void> main(List<String> arguments) async {
  ArgResults argResults = ArgParser().parse(arguments);
  if (argResults.arguments.isEmpty) {
    print('No arguments provided');
    return;
  }
  if (!['r4', 'r5', 'r6'].contains(argResults.arguments.first.toLowerCase())) {
    print('Invalid argument provided');
    return;
  }
  final config =
      FhirVersionConfig(version: argResults.arguments.first.toLowerCase());
  await extractFhirResources(config);
  generateClasses(config);
  finalizeExports(config);
}

void generateClasses(FhirVersionConfig config) {
  final generator = Generator()
    ..addCodesAndVs(
      codesAndValueSets(
          config.valueSetPath, config.examplesPath, config.ndJsonExamplesPath),
    )
    ..addNames(populateNameMap(config.fhirSchemaPath));
  print('Classes and ValueSets added');
  final enumMap = classesFromStructureDefinitions(generator, config);
  writeEnums(generator, config);
  print('Enums written');
  writePolymorphicEnum(enumMap, generator, config.fhirDirectory);
  generateResourceUtils(config);
  print('Resource utils generated');
  parseSearchParameters(config);
  print('Search parameters parsed');
}

void finalizeExports(FhirVersionConfig config) {
  exportFiles(config);
  deleteDirectories(config);
  print('Export and cleanup complete');
}
