// ignore_for_file: lines_longer_than_80_chars

import 'dart:io';
import 'package:fhir_generator/fhir_generator.dart';

void writeBuilderEnums(Generator generator, FhirVersionConfig config) {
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

    final enumString = _buildBuilderEnumStringWithComments(
      enumName,
      enumValuesWithComments,
      valueSet,
      elementOnly,
    );

    writeBuilderEnumToFile(enumName, enumString, config);
  }
  _generateBuilderEnumExports(config);
  _writeAllLanguagesBuilder(config);
}

void _generateBuilderEnumExports(FhirVersionConfig config) {
  final exportEnums = <String>[];
  final enumDirectory = Directory(
    '${config.builderDirectory}/primitive_types/enums',
  );

  if (enumDirectory.existsSync()) {
    for (final file in enumDirectory.listSync()) {
      if (file is File && !file.path.endsWith('enums.dart')) {
        exportEnums.add("part 'enums/${file.path.split('/').last}';\n");
      }
    }
  }

  exportEnums.sort();
  writeBuilderPrimitiveTypes(exportEnums.join(), config);
}

String _buildBuilderEnumStringWithComments(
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
    final validEnumValue = toValidEnumValue(code);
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

  final builderEnumName = '${enumName}Builder';

  final buffer =
      StringBuffer()
        // Linter ignores & library part
        ..writeln(
          '// ignore_for_file: unused_element_parameter, non_constant_identifier_names',
        )
        ..writeln("part of '../primitive_types.dart';\n");

  final enumString = writeRealEnum(
    enumName,
    addedEnumValues,
    suffix: 'BuilderEnum',
  );
  buffer.writeln(enumString);

  // If the ValueSet has a 'description', we add it as a doc comment
  if (valueSet.containsKey('description')) {
    final description = sanitizeComment(valueSet['description'].toString());
    buffer.writeln('/// $description');
  }

  // Class header: define the class that extends FhirCodeEnumBuilder
  buffer
    ..writeln('class $builderEnumName extends FhirCodeEnumBuilder {')
    ..writeln('  // Private underscore constructor for internal use.')
    ..writeln('  $builderEnumName._({')
    ..writeln('    required super.valueString,')
    ..writeln('    this.valueEnum,')
    ..writeln('    super.system,')
    ..writeln('    super.version,')
    ..writeln('    super.display,')
    ..writeln('    super.element,')
    ..writeln('    super.id,')
    ..writeln('    super.extension_,')
    ..writeln('    super.disallowExtensions,')
    ..writeln("    super.objectPath = 'Code',")
    ..writeln('  }) : super._();\n')
    // Optional "public fallback factory" (if you want dynamic creation)
    ..writeln(
      '  /// Public factory if you want a fallback approach or custom creation.',
    )
    ..writeln(' // ignore: sort_unnamed_constructors_first')
    ..writeln('  factory $builderEnumName(')
    ..writeln('    String? rawValue, {')
    ..writeln('      FhirUriBuilder? system,')
    ..writeln('      FhirStringBuilder? version,')
    ..writeln('      FhirStringBuilder? display,')
    ..writeln('      ElementBuilder? element,')
    ..writeln('      FhirStringBuilder? id,')
    ..writeln('      List<FhirExtensionBuilder>? extension_,')
    ..writeln('      bool? disallowExtensions,')
    ..writeln("      String objectPath = 'Code',")
    ..writeln('    }) {')
    ..writeln(
      '    final valueString = rawValue != null ? FhirCodeBuilder._validateCode(rawValue) : null;',
    )
    ..writeln(
      '    final valueEnum = ${builderEnumName}Enum.fromString(valueString,);',
    )
    // A code the value set defines carries its CodeSystem, version and
    // display, as the constant for it does: the token index reads them,
    // and `system|code` never matched a parsed value without them.
    ..writeln('    final known = _known(valueEnum);')
    ..writeln('    return $builderEnumName._(')
    ..writeln('      valueString: valueString,')
    ..writeln('      valueEnum: valueEnum,')
    ..writeln('      system: system ?? known?.system,')
    ..writeln('      version: version ?? known?.version,')
    ..writeln('      display: display ?? known?.display,')
    ..writeln('      element: element,')
    ..writeln('      id: id,')
    ..writeln('      extension_: extension_,')
    ..writeln('      disallowExtensions: disallowExtensions,')
    ..writeln('      objectPath: objectPath,')
    ..writeln('    );')
    ..writeln('  }\n')
    // empty() constructor if needed
    ..writeln('  /// Create empty [$builderEnumName]')
    ..writeln('  /// with element only')
    ..writeln(
      '  factory $builderEnumName.empty() => $builderEnumName._(valueString: null);\n',
    )
    // fromJson constructor
    ..writeln('  /// Factory constructor to create ')
    ..writeln(' /// [$builderEnumName] from JSON.')
    ..writeln(
      '  factory $builderEnumName.fromJson(Map<String, dynamic> json,) {',
    )
    ..writeln("    final value = json['value'] as String?;")
    ..writeln(
      "    final elementJson = json['_value'] as Map<String, dynamic>?;",
    )
    ..writeln(
      '    final element = elementJson != null ? ElementBuilder.fromJson(elementJson) : null;',
    )
    ..writeln('    if (value == null && element != null) {')
    ..writeln(
      '      return $builderEnumName._(valueString: null, element: element,);',
    )
    ..writeln('    } else if (value == null && element == null) {')
    ..writeln(
      "      throw ArgumentError('$builderEnumName cannot be constructed from JSON.',);",
    )
    ..writeln('    }')
    ..writeln(
      '    final known = _known(${builderEnumName}Enum.fromString(value));',
    )
    ..writeln('    return $builderEnumName._(')
    ..writeln('      valueString: value,')
    ..writeln('      valueEnum: known?.valueEnum,')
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
    ..writeln(
      '  static $builderEnumName? _known(${builderEnumName}Enum? valueEnum) {',
    )
    ..writeln('    if (valueEnum == null) return null;')
    ..writeln('    for (final v in values) {')
    ..writeln('      if (v.valueEnum == valueEnum) return v;')
    ..writeln('    }')
    ..writeln('    return null;')
    ..writeln('  }\n')
    ..writeln('  ///  An actual enum that can be used for $builderEnumName')
    ..writeln(' final ${builderEnumName}Enum? valueEnum;');

  // Output static variables for known codes
  for (final value in addedEnumValues) {
    buffer
      ..writeln('  /// ${value.value}')
      ..writeln(
        '  static $builderEnumName ${fixValueDotValue(value.value)} = $builderEnumName._(', // Removed 'final'
      )
      ..writeln("    valueString: '${value.code}',")
      ..writeln(
        '  valueEnum: ${builderEnumName}Enum.${fixValueDotValue(value.value)},',
      );
    // The CodeSystem the code is defined in, and its version: what a
    // `system|code` search matches on. This used to write the ValueSet's
    // url, which is not a code system.
    if (value.system != null) {
      buffer.writeln(
        "    system: FhirUriBuilder._(valueString: '${value.system}',),",
      );
    }
    if (value.version != null) {
      buffer.writeln(
        "    version: FhirStringBuilder._(valueString: '${value.version}'),",
      );
    }
    buffer
      ..writeln(
        '    display: FhirStringBuilder._(valueString: ${sanitizeDisplay(value.display)},),',
      )
      ..writeln('  );');
  }

  // If you want an elementOnly static reference:
  buffer
    ..writeln('\n  /// For instances where an Element is present but not value')
    ..writeln(
      '  static $builderEnumName elementOnly = $builderEnumName._(valueString: null, element: ElementBuilder.empty(),);\n', // Removed 'final'
    )
    ..writeln('  /// List of all enum-like values')
    ..writeln('  static List<$builderEnumName> values = ['); // Removed 'final'

  for (final value in addedEnumValues) {
    buffer.writeln('    ${fixValueDotValue(value.value)},');
  }
  buffer
    ..writeln('  ];\n')
    ..writeln('  /// Returns the enum value with an element attached')
    ..writeln('  $builderEnumName withElement(ElementBuilder? newElement,) {')
    ..writeln('    return $builderEnumName._(')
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
    ..writeln('}\n');

  return buffer.toString();
}

