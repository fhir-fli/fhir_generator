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

String _buildEnumStringWithComments(
  String enumName,
  List<Map<String, String>> enumValuesWithComments,
  Map<String, dynamic> valueSet,
  bool needsElementOnly,
) {
  final buffer = StringBuffer()
    ..writeln(
      '// ignore_for_file: constant_identifier_names, lines_longer_than_80_chars, unused_element, flutter_style_todos\n',
    )
    ..writeln("import 'package:fhir_r4/fhir_r4.dart';");

  if (valueSet.containsKey('description')) {
    final description = _sanitizeComment(
      valueSet['description'].toString(),
    );
    buffer.writeln('/// $description');
  }

  buffer.writeln('enum $enumName {');

  final addedEnumValues = <String>{};

  for (final value in enumValuesWithComments) {
    final code = value['code']!;
    final display = value['display']!;
    final definition = value['definition']!;

    var validEnumValue = _toValidEnumValue(code);

    // Ensure uniqueness by checking if the value already exists
    var duplicateCounter = 1;
    while (addedEnumValues.contains(validEnumValue)) {
      validEnumValue = '${_toValidEnumValue(code)}_${duplicateCounter++}';
    }

    // Add the valid enum value to the set of added values
    addedEnumValues.add(validEnumValue);

    buffer
      ..writeln('  /// Display: $display')
      ..writeln('  /// Definition: $definition')
      ..writeln("  $validEnumValue('$code'),");
  }

  if (needsElementOnly) {
    buffer
      ..writeln(
        '  /// For instances where an Element is present but not value\n',
      )
      ..writeln("  elementOnly(''),");
  }

  buffer
    ..writeln(';\n')
    ..writeln('  const $enumName(this.fhirCode, [this.element]);\n')
    ..writeln('  /// The String value of this enum')
    ..writeln('  final String fhirCode;')
    ..writeln('  /// The Element value of this enum')
    ..writeln('  final Element? element;\n')
    ..writeln('  /// Serializes the instance to JSON with standardized keys')
    ..writeln('  Map<String, dynamic> toJson() => {')
    ..writeln("    'value': fhirCode.isEmpty ? null : fhirCode,")
    ..writeln("    if (element != null) '_value': element!.toJson(),")
    ..writeln('  };\n')
    ..writeln(
      '  /// Converts a list of JSON values to a list of [$enumName] instances.',
    )
    ..writeln('  static $enumName fromJson(Map<String, dynamic> json,) {')
    ..writeln("    final value = json['value'] as String?;")
    ..writeln('    final elementJson =')
    ..writeln("        json['_value'] as Map<String, dynamic>?;")
    ..writeln('    final element = elementJson != null')
    ..writeln('        ? Element.fromJson(elementJson)')
    ..writeln('        : null;')
    ..writeln('    if (value == null && element != null) {')
    ..writeln('      return $enumName.elementOnly.withElement(element,);')
    ..writeln('    }')
    ..writeln('    return $enumName.values.firstWhere(')
    ..writeln('      (e) => e.fhirCode == value,')
    ..writeln('    );')
    ..writeln('  }\n')
    ..writeln('  /// Returns the enum value with an element')
    ..writeln('  $enumName withElement(Element? newElement) {')
    ..writeln('    return $enumName.fromJson({')
    ..writeln("      'value': fhirCode,")
    ..writeln("      '_value': newElement?.toJson(),")
    ..writeln('    });')
    ..writeln('  }')
    ..writeln('}\n');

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
      .replaceAll('-', '_')
      .replaceAll(' ', '_')
      .replaceAll('/', '_')
      .replaceAll('.', '_')
      .replaceAll('+', '_')
      .replaceAll(':', '_');

  // Append an underscore to avoid reserved words like `element`
  if (modifiedValue == 'element' || modifiedValue == 'Element') {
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
  return comment
      .replaceAll(RegExp(r'[\r\n]+'), ' ')
      .replaceAll(RegExp('[ ]{2,}'), ' ')
      .trim();
}
