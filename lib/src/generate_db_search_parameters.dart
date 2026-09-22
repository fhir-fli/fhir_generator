// ignore_for_file: missing_whitespace_between_adjacent_strings
// the adjacent strings here are pieces of Dart code the generator emits; no space belongs between them.

// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/fhir_generator.dart';

/// Local String extension for generator-specific helpers not in fhir_generate_extension.dart.
extension _DbSearchStringExt on String {
  /// Whether this type name represents a FHIR primitive type.
  bool get isFhirPrimitive => isPrimitiveType;

  /// Convert a FHIR type name to its Dart class name.
  String get toNamedDartType => fhirToDartTypes;
}

/// This map translates a FHIR SearchParameter "type" (e.g. "token", "string")
/// into (listName, extensionFunctionName).
/// Index list and `SearchIndexer` method per search-parameter type. The
/// row builders live once in `fhir_db` over `FhirNode`; the generated
/// extractor hands each typed element to them.
const Map<String, (String listName, String extensionFn)> _typeToFunctionMap = {
  'token': ('tokenParams', 'tokenRows'),
  'string': ('stringParams', 'stringRows'),
  'reference': ('referenceParams', 'referenceRows'),
  'date': ('dateParams', 'dateRows'),
  'number': ('numberParams', 'numberRows'),
  'quantity': ('quantityParams', 'quantityRows'),
  'uri': ('uriParams', 'uriRows'),
  'composite': ('compositeParams', 'compositeRows'),
  'special': ('specialParams', 'specialRows'),
  // R6 (build.fhir.org/search.html, read whole 2026-09-13): 3.2.1.5.18, a
  // `resource` parameter "is used to enable chaining through elements that
  // are actual resources (e.g., Bundle.entry.resource)", and 3.2.1.5.12, the
  // reference type "is also be used to search resource elements of type
  // Resource - i.e., where one resource is directly nested within another -
  // see the Bundle search parameters 'message' and 'composition'". Indexed
  // as the reference to the nested resource, as R4B and R5 declare them.
  'resource': ('referenceParams', 'referenceRows'),
};

