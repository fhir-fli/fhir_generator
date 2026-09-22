import 'package:fhir_generator/fhir_generator.dart';
import 'package:test/test.dart';

void main() {
  group('DartLiteralWriter', () {
    test('scalars', () {
      final w = DartLiteralWriter();
      expect(w.literal(null), 'null');
      expect(w.literal(true), 'true');
      expect(w.literal(3), '3');
      expect(w.literal(2.5), '2.5');
      expect(w.literal('a'), "'a'");
      expect(w.literal(<String, dynamic>{}), '<String, dynamic>{}');
      expect(w.literal(<dynamic>[]), '<dynamic>[]');
    });

    test('quotes: single by default, double around an apostrophe', () {
      final w = DartLiteralWriter();
      expect(w.literal("it's"), '"it\'s"');
      expect(w.literal('say "hi"'), "'say \"hi\"'");
      expect(w.literal('both \' and "'), "'both \\' and \"'");
    });

    test(r'escapes backslash, $, and control characters', () {
      final w = DartLiteralWriter();
      expect(w.literal(r'a\b'), r"'a\\b'");
      expect(w.literal(r'$x'), r"'\$x'");
      expect(w.literal('a\nb\tc'), r"'a\nb\tc'");
    });

    test('map keeps key order, one entry per line, trailing commas', () {
      final w = DartLiteralWriter();
      expect(
        w.literal({'b': 1, 'a': <String, dynamic>{'c': null}}),
        "{\n  'b': 1,\n  'a': {\n    'c': null,\n  },\n}",
      );
    });

    test('a long string splits at spaces into adjacent literals', () {
      final w = DartLiteralWriter();
      final long = List.filled(20, 'word').join(' '); // 99 chars
      final out = w.literal(long);
      expect(out, contains("' '"));
      // every piece fits the continuation position at indent 0
      for (final piece in out.split("' '")) {
        expect(piece.length, lessThanOrEqualTo(80 - 2 - 4 - 2 - 2 + 2));
      }
      // joining the pieces gives the original back
      expect(out.replaceAll("' '", '').replaceAll("'", ''), long);
      expect(w.splitInList, isFalse);
      expect(w.header, isEmpty);
    });

    test('a delimited code list with no spaces splits after ;', () {
      final w = DartLiteralWriter();
      final codes = List.generate(30, (i) => '${100 + i}').join(';');
      final out = w.literal(codes, indent: 6);
      expect(out, contains(";' '"));
      expect(out.replaceAll("' '", '').replaceAll("'", ''), codes);
    });

    test('a URL with no separator is left whole', () {
      final w = DartLiteralWriter();
      const url = 'https://www.cdc.gov/covid/hcp/vaccine-considerations/'
          'special-situations-and-populations.html#cdc_clinical_guidance';
      expect(w.literal(url), "'$url'");
    });

    test('a split inside a list is reported and earns the scoped header', () {
      final w = DartLiteralWriter();
      final long = List.filled(20, 'word').join(' ');
      w.literal([long]);
      expect(w.splitInList, isTrue);
      expect(w.header, startsWith('// ignore_for_file: no_adjacent_strings'));
    });

    test('anything else is a defect', () {
      expect(() => DartLiteralWriter().literal(DateTime(2026)),
          throwsArgumentError);
    });
  });

  test('dartFileForJson composes a complete file', () {
    final file = dartFileForJson(
      json: {'resourceType': 'ValueSet', 'id': 'x'},
      type: 'ValueSet',
      name: 'x',
      comment: ['One line.'],
    );
    expect(file, '''
import 'package:fhir_r4/fhir_r4.dart' show ValueSet;

/// One line.
final ValueSet x = ValueSet.fromJson(
{
  'resourceType': 'ValueSet',
  'id': 'x',
},
);
''');
  });
}
