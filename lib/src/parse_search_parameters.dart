// ignore_for_file: missing_whitespace_between_adjacent_strings

import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/fhir_generator.dart';

void parseSearchParameters(FhirVersionConfig config) {
  final file =
      File(config.searchParametersPath); // Use the constant from consts.dart
  final jsonString = file.readAsStringSync();
  final data = jsonDecode(jsonString) as Map<String, dynamic>;

  final resourceParameters = _extractSearchParameters(data);

  // Create the searches directory if it doesn't exist
  final dir = Directory(config.searchesDirectory); // Use constant
  if (!dir.existsSync()) {
    dir.createSync();
  }

  // Generate Dart files for each resource type
  _generateSearchFiles(resourceParameters, config);

  // Update exports for searches.dart
  _updateSearchExports(config);
}

// Extracts search parameters from the JSON data
Map<String, List<Map<String, String>>> _extractSearchParameters(
  Map<String, dynamic> data,
) {
  final resourceParameters = <String, List<Map<String, String>>>{};

  for (final dynamic entry in data['entry'] as List<dynamic>) {
    final resource =
        (entry as Map<String, dynamic>)['resource'] as Map<String, dynamic>;
    final baseList = resource['base'] as List<dynamic>;
    final code = resource['code'] as String;
    final type = resource['type'] as String;
    final components = resource['component'] as List<dynamic>?;
    final expression = resource['expression'] as String?;

    for (final base in baseList) {
      var resourceType = base as String;

      // R6 ballot data bug: the SearchParameters of several new resources
      // (ClinicalAssessment, DeviceAlert, InsuranceProduct,
      // MolecularDefinition, PersonalRelationship) declare `base: [Resource]`
      // instead of their actual resource. Every genuine Resource-level
      // parameter has an underscore code (_id, _lastUpdated, ...), so a
      // non-underscore code based on Resource is a misattribution — recover
      // the intended resource from the expression's leading path segment.
      if (resourceType == 'Resource' && !code.startsWith('_')) {
        final prefix = expression?.split(RegExp('[. (]')).first;
        if (prefix != null &&
            prefix != 'Resource' &&
            RegExp(r'^[A-Z][A-Za-z]+$').hasMatch(prefix)) {
          resourceType = prefix;
        }
      }

      resourceParameters.putIfAbsent(
        resourceType,
        () => <Map<String, String>>[],
      );

      if (components != null && components.isNotEmpty) {
        _addCompositeParameters(
          resourceType,
          code,
          components,
          resourceParameters,
        );
      } else {
        resourceParameters[resourceType]!.add(
          <String, String>{'code': code, 'type': type},
        );
      }
    }
  }
  return resourceParameters;
}

// Adds composite search parameters to the resource parameters
void _addCompositeParameters(
  String resourceType,
  String code,
  List<dynamic> components,
  Map<String, List<Map<String, String>>> resourceParameters,
) {
  for (final component in components) {
    final componentDetails = component as Map<String, dynamic>;
    final componentCode = componentDetails['code'] as String? ?? '';
    final componentType = componentDetails['type'] as String?;

    if (componentCode.isNotEmpty) {
      resourceParameters[resourceType]!.add(
        <String, String>{
          'code': '$code-$componentCode',
          if (componentType != null && componentType.isNotEmpty)
            'type': componentType,
        },
      );
    }
  }
}