/// Generates the `search_parameters.dart` file for a given FHIR version.
///
/// This reads `search-parameters.json` from the FHIR definitions and produces
/// version-specific search parameter extraction code that maps FHIR resources
/// to Drift companion objects for search indexing.
void generateDbSearchParameters(FhirVersionConfig config) {
  final searchParamsJsonPath = config.dbSearchParametersJsonPath;
  final outputDir = config.dbSearchDirectory;

  // Ensure the output directory exists
  Directory(outputDir).createSync(recursive: true);

  // Load and parse the JSON file
  final rawJson = File(searchParamsJsonPath).readAsStringSync();
  final searchParamsRoot = jsonDecode(rawJson);

  // Get all resource type strings from the fhirFieldMap
  final allResourceTypes = fhirFieldMap.keys.where(_isResourceType).toList();

  // A map of resourceType -> a list of (expression, type, searchName)
  final expressions = <String, List<(String, String, String)>>{};

  // Initialize expressions for all resource types
  for (final t in allResourceTypes) {
    expressions[_makeDartClass(t)] = [];
  }

  // Extract (expression, type, name) from each entry in the JSON
  for (final entry in searchParamsRoot['entry'] as List<dynamic>) {
    final resource = entry['resource'];
    final expression = resource['expression'] as String?;
    final type = resource['type'] as String?;
    final name = resource['name'] as String?;
    if (expression == null || type == null || name == null) continue;

    final bases =
        (resource['base'] as List<dynamic>?)?.cast<String>() ??
        const <String>[];
    for (final normalised in expressionFragments(expression, bases)) {
      final segments = normalised.split('.');
      if (segments.isEmpty) continue;

      // _makeDartClass, because fhir_field_map keys Endpoint, Group and List
      // by their Dart class names (FhirEndpoint, ...) while the expression
      // names them as FHIR does. Comparing the two unmapped dropped all 27 of
      // their search parameters.
      final resourceType = _makeDartClass(segments[0]);
      if (!allResourceTypes.contains(resourceType)) continue;

      expressions[resourceType]!.add((normalised, type, name));
    }
  }

  // Build the Dart code
  final packageName = config.packageName;
  final sb =
      StringBuffer()
        ..writeln('// ignore_for_file: dead_null_aware_expression')
        ..writeln(
          '// Generated from FHIR ${config.version.toUpperCase()} SearchParameter definitions',
        )
        ..writeln('// Do not edit by hand.\n')
        ..writeln("import 'package:fhir_db/fhir_db.dart';")
        ..writeln("import 'package:$packageName/$packageName.dart' as fhir;")
        ..writeln()
        ..writeln('extension MakeIterable on fhir.FhirBase {')
        ..writeln('  /// Returns an iterable of the given type.')
        ..writeln('  Iterable<T> makeIterable<T extends fhir.FhirBase>() {')
        ..writeln('    return <T>[this as T];')
        ..writeln('  }')
        ..writeln('}\n')
        ..writeln('extension MakeIterableList on Iterable<fhir.FhirBase?> {')
        ..writeln('  /// Returns an iterable of the given type.')
        ..writeln('  Iterable<T> makeIterable<T extends fhir.FhirBase>() {')
        ..writeln('    return whereType<T>();')
        ..writeln('  }')
        ..writeln('}\n')
        ..writeln(
          '/// The index rows of [resource], one list per index table: every',
        )
        ..writeln(
          '/// element a search parameter of this FHIR version reads, handed',
        )
        ..writeln('/// to the row builder of its type on [indexer].')
        ..writeln('SearchParameterLists updateSearchParameters(')
        ..writeln('  SearchIndexer indexer,')
        ..writeln('  fhir.Resource resource,')
        ..writeln(') {')
        ..writeln('  final resourceType = resource.resourceTypeString;')
        ..writeln('  final id = resource.id.toString();')
        ..writeln(
          '  final lastUpdated =\n'
          '      resource.meta!.lastUpdated!.valueDateTime!.millisecondsSinceEpoch;',
        )
        ..writeln('  var i = 0;')
        ..writeln('  final searchParameterLists = SearchParameterLists();')
        ..writeln(_metaParameterBlock(searchParamsRoot))
        ..writeln('  switch (resource) {');

  // For each resource type
  for (final t in allResourceTypes) {
    final dartResourceType = _makeDartClass(t);
    final expressionList = expressions[dartResourceType];
    if (expressionList == null || expressionList.isEmpty) continue;

    sb.writeln('    case fhir.$dartResourceType _:');

    for (final exp in expressionList.toSet()) {
      final (rawExpression, paramType, paramName) = exp;

      final (listName, extensionFn) =
          _typeToFunctionMap[paramType] ?? ('unknownParams', 'toUnknownParam');

      String accessor;
      try {
        accessor = _buildDartAccessor(exp);
      } on Exception catch (e) {
        print(
          'Warning: Skipping unsupported search expression: '
          '$rawExpression — $e',
        );
        continue;
      }
      final searchPath = rawExpression;

      sb.writeln('      // $rawExpression ($paramType)');

      final iterableType = _extractIterableType(accessor);

      sb.writeln('      i = 0;');
      sb.writeln(
        '      for (final entry in ${_resourceTypeToResource(accessor)} ?? <$iterableType>[]) {',
      );
      sb.writeln('        searchParameterLists.$listName.addAll(');
      sb.writeln('          indexer.$extensionFn(');
      sb.writeln('            entry,');
      final safePath =
          searchPath.contains("'") ? '"$searchPath"' : "'$searchPath'";
      sb.writeln('            resourceType, id, lastUpdated, $safePath, i,');
      sb.writeln("            searchName: '$paramName',");
      if (listName == 'compositeParams') {
        // A component expression may start with `%resource` (the two
        // MolecularSequence composites do), so the composite extractor gets
        // the root as well as the element.
        sb.writeln('            root: resource,');
      }
      sb.writeln('          ),');
      sb.writeln('        );');
      sb.writeln('        i++;');
      sb.writeln('      }');
    }

    sb.writeln('      break;');
  }

  sb.writeln('  }');
  sb.writeln('  return searchParameterLists;');
  sb.writeln('}');

  // Generate the searchParamMap: maps (resourceType, paramName) -> searchPath
  // This is needed because the HTTP query parameter name (e.g., "monitoring-program-name")
  // often differs from the FHIR expression path stored in the index
  // (e.g., "MedicationKnowledge.monitoringProgram.name").
  sb.writeln();
  sb.writeln(
    '/// Maps (resourceType, searchParamName) to the indexed search paths.',
  );
  sb.writeln(
    '/// Used to translate HTTP query parameter names to database search paths.',
  );
  sb.writeln('const Map<String, Map<String, List<String>>> searchParamMap = {');
  for (final t in allResourceTypes) {
    final dartResourceType = _makeDartClass(t);
    final expressionList = expressions[dartResourceType];
    if (expressionList == null || expressionList.isEmpty) continue;

    // Build a map of paramName -> [paths] for this resource type
    final paramPaths = <String, Set<String>>{};
    for (final entry in searchParamsRoot['entry'] as List<dynamic>) {
      final resource = entry['resource'];
      final name = resource['name'] as String?;
      final expression = resource['expression'] as String?;
      final bases = resource['base'] as List<dynamic>?;
      if (name == null || expression == null || bases == null) continue;
      if (!bases.contains(t)) continue;

      for (final fragment in expressionFragments(
        expression,
        bases.cast<String>(),
      )) {
        if (fragment.startsWith('$t.')) {
          paramPaths.putIfAbsent(name, () => {}).add(fragment);
        }
      }
    }

    if (paramPaths.isEmpty) continue;

    sb.writeln("  '$t': {");
    for (final entry
        in paramPaths.entries.toList()
          ..sort((a, b) => a.key.compareTo(b.key))) {
      final paths = entry.value.toList()..sort();
      final pathsStr = paths
          .map((p) => p.contains("'") ? '"$p"' : "'$p'")
          .join(', ');
      sb.writeln("    '${entry.key}': [$pathsStr],");
    }
    sb.writeln('  },');
  }
  sb.writeln('};');

  // Post-process the generated code
  var finalDartCode = sb.toString();
  finalDartCode = finalDartCode.replaceAllMapped(
    RegExp(
      r'resource\.deceasedX\?\.exists\(\) and \w+\?\.deceased != false \?\? <fhir\.FhirBase>\[\]',
    ),
    (_) =>
        '[fhir.FhirBoolean(resource.deceasedX != null && resource.deceasedBoolean?.valueBoolean != false)]',
  );

  // Write to disk
  final outputFile = File('$outputDir/search_parameters.dart');
  outputFile.writeAsStringSync(finalDartCode);
  print('Generated db search parameters: ${outputFile.path}');
}

