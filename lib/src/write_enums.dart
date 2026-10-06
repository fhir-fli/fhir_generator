// ignore_for_file: lines_longer_than_80_chars

import 'dart:io';
import 'package:fhir_generator/fhir_generator.dart';

void writeEnums(Generator generator, FhirVersionConfig config) {
  for (final valueSetUrl in generator.valueSets) {
    final valueSet = generator.codesAndVS[valueSetUrl];
    if (valueSet == null) {
      continue;
    }

    final enumName = getEnumNameFromValueSet(
      valueSetUrl,
      valueSet,
      generator.nameMap,
    );

    if (badValueSets.contains(enumName)) {
      continue;
    }

    final enumValuesWithComments = extractEnumValuesWithComments(
      valueSet,
      generator.codesAndVS,
    );

    final elementOnly = needsElementOnly(enumValuesWithComments);

    if (enumValuesWithComments.isEmpty) {
      continue;
    }

    final enumString = _buildEnumStringWithComments(
      enumName,
      enumValuesWithComments,
      valueSet,
      elementOnly,
    );

    writeEnumToFile(enumName, enumString, config);
  }
  _generateEnumExports(config);
  _writeAllLanguages(config);
}

void _generateEnumExports(FhirVersionConfig config) {
  final exportEnums = <String>[];
  final enumDirectory = Directory(
    '${config.fhirDirectory}/primitive_types/enums',
  );

  if (enumDirectory.existsSync()) {
    for (final file in enumDirectory.listSync()) {
      if (file is File && !file.path.endsWith('enums.dart')) {
        exportEnums.add("part 'enums/${file.path.split('/').last}';\n");
      }
    }
  }

  exportEnums.sort();
  writePrimitiveTypes(exportEnums.join(), config);
}