// Generates search files for each resource type
void _generateSearchFiles(
  Map<String, List<Map<String, String>>> resourceParameters,
  FhirVersionConfig config,
) {
  final fhirVersion = config.packageName;
  for (final entry in resourceParameters.entries) {
    final resourceType = entry.key;
    if (resourceType != 'DomainResource' &&
        resourceType != 'CanonicalResource' &&
        resourceType != 'MetadataResource') {
      final className = 'Search$resourceType';
      final parameters = entry.value;

      final buffer = StringBuffer()
        ..writeln('// This file is auto-generated. Do not edit directly.\n\n')
        ..writeln('// ignore_for_file: avoid_returning_this\n')
        ..writeln("import 'package:$fhirVersion/$fhirVersion.dart';")
        ..writeln(
            "import 'package:${fhirVersion}_at_rest/${fhirVersion}_at_rest.dart';");

      final extendClause = resourceType == 'Resource'
          ? 'extends RestfulParameters '
          : 'extends SearchResource ';

      buffer
        ..writeln('/// A class to build query parameters for RESTful '
            'requests for \n/// the [${className.replaceFirst('Search', '')}] '
            'resource.')
        ..writeln('class $className $extendClause{');

      // Write methods for each parameter
      for (final param in parameters) {
        _writeSearchParameterMethod(buffer, param, resourceType);
      }

      buffer.writeln('}\n');

      // Write to individual file in the searches directory
      File(
        '${config.searchesDirectory}/search_${resourceType.toLowerCase()}.dart',
      ).writeAsStringSync(buffer.toString());
    }
  }
}

// Writes a search parameter method for the given parameter
void _writeSearchParameterMethod(
  StringBuffer buffer,
  Map<String, String> param,
  String resourceType,
) {
  // The wire name sent to the server must be the SearchParameter.code from
  // the spec, verbatim (hyphens and all: address-city, value-quantity, ...).
  // The underscored form exists ONLY to derive the Dart method name.
  final wireCode = param['code']!;
  final paramCode = wireCode.replaceAll('-', '_');
  final paramType = param['type']!;
  final methodName = _toPascalCase(paramCode);
  final functionName =
      _methodName(methodName).resourceTypeIfResource(resourceType);
  final methodSignature = '  Search$resourceType $functionName';

  switch (paramType) {
    case 'date':
      buffer
        ..writeln(
          '/// a date search for [$functionName] in the resource \n/// [$resourceType]',
        )
        ..writeln('$methodSignature(FhirDateTime value, '
            '{SearchModifier? modifier,}) {')
        ..writeln("    final paramValue = "
            r"(modifier != null ? '${modifier.toString()}${value.toString()}' : value.toString());")
        ..writeln("    addParameterValue('$wireCode', paramValue);")
        ..writeln('    return this;')
        ..writeln('  }\n');
    case 'token':
      buffer
        ..writeln(
          '/// a token search for [$functionName] in the resource \n/// [$resourceType]',
        )
        ..writeln('$methodSignature(FhirString value, '
            '{FhirUri? system, SearchModifier? modifier,}) {')
        ..writeln("    final paramValue = system != null ? "
            r"(modifier != null ? '${modifier.toString()}${system.toString()}|${value.toString()}' : '${system.toString()}|${value.toString()}') : (modifier != null ? '${modifier.toString()}${value.toString()}' : value.toString());")
        ..writeln("    addParameterValue('$wireCode', paramValue);")
        ..writeln('    return this;')
        ..writeln('  }\n');
    case 'string':
      buffer
        ..writeln(
          '/// a string search for [$functionName] in the resource \n/// [$resourceType]',
        )
        ..writeln('$methodSignature(FhirString value, '
            '{SearchModifier? modifier,}) {')
        ..writeln('    if (modifier != null && '
            "!['eq', 'ne'].contains(modifier.toString())) {")
        ..writeln(r"      throw ArgumentError('Modifier $modifier not allowed"
            " for string type');")
        ..writeln('    }')
        ..writeln("    final paramValue = "
            r"(modifier != null ? '${modifier.toString()}${value.toString()}' : value.toString());")
        ..writeln("    addParameterValue('$wireCode', paramValue);")
        ..writeln('    return this;')
        ..writeln('  }\n');
    case 'number':
      buffer
        ..writeln(
          '/// a numerical search for [$functionName] in the resource \n/// [$resourceType]',
        )
        ..writeln('$methodSignature(FhirDecimal value, '
            '{FhirString? unit, FhirUri? system, SearchModifier? modifier,}) {')
        ..writeln('    if (modifier != null && '
            "!['gt', 'lt', 'ge', 'le', 'ap'].contains(modifier.toString())) {")
        ..writeln(r"      throw ArgumentError('Modifier $modifier not allowed "
            "for $paramType type');")
        ..writeln('    }')
        ..writeln('    final paramValue = modifier != null')
        ..writeln(r"        ? '${modifier}${value}|${system?.toString() ?? ''}|'")
        ..writeln(r"            '${unit?.toString() ?? ''}'")
        ..writeln(r"        : '${value}|${system?.toString() ?? ''}|'")
        ..writeln(r"            '${unit?.toString() ?? ''}';")
        ..writeln("    addParameterValue('$wireCode', paramValue);")
        ..writeln('    return this;')
        ..writeln('  }\n');

    case 'quantity':
      buffer
        ..writeln(
          '/// a quantity search for [$functionName] in the resource \n/// [$resourceType]',
        )
        ..writeln('$methodSignature(FhirDecimal value, '
            '{FhirString? unit, FhirUri? system, SearchModifier? modifier,}) {')
        ..writeln('    if (modifier != null && '
            "!['gt', 'lt', 'ge', 'le', 'ap'].contains(modifier.toString())) {")
        ..writeln(r"      throw ArgumentError('Modifier $modifier not allowed "
            "for $paramType type');")
        ..writeln('    }')
        ..writeln('    final paramValue = modifier != null')
        ..writeln(r"        ? '${modifier}${value}|${system?.toString() ?? ''}|'")
        ..writeln(r"            '${unit?.toString() ?? ''}'")
        ..writeln(r"        : '${value}|${system?.toString() ?? ''}|'")
        ..writeln(r"            '${unit?.toString() ?? ''}';")
        ..writeln("    addParameterValue('$wireCode', paramValue);")
        ..writeln('    return this;')
        ..writeln('  }\n');
    case 'uri':
      buffer
        ..writeln(
          '/// a uri search for [$functionName] in the resource \n/// [$resourceType]',
        )
        ..writeln('$methodSignature(FhirUri value, '
            '{SearchModifier? modifier,}) {')
        ..writeln("    final paramValue = "
            r"(modifier != null ? '${modifier.toString()}${value.toString()}' : value.toString());")
        ..writeln("    addParameterValue('$wireCode', paramValue);")
        ..writeln('    return this;')
        ..writeln('  }\n');
  }
}

