import 'package:fhir_generator/fhir_generator.dart';
import 'package:test/test.dart';

/// Regression tests for the ValueSet-derived enum-name casing fix
/// (fhir_r4 issue #34): HL7 spec data sometimes writes multi-word type
/// names as single lowercase tokens (`medicationrequest-status`), which
/// must be restored to canonical casing (`MedicationRequestStatus`).
void main() {
  // A nameMap as populateNameMap builds it: schema definition keys,
  // lowercased with underscores stripped, mapped to the original key.
  final nameMap = <String, String>{
    'medicationrequest': 'MedicationRequest',
    'medicationrequestdispenserequest': 'MedicationRequest_DispenseRequest',
    'messageheader': 'MessageHeader',
    'messageheaderresponse': 'MessageHeader_Response',
    'careplan': 'CarePlan',
    'codesystem': 'CodeSystem',
    'code': 'code',
    'id': 'id',
    'identifier': 'Identifier',
    'canonical': 'canonical',
    'list': 'List',
    'verificationresult': 'VerificationResult',
    'bodystructure': 'BodyStructure',
  };

  String nameFor(String rawName) => getEnumNameFromValueSet(
        'http://hl7.org/fhir/ValueSet/example',
        <String, dynamic>{'name': rawName},
        nameMap,
      );

  group('restores canonical casing of miscased type-name prefixes', () {
    test('medicationrequest Status (the R4 spec name of issue #34)', () {
      expect(nameFor('medicationrequest Status'), 'MedicationRequestStatus');
    });

    test('MedicationrequestStatus (the R5/R6 spec name)', () {
      expect(nameFor('MedicationrequestStatus'), 'MedicationRequestStatus');
    });

    test(
        'messageheader-response-request falls through the underscored '
        'backbone key MessageHeader_Response to MessageHeader', () {
      expect(
        nameFor('messageheader-response-request'),
        'MessageHeaderResponseRequest',
      );
    });

    test('VerificationresultCommunicationMethod', () {
      expect(
        nameFor('VerificationresultCommunicationMethod'),
        'VerificationResultCommunicationMethod',
      );
    });

    test('BodystructureLocationQualifier', () {
      expect(
        nameFor('BodystructureLocationQualifier'),
        'BodyStructureLocationQualifier',
      );
    });
  });

  group('leaves already-correct and unrelated names untouched', () {
    test('lowercase primitive keys (code, id, canonical) never rewrite', () {
      expect(nameFor('CodeSearchSupport'), 'CodeSearchSupport');
      expect(nameFor('IdentityAssuranceLevel'), 'IdentityAssuranceLevel');
      expect(
        nameFor('CanonicalStatusCodesForFHIRResources'),
        'CanonicalStatusCodesForFHIRResources',
      );
    });

    test('single-word type names (List) never rewrite', () {
      expect(nameFor('ListMode'), 'ListMode');
    });

    test('correctly cased multi-word prefixes stay as-is', () {
      expect(nameFor('CarePlanActivityStatus'), 'CarePlanActivityStatus');
      expect(nameFor('CodeSystemContentMode'), 'CodeSystemContentMode');
    });

    test('names with no matching type-name prefix stay as-is', () {
      expect(nameFor('AdministrativeGender'), 'AdministrativeGender');
    });
  });

  group('Enum-suffix collision logic is unchanged by the re-casing', () {
    test('name colliding with a nameMap key still gets the Enum suffix', () {
      // 'medicationrequest' itself is a nameMap key, so the derived name
      // collides and receives the Enum suffix (now correctly cased).
      expect(nameFor('medicationrequest'), 'MedicationRequestEnum');
    });
  });
}
