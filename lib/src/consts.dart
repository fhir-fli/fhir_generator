import 'package:fhir_generator/fhir_generator.dart';

// Paths and Directory Names for Generation
const String fhirPath = './fhir';
const String definitionsPathZip = '$fhirPath/definitions.json.zip';
const String definitionsPath = '$fhirPath/definitions.json';
const String examplesPathZip = '$fhirPath/examples-json.zip';
const String examplesPath = '$fhirPath/examples-json';
const String ndJsonExamplesPathZip = '$fhirPath/examples-ndjson.zip';
const String ndJsonExamplesPath = '$fhirPath/examples-ndjson';
const String fhirSchemaPath = '$definitionsPath/fhir.schema.json';
const String valueSetPath = '$definitionsPath/valuesets.json';
const String searchParametersPath = '$definitionsPath/search-parameters.json';
const String resourceProfilesPath = '$definitionsPath/profiles-resources.json';
const String typeProfilesPath = '$definitionsPath/profiles-types.json';
const String schemaPathZip = '$definitionsPath/fhir.schema.json.zip';

// Paths and Directory Names for Writing
const String codeDirectory = '$writeDirectory/lib/src';
const String fhirDirectory = '$codeDirectory/fhir';
const String searchesDirectory = '$codeDirectory/fhir_at_rest/searches';
const String testDirectory = '$writeDirectory/test/src';
const String testFhirDirectory = '$testDirectory/fhir';
const String testFhirAssetsDirectory = '$testFhirDirectory/assets';

// Paths and Directory Names for FHIR Ant
// const String fhirAntObDirectory = '$fhirAntDirectory/lib/data/objectbox';

// Lists for Configuration
const List<String> classNamesAdjusted = ['List', 'Endpoint', 'Group'];
const List<String> ignoredClasses = ['ExampleScenario_Instance'];
const List<String> enumNameOverlaps = ['propertytype'];
const List<String> directories = ['data_types', 'resource_types', 'enums'];
const List<String> noParameters = [
  'LinkageSearch',
  'VerificationResultSearch',
  'SearchLinkage',
  'SearchVerificationResult',
];
const List<String> moveTests = ['fivews.json', 'request.json'];

const List<String> badValueSets = <String>[
  'AccountTypes',
  'JurisdictionValueSet',
  'ProcedureCodesSNOMEDCT',
  'SNOMEDCTMedicationCodes',
  'SNOMEDCTBodyStructures',
  'SNOMEDCTRouteCodes',
  'SNOMEDCTClinicalFindings',
  'AllergyIntoleranceSubstanceProduct,ConditionAndNegationCodes',
  'SubstanceCode',
  'SNOMEDCTClinicalFindings',
  'EncounterReasonCodes',
  'AllSecurityLabels',
  'MimeTypes',
  'SNOMEDCTMorphologicAbnormalities',
  'CarePlanCategory',
  'CarePlanActivityOutcome',
  'CareTeamCategory',
  'ParticipantRoles',
  'ProcedurePerformerRoleCodes',
  'ICD10Codes',
  'FHIRDefinedType',
  'FHIRDeviceTypes',
  'ClinicalImpressionPrognosis',
  'DiseaseSymptomProcedure',
  'DiseaseStatus',
  'Therapy',
  'Interactant',
  'InteractionEffect',
  'InteractionManagement',
  'UndesirableEffectSymptom',
  'UndesirableEffectClassification',
  'FHIRDocumentTypeCodes',
  'ConditionStageEnum',
  'ManifestationAndSymptomCodes',
  'ConsentContentCodes',
  'ContractContentDerivationCodes',
  'ContractTypeCodes',
  'ContractSubtypeCodes',
  'ContractTermTypeCodes',
  'ContractTermSubtypeCodes',
  'ContractActionCodes',
  'ContractActorRoleCodes',
  'ContractSignerTypeCodes',
  'CoverageTypeAndSelfPayCodes',
  'DetectedIssueCategory',
  'DetectedIssueMitigationAction',
  'DeviceType',
  'DeviceMetricAndComponentTypes',
  'DiagnosticServiceSectionCodes',
  'LOINCDiagnosticReportCodes',
  'DocumentReferenceFormatCodeSet',
  'ConditionOutcomeCodes',
  'FlagCode',
  'LOINCCodes',
  'ProcedureReasonCodes',
  'VaccineAdministeredValueSet',
  'CountryValueSet',
  'InsurancePlanType',
  'BenefitCostApplicability',
  'MediaCollectionViewProjection',
  'SNOMEDCTFormCodes',
  'SNOMEDCTReasonMedicationNotGivenCodes',
  'SNOMEDCTAnatomicalStructureForAdministrationSiteCodes',
  'SNOMEDCTAdministrationMethodCodes',
  'SNOMEDCTDrugTherapyStatusCodes',
  'MessageEvent',
  'ENSEMBL',
  'FDAStandardSequence',
  'FDAMethod',
  'FoodTypeCodes',
  'DietCodes',
  'CategoriesOfNutritionProducts',
  'CodesForNutritionProductNutrients',
  'CodesForAllergenClasses',
  'CodesForProductCharacteristics',
  'ObservationInterpretationCodes',
  'ObservationMethods',
  'UCUMCodes',
  'PatientContactRelationship',
  'ProcedureNotPerformedReasonSNOMEDCT',
  'ProcedureDeviceActionCodes',
  'QuestionnaireQuestionCodes',
  'QuestionnaireAnswerCodes',
  'PatientRelationshipType',
  'SNOMEDCTMedicationAsNeededReasonCodes',
  'SpecimenProcessingProcedure',
  'SpecimenContainerEnum',
  'PreparePatient',
  'SubscriptionErrorCodes',
  'SubstanceCategoryCodes',
  'SNOMEDCTSupplyItem',
  'Need',
  'ValidationType',
  'ValidationProcess',
  'FailureAction',
  'PrimarySourceType',
  'VerificationresultCommunicationMethod',
  'ValidationStatus',
  'CanPushUpdates',
  'PushTypeAvailable',
  'SNOMEDCTAdditionalDosageInstructions',
  'Currencies',
  'ContextOfUseValueSet',
  'ResourceType',
  'ElementTypes',
];

const Map<String, String> primitiveTypeToDartType = <String, String>{
  'FhirBase64Binary': 'String',
  'FhirBoolean': 'bool',
  'FhirCanonical': 'Uri',
  'FhirCode': 'String',
  'FhirDateTime': 'DateTime',
  'FhirDate': 'DateTime',
  'FhirDecimal': 'double',
  'FhirId': 'String',
  'FhirInstant': 'DateTime',
  'FhirInteger': 'int',
  'FhirInteger64': 'BigInt',
  'FhirMarkdown': 'String',
  'FhirOid': 'String',
  'FhirPositiveInt': 'int',
  'FhirString': 'String',
  'FhirTime': 'String',
  'FhirUnsignedInt': 'int',
  'FhirUri': 'Uri',
  'FhirUrl': 'Uri',
  'FhirUuid': 'Uuid',
  'FhirXhtml': 'String',
};

const List<String> primitiveTypeToString = <String>[
  'FhirCanonical',
  'FhirDateTime',
  'FhirDate',
  'FhirInteger64',
  'FhirUri',
  'FhirUrl',
  'FhirUuid',
];