/// Check if a type name from fhirFieldMap is a FHIR resource type.
///
/// Resources have a `meta` field (of type FhirMeta) while data types do not.
bool _isResourceType(String typeName) {
  if (typeName.isEmpty) return false;
  if (typeName[0] != typeName[0].toUpperCase()) return false;
  final fields = fhirFieldMap[typeName];
  if (fields == null) return false;
  return fields.containsKey('meta');
}

/// The parameters every resource has, from `Resource.meta`, emitted once
/// before the per-type switch. Their SearchParameter definitions have
/// `base: [Resource]`, which is not a concrete type the switch can name,
/// so the per-type loop never saw them; the DAO answered `_tag`,
/// `_profile`, `_security` and `_source` by decoding EVERY stored resource
/// of the type and reading its meta in Dart.
///
/// The index table each goes to comes from the definition's own `type`,
/// which is not the same in every version: `_profile` is `uri` in R4B and
/// `reference` (to StructureDefinition, a canonical) in R5 and R6. `_id`
/// and `_lastUpdated` are columns of the resources table and are not
/// indexed here.
String _metaParameterBlock(dynamic searchParamsRoot) {
  const accessors = {
    'Resource.meta.tag': 'resource.meta?.tag ?? <fhir.Coding>[]',
    'Resource.meta.security': 'resource.meta?.security ?? <fhir.Coding>[]',
    'Resource.meta.profile': 'resource.meta?.profile ?? <fhir.FhirCanonical>[]',
    'Resource.meta.source':
        '[if (resource.meta?.source != null) resource.meta!.source!]',
  };
  final sb =
      StringBuffer()
        ..writeln(
          '  // The Resource.meta parameters, base Resource, so every type',
        )
        ..writeln(
          '  // carries them. Each goes to the table its own definition',
        )
        ..writeln('  // declares for this version.')
        // `_text` has no expression in the definitions; R4B 3.1.1.4.20 says it
        // searches the narrative. The narrative's text, tags stripped, is one
        // string row so a word search over it needs no resource reads.
        ..writeln('  // Resource.text.div (string): the narrative, for _text.')
        ..writeln('  if (resource is fhir.DomainResource &&')
        ..writeln('      resource.text?.div?.valueString != null) {')
        ..writeln('    searchParameterLists.stringParams.addAll(')
        ..writeln('      indexer.stringRows(')
        ..writeln('        fhir.FhirString(')
        ..writeln(
          "          resource.text!.div!.valueString!.replaceAll(RegExp('<[^>]+>'), ' '),",
        )
        ..writeln('        ),')
        ..writeln('        resourceType,')
        ..writeln('        id,')
        ..writeln('        lastUpdated,')
        ..writeln("        'Resource.text.div',")
        ..writeln('        0,')
        ..writeln("        searchName: '_text',")
        ..writeln('      ),')
        ..writeln('    );')
        ..writeln('  }');
  for (final entry in searchParamsRoot['entry'] as List<dynamic>) {
    final resource = entry['resource'];
    final bases = resource['base'] as List<dynamic>?;
    final expression = resource['expression'] as String?;
    final code = resource['code'] as String?;
    final type = resource['type'] as String?;
    if (bases == null || !bases.contains('Resource')) continue;
    if (expression == null || code == null || type == null) continue;
    final accessor = accessors[expression];
    if (accessor == null) continue;
    final (listName, extensionFn) = _typeToFunctionMap[type]!;
    sb
      ..writeln('  // $expression ($type)')
      ..writeln('  i = 0;')
      ..writeln('  for (final entry in $accessor) {')
      ..writeln('    searchParameterLists.$listName.addAll(')
      ..writeln('      indexer.$extensionFn(')
      ..writeln('        entry,')
      ..writeln('        resourceType,')
      ..writeln('        id,')
      ..writeln('        lastUpdated,')
      ..writeln("        '$expression',")
      ..writeln('        i,')
      ..writeln("        searchName: '$code',")
      ..writeln('      ),')
      ..writeln('    );')
      ..writeln('    i++;')
      ..writeln('  }');
  }
  return sb.toString();
}

