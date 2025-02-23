import 'dart:io';
import 'package:fhir_generator/fhir_generator.dart';

void writeEnums(Generator generator) {
  for (final valueSetUrl in generator.valueSets) {
    final valueSet = generator.codesAndVS[valueSetUrl];
    if (valueSet == null) {
      // print('ValueSetUrl not Found: $valueSetUrl');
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
      // print('No enum values found for ValueSet: $valueSetUrl');
      continue;
    }

    final enumString = _buildEnumStringWithComments(
      enumName,
      enumValuesWithComments,
      valueSet,
      needsElementOnly,
    );

    writeEnumToFile(enumName, enumString);
  }
  _generateEnumExports();
}

void _generateEnumExports() {
  final exportEnums = <String>[];
  final enumDirectory = Directory('$fhirDirectory/enums');

  if (enumDirectory.existsSync()) {
    for (final file in enumDirectory.listSync()) {
      if (file is File && !file.path.endsWith('enums.dart')) {
        exportEnums.add("export '${file.path.split('/').last}';\n");
      }
    }
  }

  exportEnums.sort();
  writeEnumToFile('enums', exportEnums.join());
}

String getEnumNameFromValueSet(
  String valueSetUrl,
  Map<String, dynamic> valueSet,
  Map<String, String> nameMap,
) {
  final valueSetName = valueSet['name'] as String? ??
      valueSet['title'] as String? ??
      valueSetUrl.split('/').last.split('|').first;

  final enumName = valueSetName.upperCamelCase;
  if (enumName.isResource ||
      nameMap.containsKey(enumName.toLowerCase()) ||
      nameMap.containsValue(enumName.toLowerCase()) ||
      enumNameOverlaps.contains(enumName.toLowerCase())) {
    return '${enumName}Enum';
  }
  return enumName;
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

String fixValueDotValue(String value) =>
    ['value', 'equals', 'validate', 'id', 'copy'].contains(value)
        ? '${value}_'
        : value == 'extension_'
            ? 'extensionValue'
            : value;

String _buildEnumStringWithComments(
  String enumName,
  List<Map<String, String>> enumValuesWithComments,
  Map<String, dynamic> valueSet,
  bool needsElementOnly,
) {
  final buffer = StringBuffer()
    ..writeln(
      '// ignore_for_file: unused_element_parameter, non_constant_identifier_names\n',
    )
    ..writeln("import 'package:fhir_r4/fhir_r4.dart';");

  if (valueSet.containsKey('description')) {
    final description = _sanitizeComment(
      valueSet['description'].toString(),
    );
    buffer.writeln('/// $description');
  }

  buffer
    ..writeln('class $enumName extends FhirCodeEnum {')
    ..writeln('  // Private constructor for internal use (like enum)')
    ..writeln('  $enumName._(')
    ..writeln('    super.value,{')
    ..writeln('    super.system,')
    ..writeln('    super.version,')
    ..writeln('    super.display,')
    ..writeln('    super.element,')
    ..writeln('    super.id,')
    ..writeln('    super.extension_,')
    ..writeln('    super.disallowExtensions,')
    ..writeln("    super.objectPath = 'Code',")
    ..writeln('  });\n')
    ..writeln('  /// Create empty [$enumName] with element only')
    ..writeln("  factory $enumName.empty() => $enumName._('');\n")
    ..writeln('  /// Factory constructor to create [$enumName] from JSON.')
    ..writeln('  factory $enumName.fromJson(Map<String, dynamic> json,) {')
    ..writeln("    final value = json['value'] as String?;")
    ..writeln('    final elementJson =')
    ..writeln("        json['_value'] as Map<String, dynamic>?;")
    ..writeln('    final element = elementJson != null')
    ..writeln('        ? Element.fromJson(elementJson)')
    ..writeln('        : null;')
    ..writeln('    if (value == null && element != null) {')
    ..writeln('      return $enumName.elementOnly.withElement(element);')
    ..writeln('    } else if (value == null && element == null){')
    ..writeln(
      "throw ArgumentError('$enumName cannot be constructed from JSON.',);",
    )
    ..writeln('}    return $enumName._(value, element: element,);')
    ..writeln('  }\n');

  final addedEnumValues = <EnumValue>[];

  for (final value in enumValuesWithComments) {
    final code = value['code']!;
    final display = value['display']!;
    final definition = value['definition']!;
    final validEnumValue = _toValidEnumValue(code);
    final index = addedEnumValues.indexWhere(
      (e) => e.value == validEnumValue,
    );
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
  for (final value in addedEnumValues) {
    buffer
      ..writeln('    /// ${value.value}')
      ..writeln('  static final $enumName ${fixValueDotValue(value.value)} '
          '= $enumName._(')
      ..writeln("    '${value.code}',")
      ..writelnIf(
        condition: valueSet['url'] != null,
        content: "    system: '${valueSet['url']}'.toFhirUri,",
      )
      ..writelnIf(
        condition: valueSet['version'] != null,
        content: "    version: '${valueSet['version']}'.toFhirString,",
      )
      ..writeln('    display: ${_sanitizeDisplay(value.display)}.toFhirString,')
      ..writeln('  );');
  }

  buffer
    ..writeln(
      '  /// For instances where an Element is present but not value\n',
    )
    ..writeln(
      "  static final $enumName elementOnly = $enumName._('');\n",
    )
    ..writeln('  /// List of all enum-like values')
    ..writeln('  static final List<$enumName> values = [');

  for (final value in addedEnumValues) {
    buffer.writeln('    ${fixValueDotValue(value.value)},');
  }

  buffer
    ..writeln('];\n')
    ..writeln('/// Clones the current instance')
    ..writeln('@override')
    ..writeln('$enumName clone() =>')
    ..writeln(
      '$enumName._(value, element: element?.clone() as Element?,);\n',
    )
    ..writeln('  /// Returns the enum value with an element attached')
    ..writeln('  $enumName withElement(Element? newElement) {')
    ..writeln('    return $enumName._( value, element: newElement,);')
    ..writeln('  }\n')
    ..writeln('  /// Serializes the instance to JSON with standardized keys')
    ..writeln('@override')
    ..writeln('  Map<String, dynamic> toJson() => {')
    ..writeln("    'value': (value?.isEmpty ?? false) ? null : value,")
    ..writeln("    if (element != null) '_value': element!.toJson(),")
    ..writeln('  };\n')
    ..writeln('  /// String representation')
    ..writeln('  @override')
    ..writeln("  String toString() => value ?? '';")
    ..writeln('\n')
    ..writeln('/// Creates a modified copy with updated properties.')
    ..writeln('@override')
    ..writeln('$enumName copyWith({')
    ..writeln('String? newValue,')
    ..writeln('Element? element,')
    ..writeln('FhirString? id,')
    ..writeln('List<FhirExtension>? extension_,')
    ..writeln('Map<String, dynamic>? userData,')
    ..writeln('List<String>? formatCommentsPre,')
    ..writeln('List<String>? formatCommentsPost,')
    ..writeln('List<dynamic>? annotations,')
    ..writeln('bool? disallowExtensions,')
    ..writeln('String? objectPath,')
    ..writeln('}) {')
    ..writeln('if ((newValue ?? value) is! int) {')
    ..writeln(
      r"throw ArgumentError('Invalid input for FhirInteger: $newValue');",
    )
    ..writeln('}')
    ..writeln('return $enumName._(')
    ..writeln(' newValue ?? value,')
    ..writeln('element: (element ?? this.element)?.copyWith(')
    ..writeln('userData: userData ?? this.element?.userData,')
    ..writeln(
      'formatCommentsPre: formatCommentsPre ?? '
      'this.element?.formatCommentsPre,',
    )
    ..writeln('formatCommentsPost:')
    ..writeln('formatCommentsPost ?? this.element?.formatCommentsPost,')
    ..writeln('annotations: annotations ?? this.element?.annotations,')
    ..writeln('),')
    ..writeln(
      'disallowExtensions: disallowExtensions ?? this.disallowExtensions,',
    )
    ..writeln('objectPath: objectPath ?? this.objectPath,')
    ..writeln(');')
    ..writeln('}}');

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
  if(newComment.contains("'")){
    return '"$newComment"';
  }else{
    return "'$newComment'";
  }
}
