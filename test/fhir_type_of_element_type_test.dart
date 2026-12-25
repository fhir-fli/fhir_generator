import 'package:fhir_generator/fhir_generator.dart';
import 'package:test/test.dart';

/// The type entries below are copied from the R4B core package
/// (hl7.fhir.r4b.core 4.3.0, StructureDefinition-Patient.json,
/// -Extension.json, -HumanName.json snapshots).
Map<String, dynamic> _systemString(String fhirType) => <String, dynamic>{
  'extension': <dynamic>[
    <String, dynamic>{
      'url':
          'http://hl7.org/fhir/StructureDefinition/structuredefinition-fhir-type',
      'valueUrl': fhirType,
    },
  ],
  'code': 'http://hl7.org/fhirpath/System.String',
};

void main() {
  const system = 'http://hl7.org/fhirpath/System.String';

  test("a resource's own id is the FHIR type the tag names", () {
    expect(
      fhirTypeOfElementType(_systemString('id'), 'Patient.id', 'Patient'),
      'id',
    );
  });

  test('Extension.url is uri', () {
    expect(
      fhirTypeOfElementType(_systemString('uri'), 'Extension.url', 'Extension'),
      'uri',
    );
  });

  test('a backbone element id keeps the System type', () {
    expect(
      fhirTypeOfElementType(
        _systemString('string'),
        'Patient.contact.id',
        'PatientContact',
      ),
      system,
    );
  });

  test('a data type root id tagged id still keeps the System type', () {
    expect(
      fhirTypeOfElementType(_systemString('id'), 'HumanName.id', 'HumanName'),
      system,
    );
  });

  test('an ordinary FHIR type code is returned as it is', () {
    expect(
      fhirTypeOfElementType(
        <String, dynamic>{'code': 'HumanName'},
        'Patient.name',
        'Patient',
      ),
      'HumanName',
    );
  });
}
