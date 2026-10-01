import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/fhir_generator.dart';

void generateResourceUtils(FhirVersionConfig config) {
  // Parse the schema and get the resource types
  final resourceTypes = extractResourceTypes(config);
  ignoredClasses.forEach(resourceTypes.remove);
  resourceTypes
    ..removeWhere((element) => config.classNamesAdjusted.contains(element))
    ..addAll(config.classNamesAdjusted.map((e) => 'Fhir$e'))
    ..sort();

  // Generate the various files
  _generateFile(
    resourceTypes,
    _buildResourceFromJson,
    'resource_from_json.dart',
    config,
  );
  _generateFile(
    resourceTypes,
    _buildResourceNewId,
    'resource_new_id.dart',
    config,
  );
  _generateFile(
    resourceTypes,
    _buildResourceNewVersion,
    'resource_new_version.dart',
    config,
  );
  _generateFile(
    resourceTypes,
    _buildResourceTypesEnum,
    'resource_types_enum.dart',
    config,
  );

  final allTypes = extractAllTypes(config);
  _generateFile(
    allTypes,
    _buildFromType,
    'from_type.dart',
    config,
  );
  _generateFile(
    const <String>[],
    _buildErrorOperationOutcome,
    'error_operation_outcome.dart',
    config,
  );
}

/// The one-issue error OperationOutcome helper every package answers a
/// failure with. Emitted here, not hand-copied, so the three versions stay
/// the same bytes.
String _buildErrorOperationOutcome(
  List<String> _,
  String packageName,
  String _,
  FhirVersionConfig _,
) => '''
import 'package:$packageName/$packageName.dart';

/// One error issue in an OperationOutcome: the shape every package in this
/// family answered a failure with. Until 2026-10-01 each had its own copy
/// (bulk export, bulk import, the REST client, the mapping engine; twelve
/// across the three FHIR versions), and this file is emitted by
/// fhir_generator so the versions cannot drift again.
///
/// Severity is `error`. [code] defaults to `invalid`, the IssueType for
/// content or a request that could not be processed; [details] is the text
/// a person reads, [diagnostics] what the machine knows (a response body, an
/// exception message); [contained] keeps a resource with the complaint.
OperationOutcome errorOperationOutcome({
  String? details,
  String? diagnostics,
  IssueType code = IssueType.invalid,
  List<Resource>? contained,
}) =>
    OperationOutcome(
      contained: contained,
      issue: <OperationOutcomeIssue>[
        OperationOutcomeIssue(
          severity: IssueSeverity.error,
          code: code,
          details: details == null
              ? null
              : CodeableConcept(text: details.toFhirString),
          diagnostics: diagnostics?.toFhirString,
        ),
      ],
    );
''';

// Function to parse the fhir.schema.json and extract all resource types
List<String> extractAllTypes(FhirVersionConfig config) {
  final schemaFile = File(config.fhirSchemaPath);
  final schema =
      jsonDecode(schemaFile.readAsStringSync()) as Map<String, dynamic>;
  final definitions = schema['definitions'] as Map<String, dynamic>;
  return definitions.keys.toList();
}

// Function to parse the fhir.schema.json and extract all resource types
List<String> extractResourceTypes(FhirVersionConfig config) {
  final schemaFile = File(config.fhirSchemaPath);
  final schema =
      jsonDecode(schemaFile.readAsStringSync()) as Map<String, dynamic>;
  final definitions = schema['definitions'] as Map<String, dynamic>;

  // Extract resource types by checking if 'resourceType' exists in the
  //structure definitions
  final resourceTypes = <String>[];
  definitions.forEach((key, dynamic value) {
    if (value is Map<String, dynamic> &&
        value['properties'] != null &&
        (value['properties'] as Map<String, dynamic>)['resourceType'] != null) {
      resourceTypes.add(key);
    }
  });

  return resourceTypes;
}

// Function to avoid duplication when generating files
void _generateFile(
  List<String> resourceTypes,
  String Function(List<String>, String, String, FhirVersionConfig) builder,
  String fileName,
  FhirVersionConfig config,
) {
  final content = builder(
    resourceTypes,
    config.packageName,
    config.resourceType,
    config,
  );
  File('${config.fhirDirectory}/utils/$fileName').writeAsStringSync(content);
}

