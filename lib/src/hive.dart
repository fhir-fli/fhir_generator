import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/fhir_generator.dart';

void generateHiveClasses() {
  // Buffer for the base HiveResource class
  final hiveResourceBuffer = StringBuffer()
    ..writeln(hiveResourceBase)
    ..writeln('''
/// Extension methods for converting FHIR resources to Hive resources.
extension HiveFhirExtension on fhir.Resource {
  /// Convert a FHIR resource to a HiveResource.
  HiveResource? toHiveResource() => toJson().toHiveResource();
}

/// Extension methods for converting FHIR maps to Hive resources.
extension HiveFhirMap on Map<String, dynamic> {
   /// Retrieve the correct Hive class for the given [Map<String, dynamic>].
  T? toHiveResource<T extends HiveResource>() {
    final resourceMap = {''');

  // Read and parse the FHIR schema JSON
  final jsonSchema = jsonDecode(File(fhirSchemaPath).readAsStringSync()) as Map;
  final resources = (jsonSchema['discriminator']
      as Map<String, dynamic>)['mapping'] as Map<String, dynamic>;

  // Create the resources directory
  final resourcesDirectory = Directory('$hiveDirectory/hive/resources');
  if (!resourcesDirectory.existsSync()) {
    resourcesDirectory.createSync(recursive: true);
  }

  // Buffer for the `resources.dart` export file
  final resourcesExportBuffer = StringBuffer();

  // Generate a file for each resource
  for (final key in resources.keys) {
    hiveResourceBuffer.writeln(
      "'${key.toLowerCase()}': () => Hive${key.resourceTypesToDart}.fromJson(this),",
    );

    final className = key.resourceTypesToDart;
    final resourceBuffer = StringBuffer()
      ..writeln(hiveResourceClass(className));

    final classesNotToOverwrite = <String>[];

    // Write the resource to its respective file
    if (!classesNotToOverwrite.contains(className.toLowerCase())) {
      File('${resourcesDirectory.path}/hive_${className.toLowerCase()}.dart')
          .writeAsStringSync(resourceBuffer.toString());
    }

    // Add the export statement for this resource in the `resources.dart` file
    resourcesExportBuffer
        .writeln("export 'hive_${className.toLowerCase()}.dart';");
  }

  // Write the `resources.dart` file to export all resource files
  File('${resourcesDirectory.path}/resources.dart')
      .writeAsStringSync(resourcesExportBuffer.toString());

  hiveResourceBuffer
    ..writeln('    };')
    ..writeln(
      "    final resource = this['resourceType'] is String ? "
      "resourceMap[(this['resourceType'] as String).toLowerCase()]?.call() : null;",
    )
    ..writeln('    if (resource != null) { return resource as T; }')
    ..writeln('    return null;')
    ..writeln('  }')
    ..writeln('}');

  // Write the base HiveResource class to `hive_resource.dart`
  File('$hiveDirectory/hive/hive_resource.dart')
      .writeAsStringSync(hiveResourceBuffer.toString());
}

String hiveResourceClass(String className) => '''
import 'package:fhir_ant/data/data.dart';
import 'package:fhir_r4/fhir_r4.dart' as fhir;
import 'package:hive_ce/hive.dart';

part 'hive_${className.toLowerCase()}.g.dart';

/// Hive entity for storing FHIR $className resources.
@HiveType(typeId: 0)
class Hive$className extends HiveResource {
  /// Default constructor for Hive$className.
  Hive$className({
    required super.id,
    required super.lastUpdated,
    required super.resourceMap,
  });

  /// Factory to create a Hive$className from JSON.
  factory Hive$className.fromJson(Map<String, dynamic> json) {
    json..ensureId()..ensureMeta();
    return Hive$className(
      id: json['id'] as String,
      lastUpdated: json['meta'] != null
          ? DateTime.parse((json['meta'] as Map<String, dynamic>)['lastUpdated'] as String,)
          : DateTime.now(),
      resourceMap: json,
    );
  }

  /// Convert the Hive$className into a FHIR 
  /// $className.
  fhir.$className toFhir$className() => fhir.$className.fromJson(resourceMap);
}

/// Extension to convert FHIR $className resources to 
/// Hive$className.
extension Hive${className}Fhir on fhir.$className {
  /// Convert a FHIR $className to a 
  /// Hive$className.
  Hive$className toHiveResource() {
    final json = toJson()..ensureId()..ensureMeta();
    return Hive$className(
      id: json['id']! as String,
      lastUpdated: DateTime.parse(
        (json['meta']! as Map<String, dynamic>)['lastUpdated']! as String,
      ),
      resourceMap: json,
    );
  }
}
''';

const String hiveResourceBase = '''
import 'package:fhir_ant/data/data.dart';
import 'package:fhir_r4/fhir_r4.dart' as fhir;
import 'package:hive_ce/hive.dart';

/// Base class for storing any FHIR resource in Hive.
@HiveType(typeId: 0)
class HiveResource extends HiveObject {
  /// Default constructor for HiveResource.
  HiveResource({
    required this.id,
    required this.lastUpdated,
    required this.resourceMap,
  });

  /// The resourceType
  String get resourceType => resourceMap['resourceType'] as String;

  /// FHIR resource ID.
  @HiveField(0)
  final String id;

  /// Date the resource was last updated.
  @HiveField(1)
  final DateTime lastUpdated;

  /// Map of the FHIR resource.
  @HiveField(2)
  final Map<String, dynamic> resourceMap;

  /// Deserialize the stored resource map back into a FHIR resource.
  T toFhirResource<T extends fhir.Resource>() {
    return fhir.Resource.fromJson(resourceMap) as T;
  }

  /// Serialize the HiveResource back into a JSON map.
  Map<String, dynamic> toJson() => resourceMap;
}
''';
