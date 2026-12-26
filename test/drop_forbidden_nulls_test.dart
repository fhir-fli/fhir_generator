import 'package:fhir_generator/fhir_generator.dart';
import 'package:test/test.dart';

/// hl7.org/fhir/R5/json.html uses JSON null only to align a repeating
/// primitive with its `_name` array, and says an element that is present
/// "SHALL have properties as defined for its type, or 1 or more
/// extensions". The R6 ballot NDJSON has `[null]` for CodeableConcept
/// arrays; fixBrokenFiles drops those and keeps every aligned null.
void main() {
  test('drops nulls from an array with no _name sibling', () {
    final json = <String, dynamic>{
      'resourceType': 'DiagnosticReport',
      'conclusionCode': [null],
      'code': {
        'coding': [
          null,
          {'code': 'x'},
        ],
      },
    };
    expect(dropForbiddenNulls(json), isTrue);
    expect(json, {
      'resourceType': 'DiagnosticReport',
      'code': {
        'coding': [
          {'code': 'x'},
        ],
      },
    });
  });

  test('keeps nulls aligned between a primitive array and its _ array', () {
    final json = <String, dynamic>{
      'resourceType': 'SearchParameter',
      'base': ['Patient', 'Group'],
      '_base': [
        null,
        {
          'extension': [
            {'url': 'u', 'valueCode': 'normative'},
          ],
        },
      ],
      'given': ['a', null],
      '_given': [
        null,
        {'id': 'g2'},
      ],
    };
    final before = <String, dynamic>{...json};
    expect(dropForbiddenNulls(json), isFalse);
    expect(json, before);
  });
}
