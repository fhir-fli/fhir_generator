import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/src/fhir_version_config.dart';

/// Generates `search_parameter_types.dart`: what each search parameter IS.
///
/// A query cannot be parsed without this. `Patient?birthdate=gt1980-01-01` has
/// a comparator on the front of its value and `Patient?family=Grey` does not,
/// and the only thing that distinguishes them is that `birthdate` is declared
/// a date and `family` a string. Deciding by looking at the value instead —
/// does it parse as a number, does it match a date pattern — is guessing, and
/// it guessed wrong on every name beginning with a comparator's two letters.
///
/// Both facts come straight from the published SearchParameter definitions:
///
///   * `type` — string, token, date, number, quantity, reference, uri,
///     composite or special. Always present.
///   * `comparator` — the prefixes the parameter accepts. R4 core declares
///     these on every date, quantity and number parameter and on nothing else,
///     but it is read rather than assumed so a narrower custom parameter stays
///     correct.
///
/// R4 core populates `SearchParameter.modifier` on **none** of its 1,414
/// definitions, so allowed modifiers are not data and cannot be generated
/// here. They come from the parameter's type, per the tables in search.html.
void generateSearchParameterTypes(FhirVersionConfig config) {
  final root = jsonDecode(
    File(config.dbSearchParametersJsonPath).readAsStringSync(),
  ) as Map<String, dynamic>;

  // resourceType -> code -> (type, comparators, components)
  final byResource =
      <String, Map<String, (String, List<String>, List<(String, String)>)>>{};

  // Every definition by canonical URL, so a composite's components can be
  // resolved to their types.
  final byUrl = <String, Map<String, dynamic>>{};
  for (final entry in root['entry'] as List<dynamic>) {
    final resource = (entry as Map<String, dynamic>)['resource'];
    if (resource is Map<String, dynamic> && resource['url'] is String) {
      byUrl[resource['url'] as String] = resource;
    }
  }

  var compositesSkipped = 0;
  for (final entry in root['entry'] as List<dynamic>) {
    final resource = (entry as Map<String, dynamic>)['resource'];
    if (resource is! Map<String, dynamic>) continue;
    if (resource['resourceType'] != 'SearchParameter') continue;

    final code = resource['code'] as String?;
    final type = resource['type'] as String?;
    final bases = resource['base'] as List<dynamic>?;
    if (code == null || type == null || bases == null) continue;

    final comparators = ((resource['comparator'] as List<dynamic>?) ?? const [])
        .cast<String>()
        .toList();

    // R4B 3.1.1.4.17: a composite's components are other parameters, named
    // by canonical URL, each with an expression RELATIVE to the composite's
    // own expression (the element the components must match on together).
    // The component's type decides how its half of the value is read. A
    // component whose definition is not in this file (R5 and R6 ballots
    // have some) cannot be typed, and the composite is left out with a
    // warning rather than guessed.
    final components = <(String, String)>[];
    var untyped = false;
    for (final component
        in (resource['component'] as List<dynamic>?) ?? const <dynamic>[]) {
      final map = component as Map<String, dynamic>;
      final definition = byUrl[map['definition'] as String?];
      final componentType = definition?['type'] as String?;
      final expression = map['expression'] as String?;
      if (componentType == null || expression == null) {
        untyped = true;
        break;
      }
      components.add((componentType, expression));
    }
    if (type == 'composite' && (untyped || components.isEmpty)) {
      compositesSkipped++;
      stderr.writeln(
        'Warning: composite $code has a component with no definition in '
        'search-parameters.json; left out',
      );
      continue;
    }

    // `base` is a list: one definition serves several resource types, so
    // `individual-birthdate` lands on Patient, Person and RelatedPerson alike.
    for (final base in bases.cast<String>()) {
      (byResource[base] ??= {})[code] = (type, comparators, components);
    }
  }

  final buffer = StringBuffer()
    ..writeln(
        '// ignore_for_file: require_trailing_commas, unnecessary_raw_strings')
    ..writeln('// GENERATED CODE - DO NOT MODIFY BY HAND')
    ..writeln('// Generated from search-parameters.json by')
    ..writeln('// fhir_generator/lib/src/generate_search_parameter_types.dart')
    ..writeln()
    ..writeln('/// What a search parameter is, and which comparators it takes.')
    ..writeln('///')
    ..writeln(
        '/// Read from the published SearchParameter definitions. A query')
    ..writeln('/// cannot be parsed without it: whether `gt` at the front of a')
    ..writeln('/// value is a comparator or the first two letters of a name is')
    ..writeln(
        '/// decided by the parameter\'s declared type, never by the shape')
    ..writeln('/// of the value.')
    ..writeln('class SearchParameterDefinition {')
    ..writeln('  /// Creates a definition.')
    ..writeln('  const SearchParameterDefinition(')
    ..writeln('    this.type,')
    ..writeln('    this.comparators, {')
    ..writeln('    this.components = const [],')
    ..writeln('  });')
    ..writeln()
    ..writeln('  /// string | token | date | number | quantity | reference |')
    ..writeln('  /// uri | composite | special.')
    ..writeln('  final String type;')
    ..writeln()
    ..writeln('  /// The prefixes this parameter accepts, empty for the types')
    ..writeln('  /// that take none.')
    ..writeln('  final List<String> comparators;')
    ..writeln()
    ..writeln('  /// For a composite (R4B 3.1.1.4.17): its components, in the')
    ..writeln(
        "  /// order the \$-joined value gives them, each the type of the")
    ..writeln(
        '  /// parameter it stands for and its expression relative to the')
    ..writeln("  /// composite's own element. Empty for every other type.")
    ..writeln('  final List<SearchComponent> components;')
    ..writeln('}')
    ..writeln()
    ..writeln('/// One component of a composite search parameter.')
    ..writeln('class SearchComponent {')
    ..writeln('  /// Creates a component.')
    ..writeln('  const SearchComponent(this.type, this.expression);')
    ..writeln()
    ..writeln("  /// The component parameter's type: token, quantity, ...")
    ..writeln('  final String type;')
    ..writeln()
    ..writeln("  /// The path from the composite's element to the value, as")
    ..writeln('  /// the definition writes it: `code`, `value.as(Quantity)`,')
    ..writeln('  /// `%resource.referenceSeq.chromosome`.')
    ..writeln('  final String expression;')
    ..writeln('}')
    ..writeln()
    ..writeln('/// Every search parameter, by resource type then by code.')
    ..writeln('const Map<String, Map<String, SearchParameterDefinition>>')
    ..writeln('    searchParameterTypes = {');

  final resourceTypes = byResource.keys.toList()..sort();
  for (final resourceType in resourceTypes) {
    buffer.writeln("  '$resourceType': {");
    final codes = byResource[resourceType]!.keys.toList()..sort();
    for (final code in codes) {
      final (type, comparators, components) = byResource[resourceType]![code]!;
      final list = comparators.isEmpty
          ? '[]'
          : '[${comparators.map((c) => "'$c'").join(', ')}]';
      if (components.isEmpty) {
        buffer.writeln(
          "    '$code': SearchParameterDefinition('$type', $list),",
        );
      } else {
        final parts = components
            .map((c) => "SearchComponent('${c.$1}', r'${c.$2}')")
            .join(', ');
        buffer.writeln(
          "    '$code': SearchParameterDefinition('$type', $list, "
          'components: [$parts]),',
        );
      }
    }
    buffer.writeln('  },');
  }
  buffer.writeln('};');

  final outputFile =
      File('${config.dbSearchDirectory}/search_parameter_types.dart');
  outputFile.writeAsStringSync(buffer.toString());
  // Emit formatted output. search_parameters.dart is committed formatted and
  // its generator does not do this, so every regeneration produces a 14,000
  // line whitespace diff that hides whatever really changed.
  Process.runSync('dart', ['format', outputFile.path]);
  stdout.writeln(
    'search_parameter_types.dart: ${resourceTypes.length} resource types, '
    '${byResource.values.fold<int>(0, (n, m) => n + m.length)} parameters'
    '${compositesSkipped == 0 ? '' : ', $compositesSkipped composites skipped'}',
  );
}
