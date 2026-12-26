class FhirVersionConfig {
  /// Creates a new configuration using only the version.
  /// Other values are computed automatically.
  FhirVersionConfig({this.version = 'r4'})
    : resourceType = '${version.toUpperCase()}ResourceType';

  final List<String> classNamesAdjusted = ['List', 'Endpoint', 'Group'];

  final List<String> directories = ['data_types', 'resource_types'];

  /// The FHIR version identifier. Defaults to 'r4'.
  final String version;

  /// Whether the MetadataResource base declares usage: R6 does
  /// (MetadataResource.usage, markdown); R5 does not (its MetadataResource
  /// snapshot in profiles-resources.json has no usage).
  bool get metadataResourceHasUsage => ['r6', 'fhir_r6'].contains(version);

  bool get hasMetadataResource =>
      ['r5', 'r6', 'fhir_r5', 'fhir_r6'].contains(version);

  /// The resource type, derived from the version.
  final String resourceType;

  /// The package name to be used in imports and references.
  String get packageName => 'fhir_$version';

  // ===== Extraction Paths =====

  /// Base path for FHIR source files.
  String get fhirPath => './$packageName';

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

  /// The directory where generated files will be written.
  String get writeDirectory => '../fhir_$version/packages/fhir_$version';

  /// Directory for generated FHIR model classes.
  String get fhirDirectory => '$writeDirectory/lib/src';

  /// Directory for generated search files.
  String get searchesDirectory =>
      '../fhir_$version/packages/fhir_${version}_at_rest/lib/src/searches';

  /// Base directory for generated test files.
  String get testDirectory => '$writeDirectory/test';

  /// Directory for generated test model files.
  String get testFhirDirectory => testDirectory;

  /// Directory for test asset files (e.g., JSON examples).
  String get testFhirAssetsDirectory => '$testDirectory/assets';

  /// Directory for writing Builder classes.
  String get builderDirectory => '${writeDirectory}_mapping/lib/src/builders';

  // ===== DB Search Parameter Output =====

  /// Directory for generated db search parameter code.
  String get dbSearchDirectory =>
      '../fhir_$version/packages/fhir_${version}_db/lib/src/search';

  /// Path to search-parameters.json from the FHIR definitions.
  String get dbSearchParametersJsonPath => searchParametersPath;
}
