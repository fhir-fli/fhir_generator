import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/fhir_generator.dart';

void simpleDrift() {
  // Buffer for the base DriftResource class
  final driftResourceBuffer = StringBuffer()
    ..writeln(driftResource)
    ..writeln('''
/// Extension methods for converting FHIR resources to Drift resources.
extension DriftFhirExtension on fhir.Resource {
  /// Convert a FHIR resource to a DriftResource.
  DriftResource? toDriftResource() => toJson().toDriftResource();
}

/// Extension methods for converting FHIR resources to Drift resources.
extension DriftFhirMap on Map<String, dynamic> {
   /// Retrieve the correct resource for the given [Map<String, dynamic>].
  T? toDriftResource<T extends DriftResource>() {
    final resourceMap = {''');

  // Read and parse the FHIR schema JSON
  final jsonSchema = jsonDecode(File(fhirSchemaPath).readAsStringSync()) as Map;
  final resources = (jsonSchema['discriminator']
      as Map<String, dynamic>)['mapping'] as Map<String, dynamic>;

  // Create the resources directory
  final resourcesDirectory = Directory('$driftDirectory/drift/resources');
  if (!resourcesDirectory.existsSync()) {
    resourcesDirectory.createSync(recursive: true);
  }

  // Buffer for the `resources.dart` export file
  final resourcesExportBuffer = StringBuffer();

  // Generate a file for each resource
  for (final key in resources.keys) {
    var type = key.resourceTypesToDart;
    if (type != 'Parameters' && type != 'TerminologyCapabilities') {
      type += 'Data';
    } else if (type == 'TerminologyCapabilities') {
      type = 'TerminologyCapabilities';
    } else if (type == 'Parameters') {
      type = 'Parameter';
    }
    driftResourceBuffer.writeln(
      "'${key.toLowerCase()}': () => fhir_ant.Drift$type.fromJson(this),",
    );

    final className = key.resourceTypesToDart;
    final resourceBuffer = StringBuffer()
      ..writeln(driftResourceClass(className));

    final classesNotToOverwrite = <String>[];

    // Write the resource to its respective file
    if (!classesNotToOverwrite.contains(className.toLowerCase())) {
      File('${resourcesDirectory.path}/drift_${className.toLowerCase()}.dart')
          .writeAsStringSync(resourceBuffer.toString());
    }

    // Add the export statement for this resource in the `resources.dart` file
    resourcesExportBuffer
        .writeln("export 'drift_${className.toLowerCase()}.dart';");
  }

  // Write the `resources.dart` file to export all resource files
  File('${resourcesDirectory.path}/resources.dart')
      .writeAsStringSync(resourcesExportBuffer.toString());

  driftResourceBuffer
    ..writeln('    };')
    ..writeln(
      "    final resource = this['resourceType'] is String ? "
      "resourceMap[(this['resourceType'] as String).toLowerCase()]?.call() : null;",
    )
    ..writeln('    if (resource != null) { return resource as T; }')
    ..writeln('    return null;')
    ..writeln('  }')
    ..writeln('}');

  // Write the base DriftResource class to `drift_resource.dart`
  File('$driftDirectory/drift/drift_resource.dart')
      .writeAsStringSync(driftResourceBuffer.toString());
}

String driftResourceClass(String className) => '''
import 'package:drift/drift.dart';
import 'package:fhir_ant/fhir_ant.dart';

/// Drift table for storing FHIR 
/// $className resources.
class Drift$className extends Table with FhirResourceMixin{}
''';

const String driftResource = '''
import 'package:drift/drift.dart';
import 'package:fhir_ant/fhir_ant.dart' as fhir_ant;

/// Drift table for storing any FHIR resource.
class DriftResources extends Table {
  /// FHIR resource ID.
  TextColumn get id => text()();

  /// Date the resource was last updated.
  DateTimeColumn get lastUpdated => dateTime()();

  /// Serialized JSON string of the FHIR resource.
  TextColumn get resource => text()();
}

/// Data class for the `DriftResources` table.
class DriftResource extends DataClass implements Insertable<DriftResource> {
  /// Default constructor for DriftResource.
  DriftResource({
    required this.id,
    required this.lastUpdated,
    required this.resource,
  });

  /// Factory to create a DriftResource from FHIR resource.
  factory DriftResource.fromFhir(fhir.Resource resource) {
    final updatedResource = ensureResourceFields(resource);
    return DriftResource(
      id: updatedResource.id!.value!,
      lastUpdated: updatedResource.meta!.lastUpdated!.value!,
      resource: updatedResource.toJsonString(),
    );
  }

  /// FHIR resource ID.
  final String id;

  /// Date the resource was last updated.
  final DateTime lastUpdated;

  /// Serialized JSON string of the FHIR resource.
  final String resource;

  /// Deserialize the stored JSON resource back into a FHIR resource.
  T toFhirResource<T extends fhir.Resource>() {
    final decodedJson = jsonDecode(resource) as Map<String, dynamic>;
    return fhir.Resource.fromJson(decodedJson) as T;
  }

  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    return jsonDecode(resource) as Map<String, dynamic>;
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    return fhir_ant.DriftResourcesCompanion(
      id: Value(id),
      lastUpdated: Value(lastUpdated),
      resource: Value(resource),
    ).toColumns(nullToAbsent);
  }

  /// Ensure the FHIR resource fields like `id` and `meta` are set.
  static fhir.Resource ensureResourceFields(fhir.Resource resource) {
    var updatedResource = resource.id == null ? resource.newId() : resource;
    if (updatedResource.meta == null || updatedResource.meta!.lastUpdated == null) {
      updatedResource = updatedResource.updateVersion();
    }
    return updatedResource;
  }
}
''';