String _buildEnumStringWithComments(
  String enumName,
  List<Map<String, String>> enumValuesWithComments,
  Map<String, dynamic> valueSet,
  bool needsElementOnly,
) {
  // Gather unique codes from enumValuesWithComments
  final addedEnumValues = <EnumValue>[];
  for (final value in enumValuesWithComments) {
    final code = value['code']!;
    final display = value['display']!;
    final definition = value['definition']!;
    final validEnumValue = toValidEnumValue(
      code,
      // The immutable enum class calls identical() six times.
      alsoReserved: const <String>{'identical'},
    );
    final index = addedEnumValues.indexWhere((e) => e.value == validEnumValue);
    if (index == -1) {
      addedEnumValues.add(
        EnumValue(
          code: code,
          display: display,
          definition: definition,
          value: validEnumValue,
          system: value['system'],
          version: value['version'],
        ),
      );
    }
  }

  final buffer =
      StringBuffer()
        // Linter ignores & library part
        // ..writeln(
        //   '// ignore_for_file: unused_element_parameter, non_constant_identifier_names',
        // )
        ..writeln("part of '../primitive_types.dart';\n");

  final enumString = writeRealEnum(
    enumName,
    addedEnumValues,
    suffix: 'Enum',
  );
  buffer.writeln(enumString);

  // If the ValueSet has a 'description', we add it as a doc comment
  if (valueSet.containsKey('description')) {
    final description = sanitizeComment(valueSet['description'].toString());
    buffer.writeln('/// $description');
  }

  // Class header: define the class that extends FhirCodeEnum
  buffer
    ..writeln('class $enumName extends FhirCodeEnum {')
    ..writeln('  // Private underscore constructor for internal use.')
    ..writeln('  const $enumName._({')
    ..writeln('    required super.valueString,')
    ..writeln('    this.valueEnum,')
    ..writeln('    super.system,')
    ..writeln('    super.version,')
    ..writeln('    super.display,')
    ..writeln('    super.element,')
    ..writeln('    super.id,')
    ..writeln('    super.extension_,')
    ..writeln('    super.disallowExtensions,')
    ..writeln('  }) : super._();\n')
    // Optional “public fallback factory” (if you want dynamic creation)
    ..writeln(
      '  /// Public factory if you want a fallback approach or custom creation.',
    )
    ..writeln(' // ignore: sort_unnamed_constructors_first')
    ..writeln('  factory $enumName(')
    ..writeln('    String? rawValue, {')
    ..writeln('      FhirUri? system,')
    ..writeln('      FhirString? version,')
    ..writeln('      FhirString? display,')
    ..writeln('      Element? element,')
    ..writeln('      FhirString? id,')
    ..writeln('      List<FhirExtension>? extension_,')
    ..writeln('      bool? disallowExtensions,')
    ..writeln('    }) {')
    ..writeln(
      '    final valueString = rawValue != null ? FhirCode._validateCode(rawValue) : null;',
    )
    ..writeln('    final valueEnum = ${enumName}Enum.fromString(valueString);')
    // A code the value set defines carries its CodeSystem, version and
    // display, as the constant for it does: the token index reads them,
    // and `system|code` never matched a parsed value without them.
    ..writeln('    final known = _known(valueEnum);')
    ..writeln('    return $enumName._(')
    ..writeln('      valueString: valueString,')
    ..writeln('      valueEnum: valueEnum,')
    ..writeln('      system: system ?? known?.system,')
    ..writeln('      version: version ?? known?.version,')
    ..writeln('      display: display ?? known?.display,')
    ..writeln('      element: element,')
    ..writeln('      id: id,')
    ..writeln('      extension_: extension_,')
    ..writeln('      disallowExtensions: disallowExtensions,')
    ..writeln('    );')
    ..writeln('  }\n')
    // fromJson constructor
    ..writeln('  /// Factory constructor to create [$enumName]')
    ..writeln('  /// from JSON.')
    ..writeln('  factory $enumName.fromJson(Map<String, dynamic> json,) {')
    ..writeln("    final value = json['value'] as String?;")
    ..writeln('    final valueEnum = ${enumName}Enum.fromString(value);')
    ..writeln(
      "    final elementJson = json['_value'] as Map<String, dynamic>?;",
    )
    ..writeln(
      '    final element = elementJson != null ? Element.fromJson(elementJson) : null;',
    )
    ..writeln('    if (value == null && element != null) {')
    ..writeln('      return $enumName._(valueString: null, element: element);')
    ..writeln('    } else if (value == null && element == null) {')
    ..writeln(
      "      throw ArgumentError('$enumName cannot be constructed from JSON.',);",
    )
    ..writeln('    }')
    ..writeln('    final known = _known(valueEnum);')
    ..writeln('    return $enumName._(')
    ..writeln('      valueString: value,')
    ..writeln('      valueEnum: valueEnum,')
    ..writeln('      system: known?.system,')
    ..writeln('      version: known?.version,')
    ..writeln('      display: known?.display,')
    ..writeln('      element: element,')
    ..writeln('    );')
    ..writeln('  }\n')
    ..writeln(
      '  /// The constant for [valueEnum], with its system, version and',
    )
    ..writeln('  /// display; null for a code the value set does not define.')
    ..writeln('  static $enumName? _known(${enumName}Enum? valueEnum) {')
    ..writeln('    if (valueEnum == null) return null;')
    ..writeln('    for (final v in values) {')
    ..writeln('      if (v.valueEnum == valueEnum) return v;')
    ..writeln('    }')
    ..writeln('    return null;')
    ..writeln('  }\n')
    ..writeln('  /// An actual enum that can be used for $enumName')
    ..writeln(' final ${enumName}Enum? valueEnum;');

  // Output static final references for known codes
  for (final value in addedEnumValues) {
    buffer
      ..writeln('  /// ${value.value}')
      ..writeln(
        '  static const $enumName ${fixValueDotValue(value.value)} = $enumName._(',
      )
      ..writeln("    valueString: '${value.code}',")
      ..writeln(
        '    valueEnum: ${enumName}Enum.${fixValueDotValue(value.value)},',
      );
    // If there's a known system from valueSet, version, etc.:
    // The CodeSystem the code is defined in, and its version: what a
    // `system|code` search matches on. This used to write the ValueSet's
    // url, which is not a code system.
    if (value.system != null) {
      buffer.writeln("    system: FhirUri._(valueString: '${value.system}',),");
    }
    if (value.version != null) {
      buffer.writeln(
        "    version: FhirString._(valueString:'${value.version}'),",
      );
    }
    buffer
      ..writeln(
        '    display: FhirString._(valueString:${sanitizeDisplay(value.display)},),',
      )
      ..writeln('  );');
  }

  // If you want an elementOnly static reference:
  buffer
    ..writeln('  /// List of all enum-like values')
    ..writeln('  static final List<$enumName> values = [');

  for (final value in addedEnumValues) {
    buffer.writeln('    ${fixValueDotValue(value.value)},');
  }
  buffer
    ..writeln('  ];\n')
    ..writeln('  /// Returns the enum value with an element attached')
    ..writeln('  $enumName withElement(Element? newElement) {')
    ..writeln('    return $enumName._(')
    ..writeln('      valueString: valueString,')
    ..writeln('      valueEnum: valueEnum,')
    ..writeln('      system: system,')
    ..writeln('      version: version,')
    ..writeln('      display: display,')
    ..writeln('      element: newElement,')
    ..writeln('    );')
    ..writeln('  }\n')
    ..writeln('  /// Serializes the instance to JSON with standardized keys')
    ..writeln('  @override')
    ..writeln('  Map<String, dynamic> toJson() => {')
    ..writeln(
      "    'value': (valueString?.isEmpty ?? false) ? null : valueString,",
    )
    ..writeln("    if (element != null) '_value': element!.toJson(),")
    ..writeln('  };\n')
    ..writeln('  /// String representation')
    ..writeln('  @override')
    ..writeln("  String toString() => valueString ?? '';\n")
    ..writeln(_copyWithFunction(enumName))
    ..writeln('}\n')
    ..writeln(copyWithClass(enumName));

  return buffer.toString();
}

