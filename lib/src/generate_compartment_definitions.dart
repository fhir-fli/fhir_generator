import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/src/fhir_version_config.dart';

/// Generates `compartment_definitions.dart`: which resources belong to which
/// compartment, and through which search parameters.
///
/// R4B compartmentdefinition.html §5.6.1: "A compartment is a logical
/// grouping of resources which share a common property."
/// CompartmentDefinition.resource.param: "The name of a search parameter
/// that represents the link to the compartment. More than one may be listed
/// because a resource may be linked to a compartment in more than one way";
/// "If no search parameters are listed, then the resource is not linked to
/// the compartment." `Patient/[id]/Observation` is therefore every
/// Observation whose `subject` or `performer` parameter points at that
/// Patient (compartmentdefinition-patient), and a compartment search is a
/// search in that context (search.html 3.1.1.2: "A specified compartment,
/// perhaps with a specified resource type in that compartment:
/// GET [base]/Patient/[id]/[type]?parameter(s)").
///
/// Read from the five published CompartmentDefinition resources in
/// `profiles-resources.json` (patient, encounter, practitioner,
/// relatedPerson, device). A resource listed without `param` is a member of
/// no compartment instance and is left out. The map is keyed by the
/// compartment's `code`, which is the focal resource type.
void generateCompartmentDefinitions(FhirVersionConfig config) {
  final root =
      jsonDecode(
            File(config.resourceProfilesPath).readAsStringSync(),
          )
          as Map<String, dynamic>;

  // compartment code -> resource type -> search parameter codes
  final compartments = <String, Map<String, List<String>>>{};
  for (final entry in root['entry'] as List<dynamic>) {
    final resource = (entry as Map<String, dynamic>)['resource'];
    if (resource is! Map<String, dynamic>) continue;
    if (resource['resourceType'] != 'CompartmentDefinition') continue;
    final code = resource['code'] as String;
    final members = <String, List<String>>{};
    for (final member
        in (resource['resource'] as List<dynamic>?) ?? const <dynamic>[]) {
      final map = member as Map<String, dynamic>;
      // R5 writes `{def}` on the focal type ("the resource itself", per the
      // CompartmentDefinition text). It is not a search parameter and the
      // focal resource's membership in its own compartment is the search's
      // business, so it is dropped here.
      final params =
          ((map['param'] as List<dynamic>?) ?? const <dynamic>[])
              .cast<String>()
              .where((p) => p != '{def}')
              .toList()
            ..sort();
      if (params.isEmpty) continue;
      members[map['code'] as String] = params;
    }
    compartments[code] = members;
  }
  if (compartments.isEmpty) {
    throw StateError(
      'No CompartmentDefinition in ${config.resourceProfilesPath}',
    );
  }

  final buffer =
      StringBuffer()
        ..writeln('// GENERATED CODE - DO NOT MODIFY BY HAND')
        ..writeln('// Generated from profiles-resources.json by')
        ..writeln(
          '// fhir_generator/lib/src/generate_compartment_definitions.dart',
        )
        ..writeln()
        ..writeln(
          '/// The published compartments: for each compartment (keyed by',
        )
        ..writeln(
          '/// its focal resource type), the resource types that can be in',
        )
        ..writeln('/// it and the search parameters through which they are.')
        ..writeln('///')
        ..writeln('/// compartmentdefinition.html: a resource is in the')
        ..writeln(
          '/// compartment of the instance one of these parameters points',
        )
        ..writeln(
          '/// at. The focal resource is in its own compartment; that is',
        )
        ..writeln(
          "/// the search's business, not this table's. A type listed in the",
        )
        ..writeln('/// published definition with no parameter is not here.')
        ..writeln(
          'const Map<String, Map<String, List<String>>> compartmentDefinitions '
          '= {',
        );
  final codes = compartments.keys.toList()..sort();
  for (final code in codes) {
    buffer.writeln("  '$code': {");
    final members = compartments[code]!;
    final types = members.keys.toList()..sort();
    for (final type in types) {
      // Inline when it fits in 80 columns, else one parameter per line
      // with a trailing comma: the shape `dart format` and
      // `require_trailing_commas` want, so the emitted file analyzes clean
      // (fhir_r* dev CI was red on this file's infos, 2026-09-08/09).
      final params = members[type]!.map((p) => "'$p'").toList();
      final inline = "    '$type': [${params.join(', ')}],";
      if (inline.length <= 80) {
        buffer.writeln(inline);
      } else {
        buffer.writeln("    '$type': [");
        for (final p in params) {
          buffer.writeln('      $p,');
        }
        buffer.writeln('    ],');
      }
    }
    buffer.writeln('  },');
  }
  buffer.writeln('};');

  final outputPath = '${config.dbSearchDirectory}/compartment_definitions.dart';
  File(outputPath).writeAsStringSync(buffer.toString());
  final total = compartments.values.fold<int>(0, (n, m) => n + m.length);
  // ignore: avoid_print
  print(
    '[${config.version}] compartment_definitions.dart: '
    '${compartments.length} compartments, $total member types -> $outputPath',
  );
}
