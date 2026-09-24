import 'package:fhir_generator/fhir_generator.dart';
import 'package:test/test.dart';

/// The one reader of search-parameters.json that the three generators share.
/// Its callers each decide what a definition must carry; the reader only
/// types the fields and leaves out entries that are not SearchParameters.
void main() {
  final bundle = <String, dynamic>{
    'resourceType': 'Bundle',
    'entry': [
      {
        'resource': {
          'resourceType': 'SearchParameter',
          'url': 'http://hl7.org/fhir/SearchParameter/Patient-birthdate',
          'name': 'birthdate',
          'code': 'birthdate',
          'base': ['Patient', 'Person'],
          'type': 'date',
          'expression': 'Patient.birthDate | Person.birthDate',
          'comparator': ['eq', 'ne'],
        },
      },
      {
        // A composite: components are read, nothing else is required.
        'resource': {
          'resourceType': 'SearchParameter',
          'code': 'code-value-quantity',
          'type': 'composite',
          'component': [
            {
              'definition': 'http://hl7.org/fhir/SearchParameter/clinical-code',
              'expression': 'code',
            },
          ],
        },
      },
      {
        // Not a SearchParameter: must be left out, not read.
        'resource': {
          'resourceType': 'CompartmentDefinition',
          'code': 'Patient',
          'base': ['Patient'],
        },
      },
      {'fullUrl': 'urn:no-resource'},
    ],
  };

  test('yields every SearchParameter, in order, and nothing else', () {
    final defs = searchParameterDefinitions(bundle).toList();
    expect(defs.map((d) => d.code), ['birthdate', 'code-value-quantity']);
  });

  test('types the shared fields', () {
    final birthdate = searchParameterDefinitions(bundle).first;
    expect(birthdate.name, 'birthdate');
    expect(birthdate.url, endsWith('Patient-birthdate'));
    expect(birthdate.type, 'date');
    expect(birthdate.expression, 'Patient.birthDate | Person.birthDate');
    expect(birthdate.bases, ['Patient', 'Person']);
    expect(birthdate.bases, isA<List<String>>());
    expect(birthdate.components, isEmpty);
    // What no reader shares stays reachable on the resource itself.
    expect(birthdate.json['comparator'], ['eq', 'ne']);
  });

  test('an absent field is null, an absent component list is empty', () {
    final composite = searchParameterDefinitions(bundle).elementAt(1);
    expect(composite.name, isNull);
    expect(composite.url, isNull);
    expect(composite.expression, isNull);
    expect(composite.bases, isNull);
    expect(composite.components, hasLength(1));
    expect(composite.components.single['expression'], 'code');
  });

  test('a Bundle with no entries yields nothing', () {
    expect(searchParameterDefinitions({'resourceType': 'Bundle'}), isEmpty);
  });
}