String _copyWithFunction(String enumName) => '''
  @override
  $enumName clone() => copyWith();

  /// Creates a new instance with the specified fields replaced.
  @override
  ${enumName}CopyWithImpl<$enumName> get copyWith =>
      ${enumName}CopyWithImpl<$enumName>(
        this,
        (v) => v as $enumName,
      );
  ''';

String copyWithClass(String enumName) => """

/// The generated implementation of the copyWith helper for Element.
/// The call method uses parameters of type Object? with a default value of
/// [fhirSentinel] so that omitted parameters retain the sentinel value while
/// explicit nulls do not.
class ${enumName}CopyWithImpl<T> extends \$FhirCodeCopyWithImpl<T> {
  /// Constructor for the copyWith implementation.
  ${enumName}CopyWithImpl(super._value, super._then);

  @override
  T call({
    Object? newValue = fhirSentinel,
    Object? element = fhirSentinel,
    Object? id = fhirSentinel,
    Object? extension_ = fhirSentinel,
    Object? disallowExtensions = fhirSentinel,
  }) {
    if (!identical(newValue, fhirSentinel) && newValue is! String?) {
      throw ArgumentError(
        'newValue must be a String or null, but found \${newValue.runtimeType}',
        'newValue',
      );
    }
    return _then(
      $enumName(
        identical(newValue, fhirSentinel)
            ? _value.valueString
            : newValue as String?,
        element: identical(element, fhirSentinel)
            ? _value.element
            : element as Element?,
        id: identical(id, fhirSentinel) ? _value.id : id as FhirString?,
        extension_: identical(extension_, fhirSentinel)
            ? _value.extension_
            : extension_ as List<FhirExtension>?,
        disallowExtensions: identical(disallowExtensions, fhirSentinel)
            ? _value.disallowExtensions
            : disallowExtensions as bool?,
      ),
    );
  }
}
""";

void _writeAllLanguages(FhirVersionConfig config) {
  if (['r5', 'r6', 'fhir_r5', 'fhir_r6'].contains(config.version)) {
    // You'll need to save your ValueSet JSON as 'languages.json'
    // in the same directory

    final generator = LanguageEnumGenerator();
    final result = generator.generateFromValueSet(languages);

    // Write to file
    File(
      '${config.fhirDirectory}/primitive_types/enums/all_languages.dart',
    ).writeAsStringSync(result);
  }
}