// Updates the export files: the in-directory barrel
// (searches/searches.dart) and the package-level one (lib/src/searches.dart,
// which is what the package barrel actually exports).
void _updateSearchExports(FhirVersionConfig config) {
  final searchDir = Directory(config.searchesDirectory);
  final files = searchDir
      .listSync()
      .whereType<File>()
      .where((File file) => file.path.endsWith('.dart'))
      .map((File file) => file.path.split('/').last)
      .where((String file) => file != 'searches.dart')
      .toList()
    ..sort();

  File('${config.searchesDirectory}/searches.dart').writeAsStringSync(
    '${files.map((String file) => "export '$file';").join('\n')}\n',
  );

  final parentBarrel =
      File('${Directory(config.searchesDirectory).parent.path}/searches.dart');
  parentBarrel.writeAsStringSync(
    '${files.map((String file) => "export 'searches/$file';").join('\n')}\n',
  );
}

String _methodName(String name) {
  final reservedWords = <String>['class', 'case'];
  final newName = name.substring(0, 1).toLowerCase() + name.substring(1);
  return reservedWords.contains(newName) ? '${newName}_' : newName;
}

// Helper function to convert snake_case to PascalCase
String _toPascalCase(String text) {
  return text
      .split('_')
      .map(
        (String word) =>
            word.isEmpty ? '' : word[0].toUpperCase() + word.substring(1),
      )
      .join();
}
