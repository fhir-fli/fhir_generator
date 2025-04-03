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

    final enumValuesWithComments =
        _extractEnumValuesWithComments(valueSet, generator.codesAndVS);

    final needsElementOnly = _needsElementOnly(enumValuesWithComments);

    if (enumValuesWithComments.isEmpty) {
      continue;
    }

    final enumString = _buildBuilderEnumStringWithComments(
      enumName,
      enumValuesWithComments,
      valueSet,
      needsElementOnly,
    );

    writeBuilderEnumToFile(enumName, enumString, config);
  }
  _generateBuilderEnumExports(config);
}

void _generateBuilderEnumExports(FhirVersionConfig config) {
  final exportEnums = <String>[];
  final enumDirectory =
      Directory('${config.builderDirectory}/primitive_types/enums');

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

bool _needsElementOnly(List<Map<String, String>> enumValues) {
  return true; // Logic for determining if `elementOnly` is needed.
}

List<Map<String, String>> _extractEnumValuesWithComments(
  Map<String, dynamic> resource,
  Map<String, Map<String, dynamic>> codesAndVS,
) {
  final enumValuesWithComments = <Map<String, String>>[];

  final compose = resource['compose'] as Map<String, dynamic>?;
  final includes = (compose?['include'] as List<dynamic>?)
          ?.whereType<Map<String, dynamic>>()
          .toList() ??
      <Map<String, dynamic>>[];

  for (final inclusion in includes) {
    final systemUrl = inclusion['system'] as String?;
    if (systemUrl != null) {
      final newCodings = codesAndVS[systemUrl];

      if (newCodings != null) {
        enumValuesWithComments.addAll(
          _extractEnumValuesFromCodeSystemWithComments(newCodings),
        );
      } else {
        // print('System URL $systemUrl not found in local data.');
      }
    }

    final concepts = (inclusion['concept'] as List<dynamic>?)
        ?.whereType<Map<String, dynamic>>()
        .toList();

    if (concepts != null) {
      for (final concept in concepts) {
        enumValuesWithComments.add({
          'code': concept['code'] as String,
          'display': _sanitizeComment(concept['display'] as String? ?? ''),
          'definition':
              _sanitizeComment(concept['definition'] as String? ?? ''),
        });
      }
    }
  }

  if (resource['resourceType'] == 'CodeSystem') {
    enumValuesWithComments.addAll(
      _extractEnumValuesFromCodeSystemWithComments(resource),
    );
  }

  return enumValuesWithComments;
}

List<Map<String, String>> _extractEnumValuesFromCodeSystemWithComments(
  Map<String, dynamic> codeSystem,
) {
  final enumValuesWithComments = <Map<String, String>>[];

  void processConcepts(List<Map<String, dynamic>> concepts) {
    for (final concept in concepts) {
      enumValuesWithComments.add({
        'code': concept['code'] as String,
        'display': _sanitizeComment(concept['display'] as String? ?? ''),
        'definition': _sanitizeComment(concept['definition'] as String? ?? ''),
      });

      final nestedConcepts = (concept['concept'] as List<dynamic>?)
          ?.whereType<Map<String, dynamic>>()
          .toList();
      if (nestedConcepts != null) {
        processConcepts(nestedConcepts);
      }
    }
  }

  final topLevelConcepts = (codeSystem['concept'] as List<dynamic>?)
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
            : value;

String _buildBuilderEnumStringWithComments(
  String enumName,
  List<Map<String, String>> enumValuesWithComments,
  Map<String, dynamic> valueSet,
  bool needsElementOnly,
) {
  final builderEnumName = '${enumName}Builder';

  final buffer = StringBuffer()
    // Linter ignores & library part
    ..writeln(
      '// ignore_for_file: unused_element_parameter, non_constant_identifier_names',
    )
    ..writeln("part of '../primitive_types.dart';\n");

  // If the ValueSet has a 'description', we add it as a doc comment
  if (valueSet.containsKey('description')) {
    final description = _sanitizeComment(valueSet['description'].toString());
    buffer.writeln('/// $description');
  }

  // Class header: define the class that extends FhirCodeEnumBuilder
  buffer
    ..writeln('class $builderEnumName extends FhirCodeEnumBuilder {')
    ..writeln('  // Private underscore constructor for internal use.')
    ..writeln('  $builderEnumName._({')
    ..writeln('    required super.valueString,')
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
    ..writeln('    return $builderEnumName._(')
    ..writeln('      valueString: valueString,')
    ..writeln('      system: system,')
    ..writeln('      version: version,')
    ..writeln('      display: display,')
    ..writeln('      element: element,')
    ..writeln('      id: id,')
    ..writeln('      extension_: extension_,')
    ..writeln('      disallowExtensions: disallowExtensions,')
    ..writeln('      objectPath: objectPath,')
    ..writeln('    );')
    ..writeln('  }\n')

    // empty() constructor if needed
    ..writeln('  /// Create empty [$builderEnumName] with element only')
    ..writeln(
      "  factory $builderEnumName.empty() => $builderEnumName._(valueString: '');\n",
    )

    // fromJson constructor
    ..writeln('  /// Factory constructor to create [$builderEnumName]')
    ..writeln('/// from JSON.')
    ..writeln(
        '  factory $builderEnumName.fromJson(Map<String, dynamic> json,) {')
    ..writeln("    final value = json['value'] as String?;")
    ..writeln(
      "    final elementJson = json['_value'] as Map<String, dynamic>?;",
    )
    ..writeln(
      '    final element = elementJson != null ? ElementBuilder.fromJson(elementJson) : null;',
    )
    ..writeln('    if (value == null && element != null) {')
    ..writeln('      return $builderEnumName.elementOnly.withElement(element);')
    ..writeln('    } else if (value == null && element == null) {')
    ..writeln(
      "      throw ArgumentError('$builderEnumName cannot be constructed from JSON.',);",
    )
    ..writeln('    }')
    ..writeln(
      '    return $builderEnumName._(valueString: value, element: element,);',
    )
    ..writeln('  }\n');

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
        ),
      );
    }
  }

  // Output static variables for known codes
  for (final value in addedEnumValues) {
    buffer
      ..writeln('  /// ${value.value}')
      ..writeln(
        '  static $builderEnumName ${_fixValueDotValue(value.value)} = $builderEnumName._(', // Removed 'final'
      )
      ..writeln("    valueString: '${value.code}',");
    // If there's a known system from valueSet, version, etc.:
    if (valueSet['url'] != null) {
      buffer.writeln("    system: '${valueSet['url']}'.toFhirUriBuilder,");
    }
    if (valueSet['version'] != null) {
      buffer.writeln(
          "    version: '${valueSet['version']}'.toFhirStringBuilder,");
    }
    buffer
      ..writeln(
          '    display: ${_sanitizeDisplay(value.display)}.toFhirStringBuilder,')
      ..writeln('  );');
  }

  // If you want an elementOnly static reference:
  buffer
    ..writeln('\n  /// For instances where an Element is present but not value')
    ..writeln(
      "  static $builderEnumName elementOnly = $builderEnumName._(valueString: '');\n", // Removed 'final'
    )
    ..writeln('  /// List of all enum-like values')
    ..writeln('  static List<$builderEnumName> values = ['); // Removed 'final'

  for (final value in addedEnumValues) {
    buffer.writeln('    ${_fixValueDotValue(value.value)},');
  }
  buffer
    ..writeln('  ];\n')
    ..writeln('  /// Clones the current instance')
    ..writeln('  @override')
    ..writeln('  $builderEnumName clone() =>')
    ..writeln(
      '    $builderEnumName._(valueString: valueString, element: element?.clone() as ElementBuilder?,);\n',
    )
    ..writeln('  /// Returns the enum value with an element attached')
    ..writeln('  $builderEnumName withElement(ElementBuilder? newElement,) {')
    ..writeln(
      '    return $builderEnumName._(valueString: valueString, element: newElement,);',
    )
    ..writeln('  }\n')
    ..writeln('  /// Serializes the instance to JSON with standardized keys')
    ..writeln('  @override')
    ..writeln('  Map<String, dynamic> toJson() => {')
    ..writeln(
        "    'value': (valueString?.isEmpty ?? false) ? null : valueString,")
    ..writeln("    if (element != null) '_value': element!.toJson(),")
    ..writeln('  };\n')
    ..writeln('  /// String representation')
    ..writeln('  @override')
    ..writeln("  String toString() => valueString ?? '';\n")
    ..writeln('  /// Creates a modified copy with updated properties.')
    ..writeln('  @override')
    ..writeln('  $builderEnumName copyWith({')
    ..writeln('    dynamic newValue,')
    ..writeln('    ElementBuilder? element,')
    ..writeln('    FhirStringBuilder? id,')
    ..writeln('    List<FhirExtensionBuilder>? extension_,')
    ..writeln('    Map<String, dynamic>? userData,')
    ..writeln('    List<String>? formatCommentsPre,')
    ..writeln('    List<String>? formatCommentsPost,')
    ..writeln('    List<dynamic>? annotations,')
    ..writeln('    bool? disallowExtensions,')
    ..writeln('    String? objectPath,')
    ..writeln('  }) {')
    ..writeln('    if (newValue is! String?) {')
    ..writeln(
      "      throw ArgumentError('Invalid input for $enumName: \$newValue',);",
    )
    ..writeln('    }')
    ..writeln('    return $builderEnumName._(')
    ..writeln('      valueString: newValue ?? valueString,')
    ..writeln('      element: (element ?? this.element)?.copyWith(')
    ..writeln('        userData: userData ?? this.element?.userData,')
    ..writeln(
      '        formatCommentsPre: formatCommentsPre ?? this.element?.formatCommentsPre,',
    )
    ..writeln(
      '        formatCommentsPost: formatCommentsPost ?? this.element?.formatCommentsPost,',
    )
    ..writeln('        annotations: annotations ?? this.element?.annotations,')
    ..writeln('      ),')
    ..writeln(
      '      disallowExtensions: disallowExtensions ?? this.disallowExtensions,',
    )
    ..writeln('      objectPath: objectPath ?? this.objectPath!,')
    ..writeln('    );')
    ..writeln('  }')
    ..writeln('}');

  return buffer.toString();
}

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
  final newComment = comment
      .replaceAll(RegExp(r'[\r\n]+'), ' ')
      .replaceAll(RegExp('[ ]{2,}'), ' ')
      .replaceAll('///', '')
      .replaceAll('  ', ' ')
      .trim();
  if (newComment.contains("'")) {
    return '"$newComment"';
  } else {
    return "'$newComment'";
  }
}