/// The fragments of a SearchParameter's expression, one per `|` member,
/// each normalised and starting with a resource type.
///
/// The membership test that follows keeps a fragment only when its first
/// segment is a resource type, so anything else is dropped before the
/// accessor compiler sees it and before any warning can fire. Two spellings
/// in the published definitions fail that test for no semantic reason:
///
///   - No resource prefix at all. R5/R6 Appointment `requested-period` is
///     written `requestedPeriod`; R6 Observation `value-string` is
///     `value.ofType(string)`. FHIRPath resolves a bare element against the
///     context resource, so `requestedPeriod` on base Appointment means
///     `Appointment.requestedPeriod`. Such a fragment is prefixed with each
///     of the parameter's bases.
///   - A union taken first: R5/R6 Appointment and CareTeam `date` is
///     `(start | requestedPeriod.start).first()`. The accessor compiler
///     has no `first()`, so the union is split and BOTH members are indexed.
///     ⚠️ That is a deviation: the definition asks for whichever comes
///     first, this indexes both, so `date=X` also matches on the second
///     member alone. Superset, never a miss.
///
/// The parenthesised and infix-`as` spellings are the earlier instance of
/// the same drop; see [_normaliseExpression], which cost 136 of R4's
/// parameters before it was handled.
///
/// Counted before this (2026-09-04), declared (base, code) pairs with no
/// emitted extractor row: R4 1, R5 10, R6 21. These two spellings are 4 of
/// R5's and 4 of R6's; the rest are FHIRPath the accessor compiler cannot
/// turn into Dart, and those still warn.
List<String> expressionFragments(String expression, List<String> bases) {
  final out = <String>[];
  for (final exp in splitUnion(expression)) {
    var normalised = _normaliseExpression(exp);
    final firstMembers = RegExp(
      r'^\((.+)\)\.first\(\)$',
    ).firstMatch(normalised);
    final members =
        firstMembers != null
            ? splitUnion(firstMembers.group(1)!)
            : [normalised];
    for (final member in members) {
      normalised = _normaliseExpression(member);
      final head = normalised.split('.').first.split('(').first;
      final unprefixed = head.isNotEmpty && head[0] == head[0].toLowerCase();
      if (unprefixed) {
        // Only a base that HAS the element. The common clinical `date`
        // parameter in R5/R6 carries this member alongside thirty bases
        // that get their own prefixed member; prefixing all of them emitted
        // `resource.start` on Observation, which does not compile.
        for (final base in bases) {
          if (base == 'Resource' || base == 'DomainResource') continue;
          final element = head;
          if (fhirFieldMap[_makeDartClass(base)]?[element] == null) continue;
          out.add('$base.$normalised');
        }
      } else {
        out.add(normalised);
      }
    }
  }
  return out;
}

/// Splits a FHIRPath union on the `|` operators at parenthesis depth zero,
/// so `(start | requestedPeriod.start).first()` stays one member and is not
/// cut into `(start` and `requestedPeriod.start).first()`.
List<String> splitUnion(String expression) {
  final members = <String>[];
  var depth = 0;
  var start = 0;
  for (var i = 0; i < expression.length; i++) {
    final c = expression[i];
    if (c == '(') depth++;
    if (c == ')') depth--;
    if (c == '|' && depth == 0) {
      members.add(expression.substring(start, i).trim());
      start = i + 1;
    }
  }
  members.add(expression.substring(start).trim());
  return members.where((m) => m.isNotEmpty).toList();
}

/// Rewrites a search expression into the subset [_buildDartAccessor] parses.
///
/// Two spellings the specification uses that the accessor compiler does not:
///
///   `(Observation.value as Quantity)`  -> `Observation.value.ofType(Quantity)`
///   `(X.useContext.value.ofType(Y))`   -> `X.useContext.value.ofType(Y)`
///
/// Both are ordinary FHIRPath; the compiler simply recognises the function
/// form and not the parenthesised or infix ones. This is a spelling change,
/// not a semantic one.
String _normaliseExpression(String expression) {
  var e = expression.trim();

  // Strip one balanced wrapping pair, and only if it wraps the whole thing.
  while (e.startsWith('(') && e.endsWith(')')) {
    var depth = 0;
    var wrapsAll = true;
    for (var i = 0; i < e.length; i++) {
      if (e[i] == '(') depth++;
      if (e[i] == ')') depth--;
      if (depth == 0 && i < e.length - 1) {
        wrapsAll = false;
        break;
      }
    }
    if (!wrapsAll) break;
    e = e.substring(1, e.length - 1).trim();
  }

  // Infix cast to the function form, e.g. `Observation.value as Quantity`.
  // Anchored at the end so a nested `as` inside a where() is left alone.
  final infix = RegExp(r'^(.*?)\s+as\s+([A-Za-z][A-Za-z0-9]*)$');
  final match = infix.firstMatch(e);
  if (match != null) {
    e = '${match.group(1)}.ofType(${match.group(2)})';
  }

  return e;
}

String _makeDartClass(String type) =>
    ['Group', 'Endpoint', 'List'].contains(type) ? 'Fhir$type' : type;

String _resourceTypeToResource(String s) {
  final firstSegment = s.split('.').first;
  return s.replaceFirst(firstSegment, 'resource');
}

String _extractIterableType(String accessorCode) {
  final match = RegExp(
    r'\.makeIterable<fhir\.([\w?]+)>',
  ).firstMatch(accessorCode);
  if (match != null) {
    final rawType = match.group(1) ?? 'FhirBase';
    return 'fhir.${rawType.replaceAll('?', '')}';
  }
  return 'fhir.FhirBase';
}

String _firstLetterToUpperCase(String s) {
  return s[0].toUpperCase() + s.substring(1);
}