void _writeAllLanguagesBuilder(FhirVersionConfig config) {
  if (['r5', 'r6', 'fhir_r5', 'fhir_r6'].contains(config.version)) {
    final generator = LanguageBuilderEnumGenerator();
    final result = generator.generateFromValueSet(languages);

    // Write to builder directory instead
    File(
      '${config.builderDirectory}/primitive_types/enums/all_languages.dart',
    ).writeAsStringSync(result);
  }
}

// Missing functions for AllLanguages builder enum generation
class LanguageBuilderEnumGenerator {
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

    return _generateBuilderDartClass(combinations);
  }

  String _generateBuilderDartClass(List<LanguageCombination> combinations) {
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
          ..writeln('/// Actual enum for AllLanguagesBuilder')
          ..writeln('enum AllLanguagesBuilderEnum {');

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
        ..writeln('      case AllLanguagesBuilderEnum.$enumValue:')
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
      ..writeln(
        '  static AllLanguagesBuilderEnum? fromJson(dynamic json) {',
      )
      ..writeln('    if (json == null || json is! String) {')
      ..writeln('      return null;')
      ..writeln('    }')
      ..writeln('    return AllLanguagesBuilderEnum.fromString(json);')
      ..writeln('  }')
      ..writeln()
      ..writeln('  /// Converts a string to the corresponding enum value.')
      ..writeln(
        '  static AllLanguagesBuilderEnum? fromString(String? value) {',
      )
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
          '        return AllLanguagesBuilderEnum.${entry.value.first}; // Default to first available',
        );
    }

    buffer
      ..writeln('    }')
      ..writeln('    return null;')
      ..writeln('  }')
      ..writeln('}')
      ..writeln()
      // Generate main builder class
      ..writeln(
        '/// Common language codes from BCP-47 with multilingual display names - Builder version',
      )
      ..writeln('class AllLanguagesBuilder extends FhirCodeEnumBuilder {')
      ..writeln('  // Private underscore constructor for internal use.')
      ..writeln('  AllLanguagesBuilder._({')
      ..writeln('    required super.valueString,')
      ..writeln('    this.valueEnum,')
      ..writeln('    super.system,')
      ..writeln('    super.version,')
      ..writeln('    super.display,')
      ..writeln('    super.element,')
      ..writeln('    super.id,')
      ..writeln('    super.extension_,')
      ..writeln('    super.disallowExtensions,')
      ..writeln("    super.objectPath = 'Code',")
      ..writeln('  }) : super._();')
      ..writeln()
      // Factory constructor
      ..writeln('  /// Public factory constructor')
      ..writeln('   // ignore: sort_unnamed_constructors_first')
      ..writeln('  factory AllLanguagesBuilder(')
      ..writeln('    String? rawValue, {')
      ..writeln('    FhirUriBuilder? system,')
      ..writeln('    FhirStringBuilder? version,')
      ..writeln('    FhirStringBuilder? display,')
      ..writeln('    ElementBuilder? element,')
      ..writeln('    FhirStringBuilder? id,')
      ..writeln('    List<FhirExtensionBuilder>? extension_,')
      ..writeln('    bool? disallowExtensions,')
      ..writeln("    String objectPath = 'Code',")
      ..writeln('  }) {')
      ..writeln(
        '    final valueString = rawValue != null ? FhirCodeBuilder._validateCode(rawValue) : null;',
      )
      ..writeln(
        '    final valueEnum = AllLanguagesBuilderEnum.fromString(valueString);',
      )
      ..writeln('    return AllLanguagesBuilder._(')
      ..writeln('      valueString: valueString,')
      ..writeln('      valueEnum: valueEnum,')
      ..writeln('      system: system,')
      ..writeln('      version: version,')
      ..writeln('      display: display,')
      ..writeln('      element: element,')
      ..writeln('      id: id,')
      ..writeln('      extension_: extension_,')
      ..writeln('      disallowExtensions: disallowExtensions,')
      ..writeln('      objectPath: objectPath,')
      ..writeln('    );')
      ..writeln('  }')
      ..writeln()
      // empty() constructor
      ..writeln(
        '  /// Create empty [AllLanguagesBuilder] with element only',
      )
      ..writeln(
        '  factory AllLanguagesBuilder.empty() => AllLanguagesBuilder._(valueString: null);',
      )
      ..writeln()
      // fromJson factory
      ..writeln(
        '  /// Factory constructor to create [AllLanguagesBuilder] from JSON.',
      )
      ..writeln(
        '  factory AllLanguagesBuilder.fromJson(Map<String, dynamic> json) {',
      )
      ..writeln("    final value = json['value'] as String?;")
      ..writeln(
        '    final valueEnum = AllLanguagesBuilderEnum.fromString(value);',
      )
      ..writeln(
        "    final elementJson = json['_value'] as Map<String, dynamic>?;",
      )
      ..writeln(
        '    final element = elementJson != null ? ElementBuilder.fromJson(elementJson) : null;',
      )
      ..writeln('    if (value == null && element != null) {')
      ..writeln(
        '      return AllLanguagesBuilder._(valueString: null, element: element);',
      )
      ..writeln('    } else if (value == null && element == null) {')
      ..writeln(
        "      throw ArgumentError('AllLanguagesBuilder cannot be constructed from JSON.');",
      )
      ..writeln('    }')
      ..writeln('    return AllLanguagesBuilder._(')
      ..writeln('      valueString: value,')
      ..writeln('      valueEnum: valueEnum,')
      ..writeln('      element: element,')
      ..writeln('    );')
      ..writeln('  }')
      ..writeln()
      ..writeln(
        '  /// An actual enum that can be used for AllLanguagesBuilder',
      )
      ..writeln('  final AllLanguagesBuilderEnum? valueEnum;')
      ..writeln();

    // Generate static variables (not final, like other builder enums)
    for (final combo in combinations) {
      buffer
        ..writeln(
          '  /// ${combo.displayText} (${combo.languageCode} in ${combo.displayLanguage})',
        )
        ..writeln(
          '  static AllLanguagesBuilder ${combo.enumName} = AllLanguagesBuilder._(',
        )
        ..writeln("    valueString: '${combo.languageCode}',")
        ..writeln(
          '    valueEnum: AllLanguagesBuilderEnum.${combo.enumName},',
        )
        ..writeln(
          "    system: FhirUriBuilder._(valueString: 'urn:ietf:bcp:47'),",
        )
        ..writeln(
          "    display: FhirStringBuilder._(valueString: '${_escapeString(combo.displayText)}'),",
        )
        ..writeln('  );')
        ..writeln();
    }

    // elementOnly static reference (not final)
    buffer
      ..writeln(
        '  /// For instances where an Element is present but not value',
      )
      ..writeln(
        '  static AllLanguagesBuilder elementOnly = AllLanguagesBuilder._(valueString: null, element: ElementBuilder.empty());',
      )
      ..writeln()
      // Values list (not final)
      ..writeln('  /// List of all enum-like values')
      ..writeln('  static List<AllLanguagesBuilder> values = [');
    for (final combo in combinations) {
      buffer.writeln('    ${combo.enumName},');
    }
    buffer
      ..writeln('  ];')
      ..writeln()
      // Standard methods
      ..writeln('  /// Returns the enum value with an element attached')
      ..writeln(
        '  AllLanguagesBuilder withElement(ElementBuilder? newElement) {',
      )
      ..writeln('    return AllLanguagesBuilder._(')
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