String _buildFromType(
  List<String> types,
  String fhirVersion,
  String fhirResourceType,
  FhirVersionConfig config,
) {
  final buffer =
      StringBuffer()
        ..writeln(
          "import 'package:fhir_${config.version}/fhir_${config.version}.dart';\n",
        )
        ..writeln(
          '/// This function accepts a dynamic value, and a String type and attmpts',
        )
        ..writeln(
          '/// to create that FhirType',
        )
        ..writeln('FhirBase? fromType(dynamic value, String type) {')
        ..writeln('  if(value == null) return null;')
        ..writeln('  final fhirType = type.toLowerCase();')
        ..writeln('  switch (fhirType) {');
  final dartTypes = <String>[];
  for (final type in types) {
    if (![
      'resourcelist',
      'base',
      'primitivetype',
    ].contains(type.toLowerCase())) {
      final fhirType = type.toLowerCase();
      final simpleFhirType = fhirType.replaceAll('_', '');
      var dartType = type.replaceAll('_', '').fhirToDartTypes;
      if (dartTypes.contains(dartType)) {
        if (dartType == 'EvidenceModelCharacteristicVariable') {
          continue;
        }
        dartType = '${dartType}1';
      }
      dartTypes.add(dartType);
      final lowerDartType = dartType.toLowerCase();
      if (type.isPrimitiveType) {
        buffer
          ..writeln("case '$lowerDartType':")
          ..writeln(
            'return value is Map<String, dynamic> ? '
            '$dartType.fromJson(value) : ',
          )
          ..writeln('$dartType.tryParse(value);');
        if (fhirType != lowerDartType) {
          buffer
            ..writeln("case '$fhirType':")
            ..writeln(
              'return value is Map<String, dynamic> ? '
              '$dartType.fromJson(value) : ',
            )
            ..writeln('$dartType.tryParse(value);');
        }
        if (simpleFhirType != fhirType && simpleFhirType != lowerDartType) {
          buffer
            ..writeln("case '$simpleFhirType':")
            ..writeln(
              'return value is Map<String, dynamic> ? '
              '$dartType.fromJson(value) : ',
            )
            ..writeln('$dartType.tryParse(value);');
        }
      } else {
        buffer
          ..writeln("case '$lowerDartType':")
          ..writeln(
            'return value is! Map<String, dynamic> ? null : '
            '$dartType.fromJson(value);',
          );
        if (fhirType != lowerDartType) {
          buffer
            ..writeln("case '$fhirType':")
            ..writeln(
              'return value is! Map<String, dynamic> ? null : '
              '$dartType.fromJson(value);',
            );
        }
        if (simpleFhirType != fhirType && simpleFhirType != lowerDartType) {
          buffer
            ..writeln("case '$simpleFhirType':")
            ..writeln(
              'return value is! Map<String, dynamic> ? null : '
              '$dartType.fromJson(value);',
            );
        }
      }
    }
  }
  buffer
    ..writeln('default:')
    ..writeln('return null;')
    ..writeln('}')
    ..writeln('}');
  return buffer.toString();
}

// Build content for resource_from_json.dart
String _buildResourceFromJson(
  List<String> resourceTypes,
  String fhirVersion,
  String fhirResourceType,
  FhirVersionConfig config,
) {
  final buffer =
      StringBuffer()
        ..writeln("import 'package:$fhirVersion/$fhirVersion.dart';")
        ..writeln(
          '/// Acts like a constructor, returns a [Resource], accepts a',
        )
        ..writeln('/// [Map<String, Dynamic>] as an argument')
        ..writeln('Resource resourceFromJson(Map<String, dynamic> json) {')
        ..writeln("  final dynamic resourceType = json['resourceType'];")
        ..writeln('  switch (resourceType) {');

  for (final resourceType in resourceTypes) {
    if (resourceType.toLowerCase() != 'subscription_filterby' &&
        resourceType.toLowerCase() != 'consent_provision') {
      buffer
        ..writeln("    case '${resourceType.replaceAll('Fhir', '')}':")
        ..writeln('      return $resourceType.fromJson(json);');
    }
  }
  buffer
    ..writeln('    default:')
    ..writeln('      throw UnsupportedError(')
    ..writeln(
      "      'You have passed Resource.fromJson a type which does not exist "
      "or is '\n 'null. In this case, the resourceType is \$resourceType.');",
    )
    ..writeln('  }')
    ..writeln('}');

  return buffer.toString();
}

