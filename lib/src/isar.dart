// ignore_for_file: avoid_print, lines_longer_than_80_chars, missing_whitespace_between_adjacent_strings

import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/fhir_generator.dart';

void simpleIsar() {
  // Buffer for the base IsarResource class
  final isarResourceBuffer = StringBuffer()
    ..writeln(isarResource)
    ..writeln('''
/// Extension methods for converting FHIR resources to Isar resources.
extension IsarFhirExtension on fhir.Resource {
  /// Convert a FHIR resource to an IsarResource.
  IsarResource? toIsarResource() => toJson().toIsarResource();
}

/// Extension methods for converting FHIR resources to Isar resources.
extension IsarFhirMap on Map<String, dynamic> {
  /// Retrieve the correct Collection for the given [Map<String, dynamic>].
  T? toIsarResource<T extends IsarResource>() {
    final resourceMap = _isarResourceMap;
    final resourceType = this['resourceType'] as String?;

    final resource = resourceType != null
        // ignore: avoid_dynamic_calls
        ? resourceMap[resourceType.toLowerCase()]?.call(this)
        : null;

    if (resource != null) {
      return resource as T;
    }
    return null;
  }

  static final Map<String, Function> _isarResourceMap = {''');

  // Read and parse the FHIR schema JSON
  final jsonSchema = jsonDecode(File(fhirSchemaPath).readAsStringSync()) as Map;
  final resources = (jsonSchema['discriminator']
      as Map<String, dynamic>)['mapping'] as Map<String, dynamic>;

  // Create the resources directory
  final resourcesDirectory = Directory('$isarDirectory/isar/resources');
  if (!resourcesDirectory.existsSync()) {
    resourcesDirectory.createSync(recursive: true);
  }

  // Buffer for the `resources.dart` export file
  final resourcesExportBuffer = StringBuffer();

  // Generate a file for each resource
  for (final key in resources.keys) {
    isarResourceBuffer.writeln(
      "'${key.toLowerCase()}': fhir_ant.Isar${key.resourceTypesToDart}.fromJson,",
    );

    final className = key.resourceTypesToDart;
    final resourceBuffer = StringBuffer()
      ..writeln(isarResourceClass(className));

    final classesNotToOverwrite = <String>[];

    // Write the resource to its respective file
    if (!classesNotToOverwrite.contains(className.toLowerCase())) {
      File('${resourcesDirectory.path}/isar_${className.toLowerCase()}.dart')
          .writeAsStringSync(resourceBuffer.toString());
    }

    // Add the export statement for this resource in the `resources.dart` file
    resourcesExportBuffer
        .writeln("export 'isar_${className.toLowerCase()}.dart';");
  }

  // Write the `resources.dart` file to export all resource files
  File('${resourcesDirectory.path}/resources.dart')
      .writeAsStringSync(resourcesExportBuffer.toString());

  isarResourceBuffer
    ..writeln('    };')
    ..writeln('}');

  // Write the base IsarResource class to `isar_resource.dart`
  File('$isarDirectory/isar/isar_resource.dart')
      .writeAsStringSync(isarResourceBuffer.toString());
}

String isarResourceClass(String className) => '''
import 'dart:convert';

import 'package:fhir_ant/fhir_ant.dart' as fhir_ant;
import 'package:fhir_r4/fhir_r4.dart' as fhir;
import 'package:isar/isar.dart';

part 'isar_${className.toLowerCase()}.g.dart'; // Isar code generation

/// Isar entity for storing FHIR 
/// $className resources.
@Collection()
class Isar$className extends fhir_ant.IsarResource {
  /// Default constructor for Isar$className.
  Isar$className({
    required this.id,
    required this.lastUpdated,
    required this.resource,
  }) : super(id: id, lastUpdated: lastUpdated, resource: resource);

  /// Factory to create an Isar$className from JSON.
  factory Isar$className.fromJson(Map<String, dynamic> json) {
    json
      ..ensureId()
      ..ensureMeta();
    if (json['resourceType'] != null) {
      return Isar$className(
        id: json['id'] as String,
        lastUpdated: DateTime.now(),
        resource: jsonEncode(json),
      );
    } else {
      throw Exception('Unsupported resource type');
    }
  }

  /// FHIR resource type.
  @override
  // ignore: overridden_fields
  String get resourceType => '$className';

  /// Auto-incrementing ID for Isar.
  Id? dbId;

  /// FHIR resource ID.
  @override
  @Index(unique: true)
  // ignore: overridden_fields
  final String id;

  /// Date the resource was last updated.
  @override
  @Index()
  // ignore: overridden_fields
  final DateTime lastUpdated;

  /// JSON string of the FHIR resource.
  @override
  // ignore: overridden_fields
  final String resource;

  /// Convert the Isar$className into a 
  /// FHIR $className.
  fhir.$className toFhir$className() => toFhirResource<fhir.$className>();
}

/// Extension to convert FHIR $className resources to 
/// Isar$className.
extension Isar${className}Fhir on fhir.$className {
  /// Convert a FHIR $className to an 
  /// Isar$className.
  Isar$className toIsarResource() {
    final updated$className = fhir_ant.IsarResource.ensureResourceFields(this);
    return Isar$className(
      id: updated$className.id!.value!,
      lastUpdated: updated$className.meta!.lastUpdated!.value!,
      resource: updated$className.toJsonString(),
    );
  }
}
''';

const String isarResource = '''
import 'dart:convert';
import 'package:fhir_ant/fhir_ant.dart' as fhir_ant;
import 'package:fhir_r4/fhir_r4.dart' as fhir;
import 'package:isar/isar.dart';

part 'isar_resource.g.dart';

/// Base class for storing any FHIR resource in Isar.
class IsarResource {
  /// Default constructor for IsarResource.
  IsarResource({
    required this.id,
    required this.lastUpdated,
    required this.resource,
  });

  /// Factory to create an IsarResource from a FHIR resource.
  factory IsarResource.fromFhir(fhir.Resource resource) {
    final updatedResource = ensureResourceFields(resource);
    return IsarResource(
      id: updatedResource.id!.value!,
      lastUpdated: updatedResource.meta!.lastUpdated!.value!,
      resource: updatedResource.toJsonString(),
    );
  }

  /// Helper to ensure ID and meta fields are set.
  static fhir.Resource ensureResourceFields(fhir.Resource resource) {
    var updatedResource = resource.id == null ? resource.newId() : resource;
    if (updatedResource.meta == null || updatedResource.meta!.lastUpdated == null) {
      updatedResource = updatedResource.updateVersion();
    }
    return updatedResource;
  }

  /// FHIR resource type.
  String get resourceType => 'Resource';

  /// FHIR resource ID.
  final String id;

  /// Date the resource was last updated.
  final DateTime lastUpdated;
  
  /// JSON string of the FHIR resource.
  final String resource;

  /// Deserialize the stored JSON resource back into a FHIR resource.
  T toFhirResource<T extends fhir.Resource>() {
    final decodedJson = jsonDecode(resource) as Map<String, dynamic>;
    return fhir.Resource.fromJson(decodedJson) as T;
  }

  /// Serialize the IsarResource back into JSON.
  Map<String, dynamic> toJson() => jsonDecode(resource) as Map<String, dynamic>;
}
''';
