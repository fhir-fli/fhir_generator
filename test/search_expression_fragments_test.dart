import 'package:fhir_generator/fhir_generator.dart';
import 'package:test/test.dart';

/// The spellings in the published SearchParameter definitions that the
/// generator used to drop before the accessor compiler saw them, each with
/// the real expression it came from (R5/R6 search-parameters.json,
/// 2026-09-04). Measured before the fix: R4 dropped 1 parameter, R5 10,
/// R6 21; after it R4 0, R5 7, R6 14, the rest being FHIRPath the compiler
/// cannot express or HL7 definitions with no member for one of their bases.
void main() {
  setUp(() {
    fhirFieldMap
      ..clear()
      ..addAll({
        'Appointment': {
          'start': const FhirField(false, 'FhirInstant'),
          'requestedPeriod': const FhirField(true, 'Period'),
        },
        'CareTeam': {'period': const FhirField(false, 'Period')},
        'Observation': {'value': const FhirField(false, 'X')},
        'InsurancePlan': {
          'name': const FhirField(false, 'FhirString'),
          'alias': const FhirField(true, 'FhirString'),
        },
      });
  });

  test('splitUnion cuts on | at depth zero only', () {
    expect(
      splitUnion('(start | requestedPeriod.start).first() | CareTeam.period'),
      ['(start | requestedPeriod.start).first()', 'CareTeam.period'],
    );
    expect(splitUnion('A.b'), ['A.b']);
  });

  test(
      'a fragment with no resource prefix is prefixed with each base that '
      'has the element', () {
    // R5/R6 Appointment requested-period.
    expect(
      expressionFragments('requestedPeriod', ['Appointment']),
      ['Appointment.requestedPeriod'],
    );
    // R6 Observation value-string.
    expect(
      expressionFragments('value.ofType(string)', ['Observation']),
      ['Observation.value.ofType(string)'],
    );
    // R4 InsurancePlan name: `name | alias`.
    expect(
      expressionFragments('name | alias', ['InsurancePlan']),
      ['InsurancePlan.name', 'InsurancePlan.alias'],
    );
  });

  test(
      'a first() over a union indexes every member, on the bases that '
      'have it', () {
    // The common clinical `date` parameter carries this member beside the
    // per-type ones. CareTeam has neither element and gets nothing from
    // it; Appointment has both.
    expect(
      expressionFragments(
        '(start | requestedPeriod.start).first() | CareTeam.period',
        ['Appointment', 'CareTeam'],
      ),
      [
        'Appointment.start',
        'Appointment.requestedPeriod.start',
        'CareTeam.period',
      ],
    );
  });

  test('a prefixed fragment is left alone, and the infix cast is rewritten',
      () {
    expect(
      expressionFragments(
        '(Observation.value as Quantity) | Observation.value.ofType(string)',
        ['Observation'],
      ),
      [
        'Observation.value.ofType(Quantity)',
        'Observation.value.ofType(string)'
      ],
    );
  });
}
