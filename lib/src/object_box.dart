// ignore_for_file: avoid_print, lines_longer_than_80_chars, missing_whitespace_between_adjacent_strings

import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/fhir_generator.dart';

void moveTerminologies() {
  for (final file in [
    'conceptmaps.json',
    'dataelements.json',
    'extension-definitions.json',
    'profiles-others.json',
    'profiles-resources.json',
    'profiles-types.json',
    'search-parameters.json',
    // 'valuesets.json',
  ]) {
    File('$definitionsPath/$file').copySync('$fhirAntDirectory/assets/$file');
  }
}

void simpleObjectBox() {
  // Buffer for the base ObjectBoxResource class
  final objectBoxResourceBuffer = StringBuffer()
    ..writeln(objectBoxResource)
    ..writeln('''
/// Extension methods for converting FHIR resources to ObjectBox resources.
extension ObjectBoxFhirExtension on fhir.Resource {
  /// Convert a FHIR resource to an ObjectBoxResource.
  ObjectBoxResource? toObjectBoxResource() => toJson().toObjectBoxResource();
}

/// Extension methods for converting FHIR resources to ObjectBox resources.
extension ObjectBoxFhirMap on Map<String, dynamic> {
  /// Helper to ensure an ID exists or generate one if missing.
  void ensureId() {
    this['id'] ??= fhir.generateNewUuidString();
  }

  /// Helper to ensure meta fields are set with `lastUpdated` and `versionId`.
  void ensureMeta() {
    final meta = this['meta'] as Map<String, dynamic>? ?? {};
    if (meta['lastUpdated'] == null) {
      final now = DateTime.now();
      meta['lastUpdated'] = now.toIso8601String();
      meta['versionId'] = now.toVersionId();
    }
    this['meta'] = meta;
  }

  /// Retrieve the correct Box for the given [Map<String, dynamic>].
  T? toObjectBoxResource<T extends ObjectBoxResource>() {
    final resourceMap = {''');

  // Read and parse the FHIR schema JSON
  final jsonSchema = jsonDecode(File(fhirSchemaPath).readAsStringSync()) as Map;
  final resources = (jsonSchema['discriminator']
      as Map<String, dynamic>)['mapping'] as Map<String, dynamic>;

  // Create the resources directory
  final resourcesDirectory =
      Directory('$objectBoxDirectory/object_box/resources');
  if (!resourcesDirectory.existsSync()) {
    resourcesDirectory.createSync(recursive: true);
  }

  // Buffer for the `resources.dart` export file
  final resourcesExportBuffer = StringBuffer();

  // Generate a file for each resource
  for (final key in resources.keys) {
    objectBoxResourceBuffer.writeln(
      "'${key.toLowerCase()}': () => fhir_ant.ObjectBox${key.resourceTypesToDart}.fromJson(this),",
    );

    final className = key.resourceTypesToDart;
    final resourceBuffer = StringBuffer()
      ..writeln(objectBoxResourceClass(className));

    final classesNotToOverwrite = ['codesystem'];

    // Write the resource to its respective file
    if (!classesNotToOverwrite.contains(className.toLowerCase())) {
      File('${resourcesDirectory.path}/object_box_${className.toLowerCase()}.dart')
          .writeAsStringSync(resourceBuffer.toString());
    }

    // Add the export statement for this resource in the `resources.dart` file
    resourcesExportBuffer
        .writeln("export 'object_box_${className.toLowerCase()}.dart';");
  }

  // Write the `resources.dart` file to export all resource files
  File('${resourcesDirectory.path}/resources.dart')
      .writeAsStringSync(resourcesExportBuffer.toString());

  objectBoxResourceBuffer
    ..writeln('    };')
    ..writeln(
      "    final resource = this['resourceType'] is String ? "
      "resourceMap[(this['resourceType'] as String).toLowerCase()]?.call() : null;",
    )
    ..writeln('    if (resource != null) { return resource as T; }')
    ..writeln('    return null;')
    ..writeln('  }')
    ..writeln('}');

  // Write the base ObjectBoxResource class to `object_box_resource.dart`
  File('$objectBoxDirectory/object_box/object_box_resource.dart')
      .writeAsStringSync(objectBoxResourceBuffer.toString());
}