class LanguageEnumGenerator {
  String generateFromValueSet(Map<String, dynamic> valueSet) {
    final compose = valueSet['compose'] as Map<String, dynamic>;
    final include = (compose['include'] as List).cast<Map<String, dynamic>>();
    final concepts =
        (include[0]['concept'] as List).cast<Map<String, dynamic>>();

    // Collect all language combinations
    final combinations = <LanguageCombination>[];

    for (final concept in concepts) {
      final code = concept['code'] as String;

      // Add designations if they exist
      final designations =
          (concept['designation'] as List?)?.cast<Map<String, dynamic>>();
      if (designations != null) {
        for (final designation in designations) {
          final language = designation['language'] as String;
          final value = designation['value'] as String;

          combinations.add(
            LanguageCombination(
              languageCode: code,
              displayLanguage: language,
              displayText: value,
            ),
          );
        }
      }
    }

    return _generateDartClass(combinations);
  }

  String _generateDartClass(List<LanguageCombination> combinations) {
    final buffer =
        StringBuffer()
          // File header
          ..writeln(
            '// ignore_for_file: unused_element_parameter, non_constant_identifier_names',
          )
          ..writeln('// ignore_for_file: constant_identifier_names')
          ..writeln("part of '../primitive_types.dart';")
          ..writeln()
          // Generate enum
          ..writeln('/// Actual enum for AllLanguages')
          ..writeln('enum AllLanguagesEnum {');

    final enumValues =
        combinations.map((c) => c.enumName).toSet().toList()..sort();
    for (var i = 0; i < enumValues.length; i++) {
      final isLast = i == enumValues.length - 1;
      buffer
        ..writeln('  /// ${_getEnumComment(enumValues[i], combinations)}')
        ..writeln("  ${enumValues[i]}${isLast ? ';' : ','}")
        ..writeln();
    }

    // Enum methods
    buffer
      ..writeln('  /// Converts the enum value to a string.')
      ..writeln('  String toJson() => toString();')
      ..writeln()
      ..writeln('  /// Returns the enum value as a string.')
      ..writeln('  @override')
      ..writeln('  String toString() {')
      ..writeln('    switch (this) {');

    for (final enumValue in enumValues) {
      final combo = combinations.firstWhere((c) => c.enumName == enumValue);
      buffer
        ..writeln('      case AllLanguagesEnum.$enumValue:')
        ..writeln("        return '${combo.languageCode}';");
    }

    buffer
      ..writeln('    }')
      ..writeln('  }')
      ..writeln()
      // fromJson and fromString methods
      ..writeln(
        '  /// Converts a string/JSON value to the corresponding enum value.',
      )
      ..writeln('  static AllLanguagesEnum? fromJson(dynamic json) {')
      ..writeln('    if (json == null || json is! String) {')
      ..writeln('      return null;')
      ..writeln('    }')
      ..writeln('    return AllLanguagesEnum.fromString(json);')
      ..writeln('  }')
      ..writeln()
      ..writeln('  /// Converts a string to the corresponding enum value.')
      ..writeln('  static AllLanguagesEnum? fromString(String? value) {')
      ..writeln('    if (value == null) {')
      ..writeln('      return null;')
      ..writeln('    }')
      ..writeln('    switch (value) {');

    final groupedByCode = <String, List<String>>{};
    for (final combo in combinations) {
      groupedByCode
          .putIfAbsent(combo.languageCode, () => [])
          .add(combo.enumName);
    }

    for (final entry in groupedByCode.entries) {
      buffer
        ..writeln("      case '${entry.key}':")
        ..writeln(
          '        return AllLanguagesEnum.${entry.value.first}; // Default to first available',
        );
    }

    buffer
      ..writeln('    }')
      ..writeln('    return null;')
      ..writeln('  }')
      ..writeln('}')
      ..writeln()
      // Generate main class
      ..writeln(
        '/// Common language codes from BCP-47 with multilingual display names',
      )
      ..writeln('class AllLanguages extends FhirCodeEnum {')
      ..writeln('  // Private underscore constructor for internal use.')
      ..writeln('  const AllLanguages._({')
      ..writeln('    required super.valueString,')
      ..writeln('    this.valueEnum,')
      ..writeln('    super.system,')
      ..writeln('    super.version,')
      ..writeln('    super.display,')
      ..writeln('    super.element,')
      ..writeln('    super.id,')
      ..writeln('    super.extension_,')
      ..writeln('    super.disallowExtensions,')
      ..writeln('  }) : super._();')
      ..writeln()
      // Factory constructor
      ..writeln('  /// Public factory constructor')
      ..writeln('   // ignore: sort_unnamed_constructors_first')
      ..writeln('  factory AllLanguages(')
      ..writeln('    String? rawValue, {')
      ..writeln('    FhirUri? system,')
      ..writeln('    FhirString? version,')
      ..writeln('    FhirString? display,')
      ..writeln('    Element? element,')
      ..writeln('    FhirString? id,')
      ..writeln('    List<FhirExtension>? extension_,')
      ..writeln('    bool? disallowExtensions,')
      ..writeln('  }) {')
      ..writeln(
        '    final valueString = rawValue != null ? FhirCode._validateCode(rawValue) : null;',
      )
      ..writeln(
        '    final valueEnum = AllLanguagesEnum.fromString(valueString);',
      )
      ..writeln('    return AllLanguages._(')
      ..writeln('      valueString: valueString,')
      ..writeln('      valueEnum: valueEnum,')
      ..writeln('      system: system,')
      ..writeln('      version: version,')
      ..writeln('      display: display,')
      ..writeln('      element: element,')
      ..writeln('      id: id,')
      ..writeln('      extension_: extension_,')
      ..writeln('      disallowExtensions: disallowExtensions,')
      ..writeln('    );')
      ..writeln('  }')
      ..writeln()
      // fromJson factory
      ..writeln(
        '  /// Factory constructor to create [AllLanguages] from JSON.',
      )
      ..writeln(
        '  factory AllLanguages.fromJson(Map<String, dynamic> json) {',
      )
      ..writeln("    final value = json['value'] as String?;")
      ..writeln('    final valueEnum = AllLanguagesEnum.fromString(value);')
      ..writeln(
        "    final elementJson = json['_value'] as Map<String, dynamic>?;",
      )
      ..writeln(
        '    final element = elementJson != null ? Element.fromJson(elementJson) : null;',
      )
      ..writeln('    if (value == null && element != null) {')
      ..writeln(
        '      return AllLanguages._(valueString: null, element: element);',
      )
      ..writeln('    } else if (value == null && element == null) {')
      ..writeln(
        "      throw ArgumentError('AllLanguages cannot be constructed from JSON.');",
      )
      ..writeln('    }')
      ..writeln('    return AllLanguages._(')
      ..writeln('      valueString: value,')
      ..writeln('      valueEnum: valueEnum,')
      ..writeln('      element: element,')
      ..writeln('    );')
      ..writeln('  }')
      ..writeln()
      ..writeln('  /// An actual enum that can be used for AllLanguages')
      ..writeln('  final AllLanguagesEnum? valueEnum;')
      ..writeln();

    // Generate static constants
    for (final combo in combinations) {
      buffer
        ..writeln(
          '  /// ${combo.displayText} (${combo.languageCode} in ${combo.displayLanguage})',
        )
        ..writeln(
          '  static const AllLanguages ${combo.enumName} = AllLanguages._(',
        )
        ..writeln("    valueString: '${combo.languageCode}',")
        ..writeln('    valueEnum: AllLanguagesEnum.${combo.enumName},')
        ..writeln("    system: FhirUri._(valueString: 'urn:ietf:bcp:47'),")
        ..writeln(
          "    display: FhirString._(valueString: '${_escapeString(combo.displayText)}'),",
        )
        ..writeln('  );')
        ..writeln();
    }

    // Values list
    buffer
      ..writeln('  /// List of all enum-like values')
      ..writeln('  static final List<AllLanguages> values = [');
    for (final combo in combinations) {
      buffer.writeln('    ${combo.enumName},');
    }
    buffer
      ..writeln('  ];')
      ..writeln()
      // Standard methods (withElement, toJson, toString, clone, copyWith)
      ..writeln('  /// Returns the enum value with an element attached')
      ..writeln('  AllLanguages withElement(Element? newElement) {')
      ..writeln('    return AllLanguages._(')
      ..writeln('      valueString: valueString,')
      ..writeln('      element: newElement,')
      ..writeln('    );')
      ..writeln('  }')
      ..writeln()
      ..writeln(
        '  /// Serializes the instance to JSON with standardized keys',
      )
      ..writeln('  @override')
      ..writeln('  Map<String, dynamic> toJson() => {')
      ..writeln(
        "    'value': (valueString?.isEmpty ?? false) ? null : valueString,",
      )
      ..writeln("    if (element != null) '_value': element!.toJson(),")
      ..writeln('  };')
      ..writeln()
      ..writeln('  /// String representation')
      ..writeln('  @override')
      ..writeln("  String toString() => valueString ?? '';")
      ..writeln()
      ..writeln('  @override')
      ..writeln('  AllLanguages clone() => copyWith();')
      ..writeln()
      ..writeln(
        '  /// Creates a new instance with the specified fields replaced.',
      )
      ..writeln('  @override')
      ..writeln('  AllLanguagesCopyWithImpl<AllLanguages> get copyWith =>')
      ..writeln('      AllLanguagesCopyWithImpl<AllLanguages>(')
      ..writeln('        this,')
      ..writeln('        (v) => v as AllLanguages,')
      ..writeln('      );')
      ..writeln('}')
      ..writeln()
      // CopyWith implementation
      ..writeln(
        '/// The generated implementation of the copyWith helper for AllLanguages.',
      )
      ..writeln(
        r'class AllLanguagesCopyWithImpl<T> extends $FhirCodeCopyWithImpl<T> {',
      )
      ..writeln('  /// Constructor for the copyWith implementation.')
      ..writeln('  AllLanguagesCopyWithImpl(super._value, super._then);')
      ..writeln()
      ..writeln('  @override')
      ..writeln('  T call({')
      ..writeln('    Object? newValue = fhirSentinel,')
      ..writeln('    Object? element = fhirSentinel,')
      ..writeln('    Object? id = fhirSentinel,')
      ..writeln('    Object? extension_ = fhirSentinel,')
      ..writeln('    Object? disallowExtensions = fhirSentinel,')
      ..writeln('  }) {')
      ..writeln(
        '    if (!identical(newValue, fhirSentinel) && newValue is! String?) {',
      )
      ..writeln('      throw ArgumentError(')
      ..writeln(
        r"        'newValue must be a String or null, but found ${newValue.runtimeType}',",
      )
      ..writeln("        'newValue',")
      ..writeln('      );')
      ..writeln('    }')
      ..writeln('    return _then(')
      ..writeln('      AllLanguages(')
      ..writeln('        identical(newValue, fhirSentinel)')
      ..writeln('            ? _value.valueString')
      ..writeln('            : newValue as String?,')
      ..writeln('        element: identical(element, fhirSentinel)')
      ..writeln('            ? _value.element')
      ..writeln('            : element as Element?,')
      ..writeln(
        '        id: identical(id, fhirSentinel) ? _value.id : id as FhirString?,',
      )
      ..writeln('        extension_: identical(extension_, fhirSentinel)')
      ..writeln('            ? _value.extension_')
      ..writeln('            : extension_ as List<FhirExtension>?,')
      ..writeln(
        '        disallowExtensions: identical(disallowExtensions, fhirSentinel)',
      )
      ..writeln('            ? _value.disallowExtensions')
      ..writeln('            : disallowExtensions as bool?,')
      ..writeln('      ),')
      ..writeln('    );')
      ..writeln('  }')
      ..writeln('}');

    return buffer.toString();
  }

  String _getEnumComment(
    String enumName,
    List<LanguageCombination> combinations,
  ) {
    final combo = combinations.firstWhere((c) => c.enumName == enumName);
    return '${combo.displayText} (${combo.languageCode} in ${combo.displayLanguage})';
  }

  String _escapeString(String input) {
    return input
        .replaceAll(r'\', r'\\')
        .replaceAll("'", r"\'")
        .replaceAll('"', r'\"');
  }
}

class LanguageCombination {
  LanguageCombination({
    required this.languageCode,
    required this.displayLanguage,
    required this.displayText,
  });
  final String languageCode;
  final String displayLanguage;
  final String displayText;

  String get enumName {
    final cleanCode = languageCode.replaceAll('-', '').replaceAll('_', '');
    final cleanLang = displayLanguage.replaceAll('-', '').replaceAll('_', '');

    // Handle 'is' keyword conflict
    if (cleanCode == 'is') {
      return 'is_$cleanLang';
    }

    return '${cleanCode}_$cleanLang';
  }
}