// Build content for resource_new_id.dart
String _buildResourceNewId(
  List<String> resourceTypes,
  String fhirVersion,
  String fhirResourceType,
  FhirVersionConfig config,
) {
  final buffer =
      StringBuffer()
        ..writeln("import 'package:$fhirVersion/$fhirVersion.dart';")
        ..writeln("/// Creates a new [id] for the Resources that's passed")
        ..writeln('Resource resourceWithNewId(Resource resource) {')
        ..writeln('  final newId = generateNewUuidFhirString();')
        ..writeln('  switch (resource.resourceType) {');

  for (final resourceType in resourceTypes) {
    if (resourceType.toLowerCase() != 'subscription_filterby' &&
        resourceType.toLowerCase() != 'consent_provision') {
      buffer
        ..writeln('    case $fhirResourceType.$resourceType:')
        ..writeln(
          '      return (resource as $resourceType).copyWith(id: newId);',
        );
    }
  }

  buffer
    ..writeln('  }')
    ..writeln('}');

  return buffer.toString();
}

// Build content for resource_new_version.dart
String _buildResourceNewVersion(
  List<String> resourceTypes,
  String fhirVersion,
  String fhirResourceType,
  FhirVersionConfig config,
) {
  final buffer = StringBuffer()..writeln(updatedMeta(fhirVersion));

  for (final resourceType in resourceTypes) {
    if (resourceType.toLowerCase() != 'subscription_filterby' &&
        resourceType.toLowerCase() != 'consent_provision') {
      buffer
        ..writeln('    case $fhirResourceType.$resourceType:')
        ..writeln(
          '      return (resource as $resourceType).copyWith(meta: newMeta);',
        );
    }
  }

  buffer
    ..writeln('  }')
    ..writeln('}');

  return buffer.toString();
}

// Build content for resource_types_enum.dart
String _buildResourceTypesEnum(
  List<String> resourceTypes,
  String fhirVersion,
  String fhirResourceType,
  FhirVersionConfig config,
) {
  final buffer =
      StringBuffer()
        ..writeln('// ignore_for_file: constant_identifier_names\n')
        ..writeln('/// An enum representing the different FHIR resource types.')
        ..writeln('enum $fhirResourceType {');

  resourceTypes.removeWhere(
    (e) =>
        e.toLowerCase() == 'subscription_filterby' ||
        e.toLowerCase() == 'consent_provision',
  );

  // Write the enum values
  for (final resourceType in resourceTypes) {
    buffer
      ..writeln(' /// $resourceType')
      ..writeln(' $resourceType,');
  }

  buffer
    ..writeln(';')
    ..writeln('  @override')
    ..writeln('  String toString() {')
    ..writeln('    switch (this) {');

  for (final resourceType in resourceTypes) {
    buffer
      ..writeln('      case $fhirResourceType.$resourceType:')
      ..writeln("        return '${resourceType.replaceAll('Fhir', '')}';");
  }

  buffer
    ..writeln('    }')
    ..writeln('  }')
    ..writeln(
      ' /// Returns the [${config.version.toUpperCase()}ResourceType] as a [String].',
    )
    ..writeln('  String toJson() => toString();\n')
    ..writeln(
      ' /// Returns the [${config.version.toUpperCase()}ResourceType] from a [String].',
    )
    ..writeln('  static $fhirResourceType? fromString(String string) {')
    ..writeln('    switch (string) {');

  for (final resourceType in resourceTypes) {
    buffer
      ..writeln("      case '${resourceType.replaceAll('Fhir', '')}':")
      ..writeln('        return $fhirResourceType.$resourceType;');
  }

  buffer
    ..writeln('      default:')
    ..writeln('        return null;')
    ..writeln('    }')
    ..writeln('  }')
    ..writeln(
      ' /// Returns a list of [${config.version.toUpperCase()}ResourceType] from a [dynamic] object.',
    )
    ..writeln('  static $fhirResourceType? fromJson(dynamic json) {')
    ..writeln('    if (json is String) {')
    ..writeln('      return fromString(json);')
    ..writeln('    }')
    ..writeln('    return null;')
    ..writeln('  }')
    ..writeln(
      ' /// Returns a list of [${config.version.toUpperCase()}ResourceType] as [String]s.',
    )
    ..writeln('  static List<String> get typesAsStrings => <String>[');

  for (final resourceType in resourceTypes) {
    buffer.writeln("    '${resourceType.replaceAll('Fhir', '')}',");
  }

  buffer.writeln('  ];}');

  return buffer.toString();
}