String objectBoxResourceClass(String className) => '''
import 'dart:convert';

import 'package:fhir_ant/fhir_ant.dart' as fhir_ant;
import 'package:fhir_r4/fhir_r4.dart' as fhir;
import 'package:objectbox/objectbox.dart';

/// ObjectBox entity for storing FHIR 
/// $className resources.
@Entity()
class ObjectBox$className extends fhir_ant.ObjectBoxResource {
  /// Default constructor for ObjectBox$className.
  ObjectBox$className({
    required this.id,
    required this.lastUpdated,
    required this.resource,
  }) : super(id: id, lastUpdated: lastUpdated, resource: resource);

  /// Factory to create an ObjectBox$className from JSON.
  factory ObjectBox$className.fromJson(Map<String, dynamic> json) {
    json
      ..ensureId()
      ..ensureMeta();
    if (json['resourceType'] != null) {
      return ObjectBox$className(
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

  /// Auto-incrementing ID for ObjectBox.
  @override
  @Id()
  // ignore: overridden_fields
  int? dbId;

  /// FHIR resource ID.
  @override
  @Index()
  // ignore: overridden_fields
  final String id;

  /// Date the resource was last updated.
  @override
  @Property(type: PropertyType.date)
  // ignore: overridden_fields
  final DateTime lastUpdated;

  /// JSON string of the FHIR resource.
  @override
  // ignore: overridden_fields
  final String resource;

  /// Convert the ObjectBox$className into a 
  /// FHIR $className.
  fhir.$className toFhir$className() => toFhirResource<fhir.$className>();
}

/// Extension to convert FHIR $className resources to 
/// ObjectBox$className.
extension ObjectBox${className}Fhir on fhir.$className {
  /// Convert a FHIR $className to an 
  /// ObjectBox$className.
  ObjectBox$className toObjectBoxResource() {
    final updated$className = fhir_ant.ObjectBoxResource.ensureResourceFields(this);
    return ObjectBox$className(
      id: updated$className.id!.value!,
      lastUpdated: updated$className.meta!.lastUpdated!.value!,
      resource: updated$className.toJsonString(),
    );
  }
}
''';

const String objectBoxResource = '''
import 'dart:convert';
import 'package:fhir_ant/fhir_ant.dart' as fhir_ant;
import 'package:fhir_r4/fhir_r4.dart' as fhir;
import 'package:objectbox/objectbox.dart';

/// Base class for storing any FHIR resource in ObjectBox.
@Entity()
class ObjectBoxResource {
/// Default constructor for ObjectBoxResource.
  ObjectBoxResource({
    required this.id,
    required this.lastUpdated,
    required this.resource,
  });

  /// Factory to create an ObjectBoxResource from a FHIR resource.
  factory ObjectBoxResource.fromFhir(fhir.Resource resource) {
    final updatedResource = ensureResourceFields(resource);
    return ObjectBoxResource(
      id: updatedResource.id!.value!,
      lastUpdated: updatedResource.meta!.lastUpdated!.value!,
      resource: updatedResource.toJsonString(),
    );
  }

  /// Generic factory to create an ObjectBoxResource or its subclass from JSON.
  static T fromJson<T extends ObjectBoxResource>(Map<String, dynamic> json) {
    json
      ..ensureId()
      ..ensureMeta();
    if (json['resourceType'] != null) {
      return ObjectBoxResource(
        id: json['id'] as String,
        lastUpdated: DateTime.now(),
        resource: jsonEncode(json),
      ) as T;
    } else {
      throw Exception('Unsupported resource type');
    }
  }

  /// Helper to ensure ID and meta fields are set.
  static fhir.Resource ensureResourceFields(fhir.Resource resource) {
    var updatedResource = resource.id == null ? resource.newId() : resource;
    if (updatedResource.meta == null || updatedResource.meta!.lastUpdated == null) {
      updatedResource = updatedResource.updateVersion();
    }
    return updatedResource;
  }

  /// Auto-incrementing ID for ObjectBox.
  @Id()
  int? dbId;

  /// FHIR resource type.
  String get resourceType => 'Resource';

  /// FHIR resource ID.
  @Index()
  final String id;

  /// Date the resource was last updated.
  @Property(type: PropertyType.date)
  final DateTime lastUpdated;
  
  /// JSON string of the FHIR resource.
  final String resource;

  /// Deserialize the stored JSON resource back into a FHIR resource.
  T toFhirResource<T extends fhir.Resource>() {
    final decodedJson = jsonDecode(resource) as Map<String, dynamic>;
    return fhir.Resource.fromJson(decodedJson) as T;
  }

  /// Serialize the ObjectBoxResource back into JSON.
  Map<String, dynamic> toJson() => jsonDecode(resource) as Map<String, dynamic>;
}
''';
