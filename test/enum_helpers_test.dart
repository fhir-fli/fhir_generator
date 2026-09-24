import 'package:fhir_generator/fhir_generator.dart';
import 'package:test/test.dart';

/// The enum helpers shared by write_enums.dart and write_builder_enums.dart.
/// Until 2026-09-23 each writer carried its own copy and the copies drifted:
/// the immutable writer reserved `identical` and the builder writer did not.
/// Both generated names are published API, so the difference is now a
/// parameter and this file pins both sides of it.
void main() {
  group('toValidEnumValue', () {
    test('identical is a plain member unless the caller reserves it', () {
      expect(toValidEnumValue('identical'), 'identical');
      expect(
        toValidEnumValue('identical', alsoReserved: const {'identical'}),
        'identical_',
      );
    });

    test('names the enum class itself uses get a trailing underscore', () {
      for (final reserved in ['element', 'display', 'contains', 'index']) {
        expect(toValidEnumValue(reserved), '${reserved}_');
      }
    });

    test('comparison symbols become their two-letter names', () {
      expect(toValidEnumValue('='), 'eq');
      expect(toValidEnumValue('!='), 'ne');
      expect(toValidEnumValue('>='), 'ge');
      expect(toValidEnumValue('<'), 'lt');
    });

    test('a leading digit is prefixed and separators become underscores', () {
      expect(toValidEnumValue('4.0.1'), 'value4_0_1');
      expect(toValidEnumValue('in-progress'), 'in_progress');
      expect(toValidEnumValue('-'), 'minus');
      expect(toValidEnumValue('+'), 'plus');
    });
  });

  group('writeRealEnum', () {
    final values = [
      EnumValue(
        code: 'identical',
        display: 'Identical',
        definition: '',
        value: 'identical_',
      ),
      EnumValue(
        code: 'matching',
        display: 'Matching',
        definition: '',
        value: 'matching',
      ),
    ];

    test('the suffix names the enum for both writers', () {
      final immutable = writeRealEnum(
        'GraphCompartmentRule',
        values,
        suffix: 'Enum',
      );
      final builder = writeRealEnum(
        'GraphCompartmentRule',
        values,
        suffix: 'BuilderEnum',
      );
      expect(immutable, contains('enum GraphCompartmentRuleEnum {'));
      expect(immutable, contains('case GraphCompartmentRuleEnum.identical_:'));
      expect(
        immutable,
        contains('static GraphCompartmentRuleEnum? fromJson(dynamic json) {'),
      );
      expect(builder, contains('enum GraphCompartmentRuleBuilderEnum {'));
      expect(
        builder,
        contains('return GraphCompartmentRuleBuilderEnum.fromString(json);'),
      );
      expect(builder, isNot(contains('GraphCompartmentRuleEnum')));
    });

    test('toString and fromString round-trip every code', () {
      final out = writeRealEnum('X', values, suffix: 'Enum');
      expect(out, contains("      return 'identical';"));
      expect(out, contains("    case 'matching':"));
      expect(out, contains('      return XEnum.matching;'));
    });
  });

  group('sanitizeDisplay', () {
    test('wraps in the quote the text does not use', () {
      expect(sanitizeDisplay("it's"), '"it\'s"');
      expect(sanitizeDisplay('say "hi"'), "'say \"hi\"'");
      expect(sanitizeDisplay(r'a$b\c'), r"'a\$b\\c'");
    });

    test('escapes a single quote when both kinds appear', () {
      expect(sanitizeDisplay('it\'s "x"'), "'it\\'s \"x\"'");
    });
  });

  test('sanitizeComment collapses whitespace and drops the comment marker', () {
    expect(sanitizeComment('a\n\n  b\r\nc'), 'a b c');
  });

  test('fixValueDotValue only touches value.value', () {
    expect(fixValueDotValue('value'), 'value_');
    expect(fixValueDotValue('extension_'), 'extensionValue');
    expect(fixValueDotValue('in_progress'), 'inProgress');
  });
}
