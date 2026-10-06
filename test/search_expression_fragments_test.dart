// ignore_for_file: missing_whitespace_between_adjacent_strings
// the adjacent strings are pieces of generated Dart code; no space belongs
// between them.

import 'package:fhir_generator/fhir_generator.dart';
import 'package:test/test.dart';

/// The spellings in the published SearchParameter definitions that the
/// generator used to drop before the accessor compiler saw them, each with
/// the real expression it came from (R5/R6 search-parameters.json,
/// 2026-09-04). Measured before the fix: R4 dropped 1 parameter, R5 10,
/// R6 21; after it R4 0, R5 7, R6 14, the rest being FHIRPath the compiler
/// cannot express or HL7 definitions with no member for one of their bases.
void main() {
  // The real R5 field map for every test here, not a hand-typed subset: a
  // synthetic map hid that the fail-closed ofType check needs the concrete
  // choice variant (valueReference) to exist, and gave recurrenceTemplate
  // the wrong cardinality.
  setUpAll(() {
    expect(loadFieldMap('r5'), greaterThan(0));
  });

  test('splitUnion cuts on | at depth zero only', () {
    expect(
      splitUnion('(start | requestedPeriod.start).first() | CareTeam.period'),
      ['(start | requestedPeriod.start).first()', 'CareTeam.period'],
    );
    expect(splitUnion('A.b'), ['A.b']);
  });

  test('a fragment with no resource prefix is prefixed with each base that '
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

  test('a first() over a union indexes every member, on the bases that '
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

  test(
    'a prefixed fragment is left alone, and the infix cast is rewritten',
    () {
      expect(
        expressionFragments(
          '(Observation.value as Quantity) | Observation.value.ofType(string)',
          ['Observation'],
        ),
        [
          'Observation.value.ofType(Quantity)',
          'Observation.value.ofType(string)',
        ],
      );
    },
  );

  group('accessor shapes fixed 2026-09-13', accessorTests);
}

/// The accessor compiler on the shapes it dropped until 2026-09-13
/// (R5/R6 search-parameters.json, read that day): a nested resource
/// narrowed by type, an extension's value, a where() on an extension's
/// presence, and a terminal exists(). Each is the Dart the generated
/// extractor now carries.
void accessorTests() {
  test('splitPath keeps a quoted URL and a function call as one segment', () {
    expect(
      splitPath("CareTeam.extension('http://hl7.org/fhir/x').value"),
      ['CareTeam', "extension('http://hl7.org/fhir/x')", 'value'],
    );
    expect(
      splitPath(
        "QuestionnaireResponse.item.where(extension('http://a.b/c')"
        '.exists()).answer',
      ),
      [
        'QuestionnaireResponse',
        'item',
        "where(extension('http://a.b/c').exists())",
        'answer',
      ],
    );
  });

  test('a nested resource narrowed by type', () {
    expect(
      buildDartAccessor('Bundle.entry[0].resource.ofType(Composition)'),
      'Bundle.entry?.firstOrNull?.resource?.makeIterable<fhir.Resource>()'
      '?.whereType<fhir.Composition>()',
    );
  });

  test("extension('url').value reads the matching extensions' values", () {
    expect(
      buildDartAccessor(
        "CareTeam.extension('http://hl7.org/fhir/StructureDefinition/"
        "careteam-alias').value",
      ),
      'CareTeam?.extension_?.where((e) => e.url.valueString == '
      "'http://hl7.org/fhir/StructureDefinition/careteam-alias')"
      '?.map<fhir.FhirBase?>((e) => e.valueX as fhir.FhirBase?)'
      '?.makeIterable<fhir.FhirBase>()',
    );
  });

  test("where(extension('url').exists()) keeps the items that carry it", () {
    final accessor = buildDartAccessor(
      "QuestionnaireResponse.item.where(extension('http://x/isSubject')"
      '.exists()).answer.value.ofType(Reference)',
    );
    expect(
      accessor,
      contains(
        '?.where((e) => e?.extension_?.any((x) => x.url.valueString == '
        "'http://x/isSubject') ?? false)",
      ),
    );
    expect(
      accessor,
      endsWith(
        '?.expand((e) => e?.answer ?? <fhir.QuestionnaireResponseAnswer>[])'
        '?.map<fhir.Reference?>((e) => e?.valueReference)'
        '?.makeIterable<fhir.Reference>()',
      ),
    );
  });

  test('a terminal exists() is one boolean per resource', () {
    // R5 map: originatingAppointment is 0..1, recurrenceTemplate 0..*.
    expect(
      buildDartAccessor('Appointment.originatingAppointment.exists()'),
      'Appointment.makeIterable<fhir.Appointment>()'
      '?.map<fhir.FhirBoolean?>((e) => fhir.FhirBoolean('
      '(e?.originatingAppointment != null)))'
      '?.makeIterable<fhir.FhirBoolean>()',
    );
    expect(
      buildDartAccessor('Appointment.recurrenceTemplate.exists()'),
      contains('((e?.recurrenceTemplate)?.isNotEmpty ?? false)'),
    );
  });
}
