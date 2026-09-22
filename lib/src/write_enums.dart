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

    final enumValuesWithComments = _extractEnumValuesWithComments(
      valueSet,
      generator.codesAndVS,
    );

    final needsElementOnly = _needsElementOnly(enumValuesWithComments);

    if (enumValuesWithComments.isEmpty) {
      continue;
    }

    final enumString = _buildEnumStringWithComments(
      enumName,
      enumValuesWithComments,
      valueSet,
      needsElementOnly,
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

bool _needsElementOnly(List<Map<String, String>> enumValues) {
  return true; // Logic for determining if `elementOnly` is needed.
}

List<Map<String, String>> _extractEnumValuesWithComments(
  Map<String, dynamic> resource,
  Map<String, Map<String, dynamic>> codesAndVS,
) {
  final enumValuesWithComments = <Map<String, String>>[];

  final compose = resource['compose'] as Map<String, dynamic>?;
  final includes =
      (compose?['include'] as List<dynamic>?)
          ?.whereType<Map<String, dynamic>>()
          .toList() ??
      <Map<String, dynamic>>[];

  for (final inclusion in includes) {
    final systemUrl = inclusion['system'] as String?;
    if (systemUrl != null) {
      final newCodings = codesAndVS[systemUrl];

      if (newCodings != null) {
        enumValuesWithComments.addAll(
          _extractEnumValuesFromCodeSystemWithComments(
            newCodings,
            system: systemUrl,
          ),
        );
      } else {
        // print('System URL $systemUrl not found in local data.');
      }
    }

    final concepts =
        (inclusion['concept'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>()
            .toList();

    if (concepts != null) {
      final version =
          (codesAndVS[systemUrl]?['version'] ?? inclusion['version'])
              as String?;
      for (final concept in concepts) {
        enumValuesWithComments.add({
          'code': concept['code'] as String,
          'display': _sanitizeComment(concept['display'] as String? ?? ''),
          'definition': _sanitizeComment(
            concept['definition'] as String? ?? '',
          ),
          if (systemUrl != null) 'system': systemUrl,
          if (version != null) 'version': version,
        });
      }
    }
  }

  if (resource['resourceType'] == 'CodeSystem') {
    enumValuesWithComments.addAll(
      _extractEnumValuesFromCodeSystemWithComments(
        resource,
        system: resource['url'] as String?,
      ),
    );
  }

  return enumValuesWithComments;
}

List<Map<String, String>> _extractEnumValuesFromCodeSystemWithComments(
  Map<String, dynamic> codeSystem, {
  String? system,
}) {
  final enumValuesWithComments = <Map<String, String>>[];
  final version = codeSystem['version'] as String?;

  void processConcepts(List<Map<String, dynamic>> concepts) {
    for (final concept in concepts) {
      enumValuesWithComments.add({
        'code': concept['code'] as String,
        'display': _sanitizeComment(concept['display'] as String? ?? ''),
        'definition': _sanitizeComment(concept['definition'] as String? ?? ''),
        if (system != null) 'system': system,
        if (version != null) 'version': version,
      });

      final nestedConcepts =
          (concept['concept'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .toList();
      if (nestedConcepts != null) {
        processConcepts(nestedConcepts);
      }
    }
  }

  final topLevelConcepts =
      (codeSystem['concept'] as List<dynamic>?)
          ?.whereType<Map<String, dynamic>>()
          .toList();

  if (topLevelConcepts != null) {
    processConcepts(topLevelConcepts);
  }

  return enumValuesWithComments;
}

String _fixValueDotValue(String value) =>
    ['value', 'equals', 'validate', 'id', 'copy'].contains(value)
        ? '${value}_'
        : value == 'extension_'
        ? 'extensionValue'
        : value.endsWith('_')
        ? '${value.substring(0, value.length - 1).snakeCaseToCamelCase}_'
        : value.snakeCaseToCamelCase;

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
    final validEnumValue = _toValidEnumValue(code);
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

  final enumString = _writeRealEnum(enumName, addedEnumValues);
  buffer.writeln(enumString);

  // If the ValueSet has a 'description', we add it as a doc comment
  if (valueSet.containsKey('description')) {
    final description = _sanitizeComment(valueSet['description'].toString());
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
        '  static const $enumName ${_fixValueDotValue(value.value)} = $enumName._(',
      )
      ..writeln("    valueString: '${value.code}',")
      ..writeln(
        '    valueEnum: ${enumName}Enum.${_fixValueDotValue(value.value)},',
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
        '    display: FhirString._(valueString:${_sanitizeDisplay(value.display)},),',
      )
      ..writeln('  );');
  }

  // If you want an elementOnly static reference:
  buffer
    ..writeln('  /// List of all enum-like values')
    ..writeln('  static final List<$enumName> values = [');

  for (final value in addedEnumValues) {
    buffer.writeln('    ${_fixValueDotValue(value.value)},');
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
    ..writeln("  String toString() => valueString ?? '';\n");

  buffer.writeln(_copyWithFunction(enumName));
  buffer.writeln('}\n');

  buffer.writeln(copyWithClass(enumName));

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

String _toValidEnumValue(String value) {
  // Handle specific symbols by replacing them with the corresponding
  // abbreviations
  switch (value) {
    case '=':
      return 'eq';
    case '!=':
      return 'ne';
    case '>':
      return 'gt';
    case '<':
      return 'lt';
    case '>=':
      return 'ge';
    case '<=':
      return 'le';
    default:
      break;
  }

  // Process general cases: replace special characters with underscores
  var modifiedValue = value
      .replaceAll(' ', '_')
      .replaceAll('/', '_')
      .replaceAll('.', '_')
      .replaceAll(':', '_');

  if (modifiedValue == '-') {
    modifiedValue = 'minus';
  } else if (modifiedValue == '+') {
    modifiedValue = 'plus';
  } else {
    modifiedValue = modifiedValue.replaceAll('-', '_').replaceAll('+', '_');
  }

  final requiresUnderscore = <String>[
    'element',
    'Element',
    'List',
    'int',
    'empty',
    'display',
    'contains',
    'identical',
    'system',
    'index',
  ];

  // Append an underscore to avoid reserved words like `element`
  if (requiresUnderscore.contains(modifiedValue)) {
    modifiedValue = '${modifiedValue}_';
  }

  // Ensure that enum values that start with numbers are prefixed with 'value'
  if (RegExp('^[0-9]').hasMatch(modifiedValue)) {
    modifiedValue = 'value$modifiedValue';
  }

  return modifiedValue.fhirFieldToDartName;
}

String _writeRealEnum(String enumName, List<EnumValue> addedEnumValues) {
  final buffer =
      StringBuffer()
        ..writeln('/// Actual enum for $enumName')
        ..writeln('enum ${enumName}Enum {');

  for (final value in addedEnumValues) {
    buffer
      ..writeln('  /// ${value.code}')
      ..writeln('  ${_fixValueDotValue(value.value)},');
  }
  buffer
    ..writeln(';')
    ..writeln('/// Converts the enum value to a string.')
    ..writeln('String toJson() => toString();\n')
    ..writeln('/// Returns the enum value as a string.')
    ..writeln('@override')
    ..writeln('String toString() {')
    ..writeln('  switch (this) {');

  for (final value in addedEnumValues) {
    buffer
      ..writeln('    case ${enumName}Enum.${_fixValueDotValue(value.value)}:')
      ..writeln("      return '${value.code}';");
  }
  buffer
    ..writeln('}\n}')
    ..writeln(
      '/// Converts a string/JSON value to the corresponding enum value.',
    )
    ..writeln('static ${enumName}Enum? fromJson(dynamic json) {')
    ..writeln('  if (json == null || json is! String) {')
    ..writeln('    return null;')
    ..writeln('  }')
    ..writeln(' return ${enumName}Enum.fromString(json);')
    ..writeln('}\n');

  buffer
    ..writeln('/// Converts a string to the corresponding enum value.')
    ..writeln('static ${enumName}Enum? fromString(String? value) {')
    ..writeln('  if(value == null) {')
    ..writeln('    return null;')
    ..writeln('  }')
    ..writeln('  switch (value) {');

  for (final value in addedEnumValues) {
    buffer
      ..writeln(
        "    case '${value.code}':",
      )
      ..writeln(
        '      return ${enumName}Enum.${_fixValueDotValue(value.value)};',
      );
  }
  buffer
    ..writeln('  }')
    ..writeln('  return null;')
    ..writeln('}\n}');
  return buffer.toString();
}

String _sanitizeComment(String comment) {
  // Replace multiple newlines or carriage returns with a single space
  return formatComment(
    comment
        .replaceAll(RegExp(r'[\r\n]+'), ' ')
        .replaceAll(RegExp('[ ]{2,}'), ' ')
        .trim(),
  ).replaceFirst('/// ', '');
}

String _sanitizeDisplay(String comment) {
  final newComment =
      comment
          .replaceAll(RegExp(r'[\r\n]+'), ' ')
          .replaceAll(RegExp('[ ]{2,}'), ' ')
          .replaceAll('///', '')
          .replaceAll('  ', ' ')
          .trim();
  // A Dart string literal: the quote that wraps it is the one the text uses
  // least, and only that quote, the backslash and `$` are escaped. R5's
  // LinkRelationTypes has a display with both kinds of quote; wrapping it
  // in double quotes unescaped did not compile, and escaping `"` inside
  // single quotes drew the analyzer's unnecessary_string_escapes.
  final escaped = newComment.replaceAll(r'\', r'\\').replaceAll(r'$', r'\$');
  if (escaped.contains("'") && !escaped.contains('"')) {
    return '"$escaped"';
  }
  return "'${escaped.replaceAll("'", r"\'")}'";
}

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
    final concepts = valueSet['compose']['include'][0]['concept'] as List;

    // Collect all language combinations
    final combinations = <LanguageCombination>[];

    for (final concept in concepts) {
      final code = concept['code'] as String;

      // Add designations if they exist
      final designations = concept['designation'] as List?;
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
    final buffer = StringBuffer();

    // File header
    buffer.writeln(
      '// ignore_for_file: unused_element_parameter, non_constant_identifier_names',
    );
    buffer.writeln('// ignore_for_file: constant_identifier_names');
    buffer.writeln("part of '../primitive_types.dart';");
    buffer.writeln();

    // Generate enum
    buffer.writeln('/// Actual enum for AllLanguages');
    buffer.writeln('enum AllLanguagesEnum {');

    final enumValues =
        combinations.map((c) => c.enumName).toSet().toList()..sort();
    for (var i = 0; i < enumValues.length; i++) {
      final isLast = i == enumValues.length - 1;
      buffer.writeln('  /// ${_getEnumComment(enumValues[i], combinations)}');
      buffer.writeln("  ${enumValues[i]}${isLast ? ';' : ','}");
      buffer.writeln();
    }

    // Enum methods
    buffer.writeln('  /// Converts the enum value to a string.');
    buffer.writeln('  String toJson() => toString();');
    buffer.writeln();
    buffer.writeln('  /// Returns the enum value as a string.');
    buffer.writeln('  @override');
    buffer.writeln('  String toString() {');
    buffer.writeln('    switch (this) {');

    for (final enumValue in enumValues) {
      final combo = combinations.firstWhere((c) => c.enumName == enumValue);
      buffer.writeln('      case AllLanguagesEnum.$enumValue:');
      buffer.writeln("        return '${combo.languageCode}';");
    }

    buffer.writeln('    }');
    buffer.writeln('  }');
    buffer.writeln();

    // fromJson and fromString methods
    buffer.writeln(
      '  /// Converts a string/JSON value to the corresponding enum value.',
    );
    buffer.writeln('  static AllLanguagesEnum? fromJson(dynamic json) {');
    buffer.writeln('    if (json == null || json is! String) {');
    buffer.writeln('      return null;');
    buffer.writeln('    }');
    buffer.writeln('    return AllLanguagesEnum.fromString(json);');
    buffer.writeln('  }');
    buffer.writeln();

    buffer.writeln('  /// Converts a string to the corresponding enum value.');
    buffer.writeln('  static AllLanguagesEnum? fromString(String? value) {');
    buffer.writeln('    if (value == null) {');
    buffer.writeln('      return null;');
    buffer.writeln('    }');
    buffer.writeln('    switch (value) {');

    final groupedByCode = <String, List<String>>{};
    for (final combo in combinations) {
      groupedByCode
          .putIfAbsent(combo.languageCode, () => [])
          .add(combo.enumName);
    }

    for (final entry in groupedByCode.entries) {
      buffer.writeln("      case '${entry.key}':");
      buffer.writeln(
        '        return AllLanguagesEnum.${entry.value.first}; // Default to first available',
      );
    }

    buffer.writeln('    }');
    buffer.writeln('    return null;');
    buffer.writeln('  }');
    buffer.writeln('}');
    buffer.writeln();

    // Generate main class
    buffer.writeln(
      '/// Common language codes from BCP-47 with multilingual display names',
    );
    buffer.writeln('class AllLanguages extends FhirCodeEnum {');
    buffer.writeln('  // Private underscore constructor for internal use.');
    buffer.writeln('  const AllLanguages._({');
    buffer.writeln('    required super.valueString,');
    buffer.writeln('    this.valueEnum,');
    buffer.writeln('    super.system,');
    buffer.writeln('    super.version,');
    buffer.writeln('    super.display,');
    buffer.writeln('    super.element,');
    buffer.writeln('    super.id,');
    buffer.writeln('    super.extension_,');
    buffer.writeln('    super.disallowExtensions,');
    buffer.writeln('  }) : super._();');
    buffer.writeln();

    // Factory constructor
    buffer.writeln('  /// Public factory constructor');
    buffer.writeln('   // ignore: sort_unnamed_constructors_first');
    buffer.writeln('  factory AllLanguages(');
    buffer.writeln('    String? rawValue, {');
    buffer.writeln('    FhirUri? system,');
    buffer.writeln('    FhirString? version,');
    buffer.writeln('    FhirString? display,');
    buffer.writeln('    Element? element,');
    buffer.writeln('    FhirString? id,');
    buffer.writeln('    List<FhirExtension>? extension_,');
    buffer.writeln('    bool? disallowExtensions,');
    buffer.writeln('  }) {');
    buffer.writeln(
      '    final valueString = rawValue != null ? FhirCode._validateCode(rawValue) : null;',
    );
    buffer.writeln(
      '    final valueEnum = AllLanguagesEnum.fromString(valueString);',
    );
    buffer.writeln('    return AllLanguages._(');
    buffer.writeln('      valueString: valueString,');
    buffer.writeln('      valueEnum: valueEnum,');
    buffer.writeln('      system: system,');
    buffer.writeln('      version: version,');
    buffer.writeln('      display: display,');
    buffer.writeln('      element: element,');
    buffer.writeln('      id: id,');
    buffer.writeln('      extension_: extension_,');
    buffer.writeln('      disallowExtensions: disallowExtensions,');
    buffer.writeln('    );');
    buffer.writeln('  }');
    buffer.writeln();

    // fromJson factory
    buffer.writeln(
      '  /// Factory constructor to create [AllLanguages] from JSON.',
    );
    buffer.writeln(
      '  factory AllLanguages.fromJson(Map<String, dynamic> json) {',
    );
    buffer.writeln("    final value = json['value'] as String?;");
    buffer.writeln('    final valueEnum = AllLanguagesEnum.fromString(value);');
    buffer.writeln(
      "    final elementJson = json['_value'] as Map<String, dynamic>?;",
    );
    buffer.writeln(
      '    final element = elementJson != null ? Element.fromJson(elementJson) : null;',
    );
    buffer.writeln('    if (value == null && element != null) {');
    buffer.writeln(
      '      return AllLanguages._(valueString: null, element: element);',
    );
    buffer.writeln('    } else if (value == null && element == null) {');
    buffer.writeln(
      "      throw ArgumentError('AllLanguages cannot be constructed from JSON.');",
    );
    buffer.writeln('    }');
    buffer.writeln('    return AllLanguages._(');
    buffer.writeln('      valueString: value,');
    buffer.writeln('      valueEnum: valueEnum,');
    buffer.writeln('      element: element,');
    buffer.writeln('    );');
    buffer.writeln('  }');
    buffer.writeln();

    buffer.writeln('  /// An actual enum that can be used for AllLanguages');
    buffer.writeln('  final AllLanguagesEnum? valueEnum;');
    buffer.writeln();

    // Generate static constants
    for (final combo in combinations) {
      buffer.writeln(
        '  /// ${combo.displayText} (${combo.languageCode} in ${combo.displayLanguage})',
      );
      buffer.writeln(
        '  static const AllLanguages ${combo.enumName} = AllLanguages._(',
      );
      buffer.writeln("    valueString: '${combo.languageCode}',");
      buffer.writeln('    valueEnum: AllLanguagesEnum.${combo.enumName},');
      buffer.writeln("    system: FhirUri._(valueString: 'urn:ietf:bcp:47'),");
      buffer.writeln(
        "    display: FhirString._(valueString: '${_escapeString(combo.displayText)}'),",
      );
      buffer.writeln('  );');
      buffer.writeln();
    }

    // Values list
    buffer.writeln('  /// List of all enum-like values');
    buffer.writeln('  static final List<AllLanguages> values = [');
    for (final combo in combinations) {
      buffer.writeln('    ${combo.enumName},');
    }
    buffer.writeln('  ];');
    buffer.writeln();

    // Standard methods (withElement, toJson, toString, clone, copyWith)
    buffer.writeln('  /// Returns the enum value with an element attached');
    buffer.writeln('  AllLanguages withElement(Element? newElement) {');
    buffer.writeln('    return AllLanguages._(');
    buffer.writeln('      valueString: valueString,');
    buffer.writeln('      element: newElement,');
    buffer.writeln('    );');
    buffer.writeln('  }');
    buffer.writeln();

    buffer.writeln(
      '  /// Serializes the instance to JSON with standardized keys',
    );
    buffer.writeln('  @override');
    buffer.writeln('  Map<String, dynamic> toJson() => {');
    buffer.writeln(
      "    'value': (valueString?.isEmpty ?? false) ? null : valueString,",
    );
    buffer.writeln("    if (element != null) '_value': element!.toJson(),");
    buffer.writeln('  };');
    buffer.writeln();

    buffer.writeln('  /// String representation');
    buffer.writeln('  @override');
    buffer.writeln("  String toString() => valueString ?? '';");
    buffer.writeln();

    buffer.writeln('  @override');
    buffer.writeln('  AllLanguages clone() => copyWith();');
    buffer.writeln();

    buffer.writeln(
      '  /// Creates a new instance with the specified fields replaced.',
    );
    buffer.writeln('  @override');
    buffer.writeln('  AllLanguagesCopyWithImpl<AllLanguages> get copyWith =>');
    buffer.writeln('      AllLanguagesCopyWithImpl<AllLanguages>(');
    buffer.writeln('        this,');
    buffer.writeln('        (v) => v as AllLanguages,');
    buffer.writeln('      );');
    buffer.writeln('}');
    buffer.writeln();

    // CopyWith implementation
    buffer.writeln(
      '/// The generated implementation of the copyWith helper for AllLanguages.',
    );
    buffer.writeln(
      r'class AllLanguagesCopyWithImpl<T> extends $FhirCodeCopyWithImpl<T> {',
    );
    buffer.writeln('  /// Constructor for the copyWith implementation.');
    buffer.writeln('  AllLanguagesCopyWithImpl(super._value, super._then);');
    buffer.writeln();
    buffer.writeln('  @override');
    buffer.writeln('  T call({');
    buffer.writeln('    Object? newValue = fhirSentinel,');
    buffer.writeln('    Object? element = fhirSentinel,');
    buffer.writeln('    Object? id = fhirSentinel,');
    buffer.writeln('    Object? extension_ = fhirSentinel,');
    buffer.writeln('    Object? disallowExtensions = fhirSentinel,');
    buffer.writeln('  }) {');
    buffer.writeln(
      '    if (!identical(newValue, fhirSentinel) && newValue is! String?) {',
    );
    buffer.writeln('      throw ArgumentError(');
    buffer.writeln(
      r"        'newValue must be a String or null, but found ${newValue.runtimeType}',",
    );
    buffer.writeln("        'newValue',");
    buffer.writeln('      );');
    buffer.writeln('    }');
    buffer.writeln('    return _then(');
    buffer.writeln('      AllLanguages(');
    buffer.writeln('        identical(newValue, fhirSentinel)');
    buffer.writeln('            ? _value.valueString');
    buffer.writeln('            : newValue as String?,');
    buffer.writeln('        element: identical(element, fhirSentinel)');
    buffer.writeln('            ? _value.element');
    buffer.writeln('            : element as Element?,');
    buffer.writeln(
      '        id: identical(id, fhirSentinel) ? _value.id : id as FhirString?,',
    );
    buffer.writeln('        extension_: identical(extension_, fhirSentinel)');
    buffer.writeln('            ? _value.extension_');
    buffer.writeln('            : extension_ as List<FhirExtension>?,');
    buffer.writeln(
      '        disallowExtensions: identical(disallowExtensions, fhirSentinel)',
    );
    buffer.writeln('            ? _value.disallowExtensions');
    buffer.writeln('            : disallowExtensions as bool?,');
    buffer.writeln('      ),');
    buffer.writeln('    );');
    buffer.writeln('  }');
    buffer.writeln('}');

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
