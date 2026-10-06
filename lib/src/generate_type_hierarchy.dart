// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/src/fhir_version_config.dart';

/// Generates `lib/src/utils/fhir_type_hierarchy.dart` in the core package:
/// a compile-time table of every core type's StructureDefinition hierarchy
/// metadata (name, type, kind, base, derivation, abstract, url), read from
/// `profiles-types.json` + `profiles-resources.json`.
///
/// This is the model-knowledge equivalent of fhirpath.js's generated
/// `type2Parent` tables / Firely's `ModelInspector`: it lets type-hierarchy
/// queries (`is`, `as`, `ofType()`, type reflection) answer for all core
/// types without any StructureDefinitions loaded in a resource cache.
void generateTypeHierarchy(FhirVersionConfig config) {
  final sds = <Map<String, dynamic>>[
    ..._readStructureDefinitions(config, 'profiles-types.json'),
    ..._readStructureDefinitions(config, 'profiles-resources.json'),
  ];

  const canonicalPrefix = 'http://hl7.org/fhir/StructureDefinition/';
  final byName = <String, Map<String, dynamic>>{};
  for (final sd in sds) {
    final name = sd['name'] as String;
    if (byName.containsKey(name)) {
      throw StateError('Duplicate StructureDefinition name: $name');
    }
    final base = sd['baseDefinition'] as String?;
    if (base != null && !base.startsWith(canonicalPrefix)) {
      throw StateError('Unexpected baseDefinition for $name: $base');
    }
    byName[name] = sd;
  }
  for (final sd in byName.values) {
    final base = sd['baseDefinition'] as String?;
    if (base != null &&
        !byName.containsKey(base.substring(canonicalPrefix.length))) {
      throw StateError('Unresolved baseDefinition for ${sd['name']}: $base');
    }
  }

  final outFile = File(
    '${config.fhirDirectory}/utils/fhir_type_hierarchy.dart',
  );
  final sink = outFile.openSync(mode: FileMode.write);
  void write(String s) {
    sink
      ..writeStringSync(s)
      ..flushSync();
  }

  write('''
// ignore_for_file: require_trailing_commas

/// Type-hierarchy metadata for one core FHIR type, taken from its
/// StructureDefinition in the ${config.version.toUpperCase()} specification
/// (profiles-types.json / profiles-resources.json).
class FhirTypeInfo {
  /// Constructor
  const FhirTypeInfo({
    required this.name,
    required this.type,
    required this.kind,
    required this.url,
    this.base,
    this.derivation,
    this.isAbstract = false,
  });

  /// StructureDefinition.name (also the map key)
  final String name;

  /// StructureDefinition.type (differs from [name] for constraints,
  /// e.g. SimpleQuantity's type is Quantity)
  final String type;

  /// StructureDefinition.kind: 'primitive-type', 'complex-type', 'resource'
  /// or 'logical'
  final String kind;

  /// Canonical URL of the StructureDefinition
  final String url;

  /// Name of the base type (tail of StructureDefinition.baseDefinition),
  /// null at the hierarchy root
  final String? base;

  /// StructureDefinition.derivation: 'specialization', 'constraint', or null
  /// at the hierarchy root
  final String? derivation;

  /// StructureDefinition.abstract
  final bool isAbstract;
}

/// Hierarchy metadata for every core FHIR type, keyed by type name.
const Map<String, FhirTypeInfo> fhirTypeHierarchy = <String, FhirTypeInfo>{
''');

  final names = byName.keys.toList()..sort();
  for (final name in names) {
    final sd = byName[name]!;
    final base = sd['baseDefinition'] as String?;
    final buffer =
        StringBuffer()
          ..write("  '$name': FhirTypeInfo(\n")
          ..write("    name: '$name',\n")
          ..write("    type: '${sd['type']}',\n")
          ..write("    kind: '${sd['kind']}',\n")
          ..write("    url: '${sd['url']}',\n");
    if (base != null) {
      buffer.write("    base: '${base.substring(canonicalPrefix.length)}',\n");
    }
    if (sd['derivation'] != null) {
      buffer.write("    derivation: '${sd['derivation']}',\n");
    }
    if (sd['abstract'] == true) {
      buffer.write('    isAbstract: true,\n');
    }
    buffer.write('  ),\n');
    write(buffer.toString());
    print('fhirTypeHierarchy: $name');
  }
  write('};\n');
  sink.closeSync();
  print('fhirTypeHierarchy: wrote ${names.length} types to ${outFile.path}');
}

List<Map<String, dynamic>> _readStructureDefinitions(
  FhirVersionConfig config,
  String fileName,
) {
  // The extraction step has left definitions either directly under
  // definitionsPath or nested one level deeper — probe both.
  final candidates = [
    File('${config.definitionsPath}/$fileName'),
    File('${config.definitionsPath}/definitions.json/$fileName'),
  ];
  final file = candidates.firstWhere(
    (f) => f.existsSync(),
    orElse:
        () =>
            throw StateError(
              '$fileName not found under ${config.definitionsPath}',
            ),
  );
  final bundle = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final entries = bundle['entry'] as List<dynamic>;
  return entries
      .map(
        (e) => (e as Map<String, dynamic>)['resource'] as Map<String, dynamic>,
      )
      .where((r) => r['resourceType'] == 'StructureDefinition')
      .toList();
}