String updatedMeta(String fhirVersion) => '''
import 'package:$fhirVersion/$fhirVersion.dart';

/// Returns a [FhirMeta] object, creates a new one if none is passed, otherwise
/// updates the [lastUpdated] and increases the [version] by 1
FhirMeta updateFhirMetaVersion(
  FhirMeta? oldFhirMeta, [
  // ignore: avoid_positional_boolean_parameters
  bool versionIdAsTime = false,
]) {
  final now = DateTime.now().toUtc();
  if (versionIdAsTime) {
    if (oldFhirMeta == null) {
      return FhirMeta(
        lastUpdated: FhirInstant.fromDateTime(now),
        versionId: FhirId(now.toIso8601String().replaceAll(':', '.')),
      );
    } else {
      return oldFhirMeta.copyWith(
        lastUpdated: FhirInstant.fromDateTime(now),
        versionId: FhirId(now.toIso8601String().replaceAll(':', '.')),
      );
    }
  }
  final version = oldFhirMeta == null
      ? 1
      : oldFhirMeta.versionId == null
          ? 1
          : int.parse(oldFhirMeta.versionId.toString()) + 1;
  if (oldFhirMeta == null) {
    return FhirMeta(
      lastUpdated: FhirInstant.fromDateTime(now),
      versionId: FhirId(version.toString()),
    );
  } else {
    return oldFhirMeta.copyWith(
      lastUpdated: FhirInstant.fromDateTime(now),
      versionId: FhirId(version.toString()),
    );
  }
}

/// Updates the [meta] field of this Resource, updates the meta.lastUpdated
/// field, adds 1 to the version number and adds an [Id] if there is not already
/// one, accepts [meta] as an argument and will update that field, otherwise
/// will try and update the [meta] field already in the resource
Resource updateMeta(
  Resource resource, {
  FhirMeta? meta,
  bool versionIdAsTime = false,
}) {
  final newMeta = updateFhirMetaVersion(meta ?? resource.meta, versionIdAsTime);
  switch (resource.resourceType) {''';

void writeFromPath(
  Map<String, WritableClass> classes,
  String fhirVersion,
  String fhirResourceType,
  String codeDirectory,
) {
  final sb =
      StringBuffer()
        ..writeln('// ignore_for_file: lines_longer_than_80_chars\n')
        ..writeln("import 'package:$fhirVersion/$fhirVersion.dart';\n")
        ..writeln('/// This function accepts a String path and a dynamic value')
        ..writeln('/// and attempts to create a FhirType from that value')
        ..writeln('FhirBase? fromPath(String? path, dynamic value) {')
        ..writeln('  if(path == null || value == null) return null;')
        ..writeln('  final lowercasePath = path.toLowerCase();')
        ..writeln('  switch (lowercasePath) {');

  for (final value in classes.values) {
    sb.writeln("    case '${value.classPath.toLowerCase()}':");
    if (value.isBackboneElement ||
        value.isBackboneType ||
        value.isCanonicalResource ||
        value.isMetadataResource ||
        value.isDataType ||
        value.isDomainResource ||
        value.isQuantity ||
        value.isResource ||
        value.isElement) {
      sb.writeln(
        'return value is! Map<String, dynamic> ? null : '
        '${value.dartName}.fromJson(value);',
      );
    } else {
      sb.writeln(
        'return value is Map<String, dynamic> '
        '? ${value.dartName}.fromJson(value) '
        ': ${value.dartName}.tryParse(value);',
      );
    }
  }
  sb
    ..writeln('    default:')
    ..writeln('      return null;')
    ..writeln('  }')
    ..writeln('}\n\n')
    ..writeln('/// This function accepts a String path and attempts to ')
    ..writeln(
      "/// return that paths's FhirType - mostly needed for BackboneElements",
    )
    ..writeln('String? typeFromPath(String? path) {')
    ..writeln('  if(path == null) return null;')
    ..writeln('  final lowercasePath = path.toLowerCase();')
    ..writeln('  switch (lowercasePath) {');
  for (final value in classes.values) {
    sb
      ..writeln("    case '${value.classPath.toLowerCase()}':")
      ..writeln("      return '${value.dartName}';");
  }
  sb
    ..writeln('    default:')
    ..writeln('      return null;')
    ..writeln('  }')
    ..writeln('}');
  File('$codeDirectory/utils/from_path.dart').writeAsStringSync(sb.toString());
}