String _fhirFieldToDartName(String field) =>
    const <String>[
          'abstract',
          'else',
          'import',
          'show',
          'as',
          'enum',
          'in',
          'static',
          'assert',
          'export',
          'interface',
          'super',
          'async',
          'extends',
          'is',
          'switch',
          'await',
          'extension',
          'late',
          'sync',
          'break',
          'external',
          'library',
          'this',
          'case',
          'factory',
          'mixin',
          'throw',
          'catch',
          'false',
          'new',
          'true',
          'class',
          'final',
          'null',
          'try',
          'const',
          'finally',
          'on',
          'typedef',
          'continue',
          'for',
          'operator',
          'var',
          'covariant',
          'function',
          'part',
          'void',
          'default',
          'get',
          'required',
          'while',
          'deferred',
          'hide',
          'rethrow',
          'with',
          'do',
          'if',
          'return',
          'yield',
          'dynamic',
          'implements',
          'set',
        ].contains(field)
        ? '${field}_'
        : field;

String _whereIsType(String type) => '''
?.where((e) {
    final ref = e?.reference?.toString().split('/') ?? [];
    return ref.length > 1 && ref[ref.length - 2] == '$type';
  })''';

/// `where(field='value')` compares a primitive, so it only makes sense when
/// the field IS one. `Identifier.type` is a CodeableConcept, and emitting
/// `e.type?.valueString` for it produced Dart that does not compile.
String _whereEquals(String field, String type, {String? ownerType}) {
  final fieldType = ownerType == null ? null : fhirFieldMap[ownerType]?[field];
  if (ownerType != null &&
      (fieldType == null || !fieldType.type.isFhirPrimitive)) {
    throw Exception(
      "where($field='$type') needs a primitive, "
      'but $ownerType.$field is ${fieldType?.type ?? 'unknown'}',
    );
  }
  return "?.where((e) => e.$field?.valueString == '$type')";
}

String _inCasePolymorphic(String type, String segment, List<String> segments) {
  if (type == 'X') {
    var containingType = '';
    var currentType = segments[0];

    for (var i = 1; i < segments.length; i++) {
      if (segments[i] == segment) {
        containingType = currentType;
        break;
      }
      final fields = fhirFieldMap[currentType];
      if (fields == null) break;
      final field = fields[segments[i]];
      if (field == null) break;
      currentType = field.type;
    }

    final typeToAppend =
        containingType.isNotEmpty ? containingType : segments[0];
    return '${_firstLetterToUpperCase(segment)}X$typeToAppend';
  }
  return type;
}

/// [_buildDartAccessor] for a test: the Dart accessor for one expression.
String buildDartAccessor(String expression) =>
    _buildDartAccessor((expression, 'test', 'test'));

