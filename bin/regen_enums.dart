// ignore_for_file: avoid_print
import 'package:fhir_generator/fhir_generator.dart';
import 'package:fhir_generator/src/write_builder_enums.dart';

/// Regenerates the enum classes (and their Builder twins) for one version,
/// nothing else. Needs the version's definitions extracted under
/// `fhir_<version>/`, as generate.sh leaves them.
void main(List<String> args) {
  final version = args.isNotEmpty ? args.first : 'r4';
  if (!['r4', 'r5', 'r6'].contains(version)) {
    print('Usage: dart run bin/regen_enums.dart [r4|r5|r6]');
    return;
  }
  final config = FhirVersionConfig(version: version);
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
  registerBoundValueSets(generator, config);
  print('${generator.valueSets.length} bound value sets');
  writeEnums(generator, config);
  writeBuilderEnums(generator, config);
  print('Enums written for $version');
}
