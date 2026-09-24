// Shared by write_enums.dart (immutable FHIR code classes) and
// write_builder_enums.dart (the mapping package's mutable builders). Both
// writers used to carry their own copy of every function here, and the copies
// drifted (`identical` was reserved in one and not the other).

import 'package:fhir_generator/fhir_generator.dart';

bool needsElementOnly(List<Map<String, String>> enumValues) {
  return true; // Logic for determining if `elementOnly` is needed.
}

List<Map<String, String>> extractEnumValuesWithComments(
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
          extractEnumValuesFromCodeSystemWithComments(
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
          'display': sanitizeComment(concept['display'] as String? ?? ''),
          'definition': sanitizeComment(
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
      extractEnumValuesFromCodeSystemWithComments(
        resource,
        system: resource['url'] as String?,
      ),
    );
  }

  return enumValuesWithComments;
}

List<Map<String, String>> extractEnumValuesFromCodeSystemWithComments(
  Map<String, dynamic> codeSystem, {
  String? system,
}) {
  final enumValuesWithComments = <Map<String, String>>[];
  final version = codeSystem['version'] as String?;

  void processConcepts(List<Map<String, dynamic>> concepts) {
    for (final concept in concepts) {
      enumValuesWithComments.add({
        'code': concept['code'] as String,
        'display': sanitizeComment(concept['display'] as String? ?? ''),
        'definition': sanitizeComment(concept['definition'] as String? ?? ''),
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

String fixValueDotValue(String value) =>
    ['value', 'equals', 'validate', 'id', 'copy'].contains(value)
        ? '${value}_'
        : value == 'extension_'
        ? 'extensionValue'
        : value.endsWith('_')
        ? '${value.substring(0, value.length - 1).snakeCaseToCamelCase}_'
        : value.snakeCaseToCamelCase;

/// Names the generated enum member cannot use because the enum class itself
/// declares or calls them (`element`, `display`, `contains`, ...). A caller
/// adds its own in [alsoReserved]: the immutable enum class calls
/// `identical()`, so `GraphCompartmentRule` gets `identical_` there, while the
/// builder enum, which never calls it, keeps `identical` (both are published
/// API and must stay as they are).
String toValidEnumValue(
  String value, {
  Set<String> alsoReserved = const <String>{},
}) {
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
    'system',
    'index',
    ...alsoReserved,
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

/// The plain Dart `enum` behind a generated FHIR code class: `<name>Enum` for
/// the immutable classes, `<name>BuilderEnum` for the mapping builders
/// ([suffix] is that tail).
String writeRealEnum(
  String enumName,
  List<EnumValue> addedEnumValues, {
  required String suffix,
}) {
  final thisEnum = '$enumName$suffix';
  final buffer =
      StringBuffer()
        ..writeln('/// Actual enum for $enumName')
        ..writeln('enum $thisEnum {');

  for (final value in addedEnumValues) {
    buffer
      ..writeln('  /// ${value.code}')
      ..writeln('  ${fixValueDotValue(value.value)},');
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
      ..writeln('    case $thisEnum.${fixValueDotValue(value.value)}:')
      ..writeln("      return '${value.code}';");
  }
  buffer
    ..writeln('}\n}')
    ..writeln(
      '/// Converts a string/JSON value to the corresponding enum value.',
    )
    ..writeln('static $thisEnum? fromJson(dynamic json) {')
    ..writeln('  if (json == null || json is! String) {')
    ..writeln('    return null;')
    ..writeln('  }')
    ..writeln(' return $thisEnum.fromString(json);')
    ..writeln('}\n');

  buffer
    ..writeln('/// Converts a string to the corresponding enum value.')
    ..writeln('static $thisEnum? fromString(String? value) {')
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
        '      return $thisEnum.${fixValueDotValue(value.value)};',
      );
  }
  buffer
    ..writeln('  }')
    ..writeln('  return null;')
    ..writeln('}\n}');
  return buffer.toString();
}

String sanitizeComment(String comment) {
  // Replace multiple newlines or carriage returns with a single space
  return formatComment(
    comment
        .replaceAll(RegExp(r'[\r\n]+'), ' ')
        .replaceAll(RegExp('[ ]{2,}'), ' ')
        .trim(),
  ).replaceFirst('/// ', '');
}

String sanitizeDisplay(String comment) {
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