String _buildDartAccessor((String, String, String) searchParameter) {
  final segments = splitPath(searchParameter.$1);
  if (segments.isEmpty) return '';
  // Keep segments[0] as the original FHIR type name for resolveSimplePath lookups.
  // Use dartClassName only when writing Dart code to the output buffer.
  final dartClassName = _makeDartClass(segments[0]);
  final sb = StringBuffer();
  var isList = false;
  for (var i = 0; i < segments.length; i++) {
    final segment = segments[i];
    // `Bundle.entry[0].resource.ofType(Composition)` (R5 `as Composition`,
    // rewritten to ofType before this): the nested resource narrowed by
    // type. On a single value makeIterable<T> is a CAST (`<T>[this as T]`),
    // so the narrowing cannot be its generic: a document Bundle's first
    // entry threw "Composition is not a subtype of MessageHeader" in the
    // message extractor (fhir_r5_db regen_2026_09_13_test, before this).
    // Lift to Iterable<Resource> first, then whereType.
    if (segment.startsWith('ofType(') &&
        (sb.toString().endsWith('.makeIterable<fhir.Resource>()') ||
            sb.toString().endsWith('?.resource'))) {
      final narrowed = _makeDartClass(
        segment.substring('ofType('.length, segment.length - 1),
      );
      if (sb.toString().endsWith('?.resource')) {
        sb.write('?.makeIterable<fhir.Resource>()');
      }
      sb.write('?.whereType<fhir.$narrowed>()');
      continue;
    }
    // `extension('url').value` (R5/R6 CareTeam name through careteam-alias):
    // the extensions with that url, then their value. The value's type is
    // whatever the extension carries, so the iterable is over FhirBase and
    // the row builder reads the type off the node. Terminal: nothing after
    // `.value` is supported.
    final extensionCall = RegExp(
      r"^extension\('([^']+)'\)$",
    ).firstMatch(segment);
    if (extensionCall != null) {
      final url = extensionCall.group(1)!;
      final next = i + 1 < segments.length ? segments[i + 1] : null;
      if (next != 'value' || i + 1 != segments.length - 1) {
        throw Exception(
          "extension('url') is supported only as extension('url').value: "
          '${searchParameter.$1}',
        );
      }
      if (i == 1) {
        sb.write("?.extension_?.where((e) => e.url.valueString == '$url')");
      } else {
        sb.write(
          '?.expand((e) => e?.extension_ ?? <fhir.FhirExtension>[])'
          "?.where((e) => e.url.valueString == '$url')",
        );
      }
      sb.write(
        '?.map<fhir.FhirBase?>((e) => e.valueX as fhir.FhirBase?)'
        '?.makeIterable<fhir.FhirBase>()',
      );
      break;
    }
    // `where(extension('url').exists())` (R5/R6 QuestionnaireResponse
    // item-subject): keep the elements that carry the extension.
    final whereExtension = RegExp(
      r"^where\(extension\('([^']+)'\)\.exists\(\)\)$",
    ).firstMatch(segment);
    if (whereExtension != null) {
      final url = whereExtension.group(1)!;
      final filtered = resolveSimplePath(segments.sublist(0, i).join('.'));
      if (!(filtered?.isList ?? isList)) {
        throw Exception(
          "where(extension('url').exists()) needs a list: ${searchParameter.$1}",
        );
      }
      sb.write(
        '?.where((e) => e?.extension_?.any((x) => x.url.valueString == '
        "'$url') ?? false)",
      );
      continue;
    }
    // A terminal `.exists()` (R6 Appointment has-recurrence-template and
    // is-recurring): one boolean per resource, true when the path has a
    // value. The boolean is built from the accessor so far, relative to the
    // resource, so the emitted loop keeps its usual shape.
    if (segment == 'exists()' && i == segments.length - 1) {
      final built = sb.toString();
      final member =
          built.startsWith(dartClassName)
              ? built.substring(dartClassName.length)
              : built;
      final tested = resolveSimplePath(segments.sublist(0, i).join('.'));
      final test =
          (tested?.isList ?? isList)
              ? '((e$member)?.isNotEmpty ?? false)'
              : '(e$member != null)';
      sb
        ..clear()
        ..write(
          '$dartClassName.makeIterable<fhir.$dartClassName>()'
          '?.map<fhir.FhirBoolean?>((e) => fhir.FhirBoolean($test))'
          '?.makeIterable<fhir.FhirBoolean>()',
        );
      break;
    }
    if (i > 0 && segments[i - 1].startsWith('ofType(')) {
      // One member after a narrowing: `value.ofType(CodeableConcept).text`
      // (R5 Observation value-markdown), `concentration.ofType(Ratio)
      // .numerator` (R6 Ingredient). The ofType branches below leave the
      // accessor at the narrowed value, so the member is read off it; the
      // type comes from the narrowed type's own field map. Only ONE member
      // is supported: a second would need resolveSimplePath to see through
      // the ofType, which it cannot, so it still throws.
      if (i > 1 && segments[i - 2].startsWith('ofType(')) {
        throw Exception('chained after ofType(): ${searchParameter.$1}');
      }
      final narrowed = _firstLetterToUpperCase(
        segments[i - 1].split('ofType(').last.split(')').first,
      );
      final field = fhirFieldMap[narrowed]?[segment];
      if (field == null || i != segments.length - 1) {
        throw Exception('chained after ofType(): ${searchParameter.$1}');
      }
      final memberType = _inCasePolymorphic(field.type, segment, segments);
      final safeSeg = field.type == 'X' ? '${segment}X' : segment;
      final dartName = _fhirFieldToDartName(safeSeg);
      if (isList) {
        if (field.isList) {
          sb.write('?.expand((e) => e?.$dartName ?? <fhir.$memberType>[])');
        } else {
          sb.write('?.map<fhir.$memberType?>((e) => e?.$dartName)');
        }
      } else {
        sb.write('?.$dartName');
      }
      sb.write('?.makeIterable<fhir.$memberType>()');
      continue;
    }
    final priorPath = segments.sublist(0, i).join('.');
    final fhirField = resolveSimplePath(priorPath);
    if (fhirField == null) {
      if (i == 0) {
        sb.write(dartClassName);
        if (segments.length == 1) {
          sb.write('.makeIterable<fhir.$dartClassName>()');
        }
      } else {
        if (isList) {
          // A member after a where(): `relatedArtifact.where(type='x')
          // .resource`. The iterable's element type is the MEMBER's type,
          // read off the parent's field map. This used to write the
          // parent's own type (`makeIterable<fhir.RelatedArtifact>()` over
          // canonicals), and makeIterable is a whereType, so every such
          // parameter — 35 in R4, all the relatedArtifact ones — quietly
          // indexed nothing.
          final priorSegments = splitPath(priorPath);
          final parent = resolveSimplePath(
            priorSegments.sublist(0, priorSegments.length - 1).join('.'),
          );
          final member = fhirFieldMap[parent!.type]?[segment];
          if (member == null) {
            throw Exception('Field not found in $segment');
          }
          final memberType = _inCasePolymorphic(member.type, segment, segments);
          final safeSeg = member.type == 'X' ? '${segment}X' : segment;
          final dartName = _fhirFieldToDartName(safeSeg);
          if (member.isList) {
            sb.write(
              '?.expand((e) => e?.$dartName ?? <fhir.$memberType>[])?.makeIterable<fhir.$memberType>()',
            );
          } else {
            sb.write(
              '?.map((e) => e?.$dartName)?.makeIterable<fhir.$memberType>()',
            );
          }
        } else if (segment.contains('[')) {
          final firstSegment = segment.split('[').first;
          sb.write('.$firstSegment?.firstOrNull');
        } else {
          final thisField = resolveSimplePath('$priorPath.$segment');
          final safeSeg = thisField?.type == 'X' ? '${segment}X' : segment;
          sb.write('?.${_fhirFieldToDartName(safeSeg)}');
          if (safeSeg == 'resource' && i == segments.length - 1) {
            sb.write('?.makeIterable<fhir.Resource>()');
          }
          if (thisField != null) {
            final thisType = _inCasePolymorphic(
              thisField.type,
              segment,
              segments,
            );
            if (thisType.isFhirPrimitive || i == segments.length - 1) {
              sb.write('?.makeIterable<fhir.$thisType>()');
            }
          }
        }
      }
      continue;
    }
    isList = isList || fhirField.isList;

    final pattern = RegExp(r'where\(resolve\(\) is (.+)\)');
    if (pattern.hasMatch(segment)) {
      final whereSegments = segment.split(' ');
      final type = whereSegments[whereSegments.length - 1].split(')')[0];
      if (i != 0 && isList) {
        sb.write(
          '${_whereIsType(type)}?.makeIterable<fhir.${fhirField.type}>()',
        );
      } else {
        sb.write(
          '?.makeIterable<fhir.${fhirField.type}>()${_whereIsType(type)}',
        );
      }
      isList = true;
    } else {
      final patternType = RegExp(r"where\(type='(.+)'\)");
      if (patternType.hasMatch(segment)) {
        final match = patternType.firstMatch(segment);
        final type = match?.group(1);
        if (type == null) {
          throw Exception('Type not found in $segment');
        }

        if (i != 0 && isList) {
          sb.write(_whereEquals('type', type, ownerType: fhirField.type));
        } else {
          final thisField = fhirFieldMap[fhirField.type]?[segment];
          var thisType = thisField?.type;
          if (thisType == null) {
            throw Exception('Type not found in $segment');
          }
          final safeSeg = thisType == 'X' ? '${segment}X' : segment;
          thisType = _inCasePolymorphic(thisType, segment, segments);
          sb.write(
            '.${_fhirFieldToDartName(safeSeg)}.makeIterable<fhir.$thisType>()${_whereEquals('type', type, ownerType: fhirField.type)}',
          );
        }
        isList = true;
      } else {
        final patternSystem = RegExp(r"where\(system='(.+)'\)");
        if (patternSystem.hasMatch(segment)) {
          final match = patternSystem.firstMatch(segment);
          final type = match?.group(1);
          if (type == null) {
            throw Exception('Type not found in $segment');
          }

          if (i != 0 && isList) {
            sb.write(_whereEquals('system', type, ownerType: fhirField.type));
            if (i == segments.length - 1) {
              final thisFhirField = resolveSimplePath(priorPath);
              sb.write('?.makeIterable<fhir.${thisFhirField!.type}>()');
            }
          } else {
            final thisField = fhirFieldMap[fhirField.type]?[segment];
            var thisType = thisField?.type;
            if (thisType == null) {
              throw Exception('Type not found in $segment');
            }
            final safeSeg = thisType == 'X' ? '${segment}X' : segment;
            thisType = _inCasePolymorphic(thisType, segment, segments);
            sb.write(
              '.${_fhirFieldToDartName(safeSeg)}.makeIterable<fhir.$thisType>()${_whereEquals('system', type, ownerType: fhirField.type)}',
            );
          }
          isList = true;
        } else if (isList) {
          final patternOfTypeList = RegExp(r'ofType\((.+)\)');
          if (patternOfTypeList.hasMatch(segment)) {
            // ofType(X) narrows a polymorphic field — same as as(X).
            // Rewrite the prior valueX accessor to valueQuantity etc.
            final ofTypeName = _firstLetterToUpperCase(
              segment.split('ofType(').last.split(')').first,
            );

            // Same fail-closed check as the non-list branch: only emit a
            // concrete variant the model actually declares.
            final ownerPath = segments.sublist(0, i - 1).join('.');
            final ownerField = resolveSimplePath(ownerPath);
            final ownerType = ownerField?.type ?? _makeDartClass(segments[0]);
            final plainField = fhirFieldMap[ownerType]?[segments[i - 1]];
            final concreteField = '${segments[i - 1]}$ofTypeName';
            // See the note on the other ofType site: narrowing to the type the
            // field already has is a no-op.
            final isNoOp = plainField != null && plainField.type == ofTypeName;
            if (!isNoOp && fhirFieldMap[ownerType]?[concreteField] == null) {
              throw Exception(
                'No $ownerType.$concreteField for ${searchParameter.$1}',
              );
            }
            if (isNoOp) {
              continue;
            }

            final dartType = ofTypeName.toNamedDartType;
            final tempSb = sb.toString();
            var newSb = tempSb.replaceAllMapped(
              RegExp(r'fhir\.([A-Z]\w*X[A-Z]\w*)'),
              (m) => 'fhir.$dartType',
            );
            if (i > 0) {
              final priorSeg = segments[i - 1];
              newSb = newSb.replaceAll(
                '?.${priorSeg}X',
                '?.$priorSeg$ofTypeName',
              );
            }
            sb
              ..clear()
              ..write(newSb);
            if (i == segments.length - 1) {
              sb.write('?.makeIterable<fhir.$dartType>()');
            }
          } else {
            final thisField = fhirFieldMap[fhirField.type]?[segment];
            if (thisField == null) {
              throw Exception('Field not found in $segment');
            }
            final thisType = _inCasePolymorphic(
              thisField.type,
              segment,
              segments,
            );
            final safeSeg = thisField.type == 'X' ? '${segment}X' : segment;
            if (thisField.isList) {
              sb.write(
                '?.expand((e) => e?.${_fhirFieldToDartName(safeSeg)} ?? <fhir.$thisType>[])',
              );
              if (i == segments.length - 1) {
                sb.write('?.makeIterable<fhir.$thisType>()');
              }
            } else {
              sb.write(
                '?.map<fhir.$thisType?>((e) => e?.${_fhirFieldToDartName(safeSeg)})',
              );
              if (i == segments.length - 1) {
                sb.write('?.makeIterable<fhir.$thisType>()');
              }
            }
          }
        } else {
          final patternAsOrOfType = RegExp(r'(?:as|ofType)\((.+)\)');
          if (patternAsOrOfType.hasMatch(segment)) {
            final asType = _firstLetterToUpperCase(
              segment.split('(').last.split(')').first,
            );

            // Fail closed. A choice element only has the concrete variants the
            // model actually declares — Observation.value has valueQuantity
            // and valueCodeableConcept but no valueCanonical or valueMarkdown,
            // even though the specification lists search parameters for them.
            // Emitting the accessor regardless produced Dart that referenced a
            // getter that does not exist, so the whole package stopped
            // compiling. Throwing here skips the parameter with a warning,
            // which is what the caller already expects for anything it cannot
            // express.
            final ownerPath = segments.sublist(0, i - 1).join('.');
            final ownerField = resolveSimplePath(ownerPath);
            final ownerType = ownerField?.type ?? _makeDartClass(segments[0]);
            final plainField = fhirFieldMap[ownerType]?[segments[i - 1]];
            final concreteField = '${segments[i - 1]}$asType';
            // A narrowing to the type the field already has is a no-op —
            // TestScript.scope.conformance is a CodeableConcept and the
            // specification still writes ofType(CodeableConcept) on it. Leave
            // the accessor alone rather than inventing conformanceCodeableConcept.
            final isNoOp = plainField != null && plainField.type == asType;
            if (!isNoOp && fhirFieldMap[ownerType]?[concreteField] == null) {
              throw Exception(
                'No $ownerType.$concreteField for ${searchParameter.$1}',
              );
            }
            if (isNoOp) {
              continue;
            }

            final tempSb = sb.toString();
            sb
              ..clear()
              ..write('${tempSb.substring(0, tempSb.length - 1)}$asType');
            // Not when a member follows: `ofType(X).text` reads it off the
            // narrowed value and collects at the end itself.
            if (i == segments.length - 1) {
              sb.write('?.makeIterable<fhir.${asType.toNamedDartType}>()');
            }
          } else {
            final thisField = fhirFieldMap[fhirField.type]?[segment];
            final safeSeg = thisField?.type == 'X' ? '${segment}X' : segment;
            sb.write('?.${_fhirFieldToDartName(safeSeg)}');
            if (thisField != null && i == segments.length - 1) {
              final thisType = _inCasePolymorphic(
                thisField.type,
                segment,
                segments,
              );
              sb.write('?.makeIterable<fhir.$thisType>()');
            }
          }
        }
      }
    }
  }
  final accessor = sb.toString();

  // Last line of defence. Every branch above builds Dart by string
  // concatenation, and a path shape none of them fully recognised — a `[0]`
  // index, for instance, defeats resolveSimplePath and everything after it is
  // emitted blind — can leave a FHIRPath function sitting in what is supposed
  // to be Dart. `ofType` is not a method on any generated type, so if one
  // survives to here the accessor would not compile and the whole package
  // would fail to build. Throwing skips the parameter with a warning, which
  // is the outcome the caller already handles.
  // `where` is deliberately emitted — it is a real method on Iterable. The
  // rest are FHIRPath functions with no Dart equivalent, so one surviving into
  // the output means a branch above gave up half way through a shape it did
  // not recognise.
  //
  // `.exists(` is deliberately absent from this list. The `deceased` search
  // parameters emit it on purpose and a post-processing pass further down
  // rewrites the whole line into a FhirBoolean comparison. Rejecting it here
  // would throw before that pass ever runs, and did — it silently dropped the
  // deceased parameter from all three versions.
  for (final leaked in const [
    '.ofType(',
    '.resolve(',
    '.extension(',
    '.as(',
  ]) {
    if (accessor.contains(leaked)) {
      throw Exception(
        'unresolved $leaked in accessor for ${searchParameter.$1}',
      );
    }
  }

  // A bare exists() that the deceased rewrite will not catch is still a
  // FHIRPath function sitting in Dart.
  if (accessor.contains('.exists(') &&
      !accessor.contains('deceasedX?.exists(')) {
    throw Exception('unresolved exists() for ${searchParameter.$1}');
  }

  return accessor;
}
