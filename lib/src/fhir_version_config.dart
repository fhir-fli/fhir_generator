class FhirVersionConfig {
  /// Creates a new configuration using only the version.
  /// Other values are computed automatically.
  FhirVersionConfig({this.version = 'r4'})
      : resourceType = '${version.toUpperCase()}ResourceType',
        writeDirectory = '../fhir_$version',
        packageName = 'fhir_$version';

  final List<String> classNamesAdjusted = ['List', 'Endpoint', 'Group'];

  final List<String> directories = ['data_types', 'resource_types'];

  /// The FHIR version identifier. Defaults to 'r4'.
  final String version;

  /// The resource type, derived from the version.
  late final String resourceType;

  /// The directory where generated files will be written.
  late final String writeDirectory;

  /// The package name to be used in imports and references.
  late final String packageName;

  // ===== Extraction Paths =====

  /// Base path for FHIR source files.
  String get fhirPath => './fhir';

  /// Path to the zipped definitions file.
  String get definitionsPathZip => '$fhirPath/definitions.json.zip';

  /// Path to the extracted definitions.
  String get definitionsPath => '$fhirPath/definitions.json';

  /// Path to the zipped examples JSON file.
  String get examplesPathZip => '$fhirPath/examples-json.zip';

  /// Path to the extracted examples JSON directory.
  String get examplesPath => '$fhirPath/examples-json';

  /// Path to the zipped ndjson examples file.
  String get ndJsonExamplesPathZip => '$fhirPath/examples-ndjson.zip';

  /// Path to the extracted ndjson examples directory.
  String get ndJsonExamplesPath => '$fhirPath/examples-ndjson';

  /// Path to the FHIR schema file inside the definitions.
  String get fhirSchemaPath => '$definitionsPath/fhir.schema.json';

  /// Path to the ValueSets JSON file.
  String get valueSetPath => '$definitionsPath/valuesets.json';

  /// Path to the Search Parameters JSON file.
  String get searchParametersPath => '$definitionsPath/search-parameters.json';

  /// Path to the resource profiles JSON file.
  String get resourceProfilesPath => '$definitionsPath/profiles-resources.json';

  /// Path to the type profiles JSON file.
  String get typeProfilesPath => '$definitionsPath/profiles-types.json';

  /// Path to the zipped FHIR schema file.
  String get schemaPathZip => '$definitionsPath/fhir.schema.json.zip';

  // ===== Output Directories =====

  /// Base directory for generated source code.
  String get codeDirectory => '$writeDirectory/lib/src';

  /// Directory for generated FHIR model classes.
  String get fhirDirectory => '$codeDirectory/models';

  /// Directory for generated search files.
  String get searchesDirectory => '$codeDirectory/rest/searches';

  /// Base directory for generated test files.
  String get testDirectory => '$writeDirectory/test/src';

  /// Directory for generated test model files.
  String get testFhirDirectory => '$testDirectory/models';

  /// Directory for test asset files (e.g., JSON examples).
  String get testFhirAssetsDirectory => '$testFhirDirectory/assets';
}
