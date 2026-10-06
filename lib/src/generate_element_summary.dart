import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/src/fhir_version_config.dart';

/// Generates `resource_element_summary.dart`: for every resource type, which
/// top-level elements are marked `isSummary`, which are mandatory (`min` ≥ 1)
/// and which are modifiers, by their JSON names.
///
/// R4B search.html 3.1.1.5.8, `_summary=true`: "Return a limited subset of
/// elements from the resource. This subset SHOULD consist solely of all
/// supported elements that are marked as 'summary' in the base definition of
/// the resource(s) (see ElementDefinition.isSummary)"; `_summary=text`:
/// "Return only the "text" element, the 'id' element, the 'meta' element,
/// and only top-level mandatory elements".
/// 3.1.1.5.9, `_elements`: "Servers SHOULD always return mandatory elements
/// whether they are requested or not."
///
/// All three facts are `ElementDefinition.isSummary`, `.min` and
/// `.isModifier` on the resource's StructureDefinition snapshot in
/// profiles-resources.json. A choice element (`value[x]`) is expanded to its
/// JSON names, one per type (`valueQuantity`, `valueString`, ...), because
/// that is what a resource's JSON carries.
///
/// fhirant kept a hand-typed list of summary elements for 24 of the 141
/// resource types and answered `_summary=true` on every other type as if it
/// were `_summary=text`.
void generateElementSummary(FhirVersionConfig config) {
  final root =
      jsonDecode(
            File(config.resourceProfilesPath).readAsStringSync(),
          )
          as Map<String, dynamic>;

  // resource type -> (summary, mandatory, modifier)
  final byResource = <String, (Set<String>, Set<String>, Set<String>)>{};
  for (final entry in root['entry'] as List<dynamic>) {
    final resource = (entry as Map<String, dynamic>)['resource'];
    if (resource is! Map<String, dynamic>) continue;
    if (resource['resourceType'] != 'StructureDefinition') continue;
    if (resource['kind'] != 'resource') continue;
    if (resource['derivation'] != 'specialization') continue;
    if (resource['abstract'] == true) continue;
    final type = resource['type'] as String;
    final summary = <String>{};
    final mandatory = <String>{};
    final modifier = <String>{};
    final snapshot = resource['snapshot'] as Map<String, dynamic>;
    for (final element in snapshot['element'] as List<dynamic>) {
      final map = element as Map<String, dynamic>;
      final path = map['path'] as String;
      final dots = path.split('.');
      if (dots.length != 2) continue;
      final names = _jsonNames(dots[1], map);
      if (map['isSummary'] == true) summary.addAll(names);
      if (((map['min'] as num?) ?? 0) >= 1) mandatory.addAll(names);
      if (map['isModifier'] == true) modifier.addAll(names);
    }
    byResource[type] = (summary, mandatory, modifier);
  }
  if (byResource.isEmpty) {
    throw StateError(
      'No resource StructureDefinition in ${config.resourceProfilesPath}',
    );
  }

  final buffer =
      StringBuffer()
        ..writeln('// GENERATED CODE - DO NOT MODIFY BY HAND')
        ..writeln('// Generated from profiles-resources.json by')
        ..writeln('// fhir_generator/lib/src/generate_element_summary.dart')
        ..writeln()
        ..writeln("/// Which of a resource's top-level elements are summary,")
        ..writeln('/// mandatory and modifier elements, by JSON name.')
        ..writeln('///')
        ..writeln('/// From `ElementDefinition.isSummary`, `.min` and')
        ..writeln("/// `.isModifier` on the resource's StructureDefinition. A")
        ..writeln('/// choice element is expanded to its JSON names, one per')
        ..writeln('/// type (`valueQuantity`, `valueString`, ...). Search')
        ..writeln('/// 3.1.1.5.8 (`_summary`) and 3.1.1.5.9 (`_elements`) are')
        ..writeln('/// answered from this.')
        ..writeln('class ResourceElementSummary {')
        ..writeln('  /// Creates the three sets for one resource type.')
        ..writeln('  const ResourceElementSummary({')
        ..writeln('    required this.summary,')
        ..writeln('    required this.mandatory,')
        ..writeln('    required this.modifier,')
        ..writeln('  });')
        ..writeln()
        ..writeln('  /// Elements marked `isSummary`.')
        ..writeln('  final Set<String> summary;')
        ..writeln()
        ..writeln('  /// Elements with `min` of 1 or more.')
        ..writeln('  final Set<String> mandatory;')
        ..writeln()
        ..writeln('  /// Elements marked `isModifier`.')
        ..writeln('  final Set<String> modifier;')
        ..writeln('}')
        ..writeln()
        ..writeln('/// The summary, mandatory and modifier elements of every')
        ..writeln('/// resource type, by resource type name.')
        ..writeln(
          'const Map<String, ResourceElementSummary> '
          'resourceElementSummary = {',
        );
  final types = byResource.keys.toList()..sort();
  for (final type in types) {
    final (summary, mandatory, modifier) = byResource[type]!;
    buffer
      ..writeln("  '$type': ResourceElementSummary(")
      ..write(_field('summary', summary))
      ..write(_field('mandatory', mandatory))
      ..write(_field('modifier', modifier))
      ..writeln('  ),');
  }
  buffer.writeln('};');

  final outputPath =
      '${config.fhirDirectory}/utils/resource_element_summary.dart';
  File(outputPath).writeAsStringSync(buffer.toString());
  // ignore: avoid_print
  print(
    '[${config.version}] resource_element_summary.dart: '
    '${byResource.length} resource types -> $outputPath',
  );
}

/// One `name: {...},` field, already in the shape `dart format` and the
/// lints want: on one line when it fits in 80 columns, otherwise one
/// element per line with a trailing comma. The emitted file used to carry
/// an `ignore_for_file: lines_longer_than_80_chars` and long one-line
/// sets, which the formatter split into lines that then failed
/// `require_trailing_commas` (fhir_r* dev CI red from 2026-09-08 to
/// 2026-09-09).
String _field(String name, Set<String> names) {
  final items = (names.toList()..sort()).map((n) => "'$n'").toList();
  final inline = '    $name: {${items.join(', ')}},';
  if (inline.length <= 80) return '$inline\n';
  final buffer = StringBuffer('    $name: {\n');
  for (final item in items) {
    buffer.writeln('      $item,');
  }
  buffer.writeln('    },');
  return buffer.toString();
}

/// The JSON names an element definition produces: its own name, or for a
/// choice (`value[x]`) one per type, the type code capitalised
/// (`valueQuantity`, `valueDateTime`). A `contentReference` element has no
/// type and is not a choice, so it is its own name.
List<String> _jsonNames(String name, Map<String, dynamic> element) {
  if (!name.endsWith('[x]')) return [name];
  final base = name.substring(0, name.length - 3);
  final types = (element['type'] as List<dynamic>?) ?? const <dynamic>[];
  return [
    for (final t in types)
      base + _capitalise((t as Map<String, dynamic>)['code'] as String),
  ];
}

String _capitalise(String code) =>
    code.isEmpty ? code : code[0].toUpperCase() + code.substring(1);
