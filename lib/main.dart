// ignore_for_file: avoid_print

import 'package:args/args.dart';
import 'package:fhir_generator/fhir_generator.dart';
import 'package:fhir_generator/src/write_builder_enums.dart';

Future<void> main(List<String> arguments) async {
  final argResults = ArgParser().parse(arguments);
  if (argResults.arguments.isEmpty) {
    print('No arguments provided');
    return;
  }
  if (!['r4', 'r5', 'r6'].contains(argResults.arguments.first.toLowerCase())) {
    print('Invalid argument provided');
    return;
  }
  final config = FhirVersionConfig(
    version: argResults.arguments.first.toLowerCase(),
  );

  // Remove this line - bash script handles extraction now
  // await extractFhirResources(config);

  print('Processing extracted files');
  exampleFiles(config);
  ndExampleFiles(config);
  fixBrokenFiles(config);

  generateClasses(config);
  finalizeExports(config);
}

void generateClasses(FhirVersionConfig config) {
  final generator =
      Generator()
        ..addCodesAndVs(
          codesAndValueSets(
            config.valueSetPath,
            config.examplesPath,
            config.ndJsonExamplesPath,
          ),
        )
        ..addNames(populateNameMap(config.fhirSchemaPath));
  print('Classes and ValueSets added');
  classesFromStructureDefinitions(generator, config);
  writeEnums(generator, config);
  writeBuilderEnums(generator, config);
  print('Enums written');
  generateResourceUtils(config);
  print('Resource utils generated');
  parseSearchParameters(config);
  print('Search parameters parsed');
  generateDbSearchParameters(config);
  // The other two files bin/regen_db_search.dart writes, so a full run
  // refreshes every generated file under fhir_rN_db/lib/src/search.
  generateSearchParameterTypes(config);
  generateCompartmentDefinitions(config);
  print('DB search parameters generated');
  generateTypeHierarchy(config);
  print('Type hierarchy generated');
}

void finalizeExports(FhirVersionConfig config) {
  exportFiles(config);
  deleteDirectories(config);
  print('Export and cleanup complete');
}
