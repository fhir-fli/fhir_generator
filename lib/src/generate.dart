// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:fhir_generator/fhir_generator.dart';

void classesFromStructureDefinitions(
  Generator generator,
  FhirVersionConfig config,
) {
  // Clear the runtime field map in case of multiple runs in the same process
  fhirFieldMap.clear();

  final definitionBundles = _getStructureDefinitionBundles(config);
  final fieldMapBuffer = StringBuffer();
  final classes = <String, WritableClass>{};

  for (final file in definitionBundles) {
    classes.addAll(_processBundle(file, fieldMapBuffer, generator, config));
  }

  _writeFhirFieldMap(fieldMapBuffer, config);

  writeFromPath(
    classes,
    config.packageName,
    config.resourceType,
    config.fhirDirectory,
  );

  // Generate polymorphic types after processing all bundles
  _generatePolymorphicPartsFromClasses(
    classes,
    generator,
    config.fhirDirectory,
    config.builderDirectory,
    config,
  );
}

String resolveFilePath(
  String className,
  Generator generator,
  String fhirDirectory,
) {
  final writeFileName = className.fileNameFromClassName(generator.nameMap);

  // Early exit if no valid file name is found
  if (writeFileName == null) {
    print(
      'Warning: Skipping file generation for class $className, invalid file '
      'name.',
    );
    throw ArgumentError('Invalid file name for class $className');
  }

  // Prepare the file path based on the class type (resource or data type)
  final fileTypeDirectory =
      className.isResource ? 'resource_types' : 'data_types';
  final filePath =
      '$fhirDirectory/$fileTypeDirectory/${writeFileName.properFileName}.dart';
  return filePath;
}

void _generatePolymorphicPartsFromClasses(
  Map<String, WritableClass> classes,
  Generator generator,
  String fhirDirectory,
  String builderDirectory,
  FhirVersionConfig config,
) {
  final polymorphicBuffer = StringBuffer();
  final typesMap = <String, List<String>>{};

  for (final entry in classes.entries) {
    final writableClass = entry.value;
    final allTypes = <String>{};
    // Check for polymorphic fields in the class
    for (final field in writableClass.fields.where((f) => f.isPolymorphic)) {
      final fieldName = field.dartName.capitalize;
      final polymorphicTypes = field.polymorphicTypes;
      for (final type in polymorphicTypes) {
        if (!typesMap.containsKey(type)) {
          typesMap[type] = <String>[];
        }
        typesMap[type]!.add(fieldName);
      }
      if (!allTypes.contains(fieldName)) {
        polymorphicBuffer
          ..writeln(formatComment(field.comment))
          ..writeln(
            'abstract class $fieldName extends DataType implements '
            'PolymorphicType {}',
          );
      }
      allTypes.add(fieldName);
    }
  }

  writeBuilderPolymorphicFile(
    polymorphicBuffer,
    typesMap,
    generator,
    builderDirectory,
    config,
  );

  writePolymorphicFile(
    polymorphicBuffer,
    typesMap,
    generator,
    fhirDirectory,
    config,
  );
}

List<String> _getStructureDefinitionBundles(FhirVersionConfig config) {
  return <String>[config.resourceProfilesPath, config.typeProfilesPath];
}

/// Registers in [generator.valueSets] every value set a `code` element of
/// the version's StructureDefinitions is bound to, exactly as
/// [classesFromStructureDefinitions] does on its way to writing the
/// classes, and writes nothing. For a regeneration of the enums alone
/// (`bin/regen_enums.dart`): [writeEnums] walks that list, so without this
/// pass it writes no enum at all.
void registerBoundValueSets(Generator generator, FhirVersionConfig config) {
  for (final file in _getStructureDefinitionBundles(config)) {
    final bundle =
        jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>;
    for (final dynamic entry in bundle['entry'] as List<dynamic>) {
      if (!_isValidStructureDefinition(entry)) continue;
      final sd =
          (entry as Map<String, dynamic>)['resource'] as Map<String, dynamic>;
      if (!(sd['name'] as String).shouldGenerate) continue;
      final elements =
          (sd['snapshot'] as Map<String, dynamic>?)?['element'] as List?;
      if (elements == null) continue;
      for (final dynamic element in elements) {
        _registerBinding(element as Map<String, dynamic>, generator);
      }
    }
  }
}

/// The FHIR type of one `ElementDefinition.type` entry.
///
/// An element whose type `code` is a FHIRPath System type
/// (`http://hl7.org/fhirpath/System.String`) carries its FHIR type in the
/// `structuredefinition-fhir-type` extension: every resource's own `id` is
/// `id` and `Extension.url` is `uri` in R4B, R5 and R6 alike
/// (profiles-resources.json, profiles-types.json). That FHIR type is used.
///
/// Element ids (`Element.id` and its copies in every backbone element and
/// data type) stay `string`, the System code's own FHIR type: HL7 tags them
/// `string` in 483 (R4B), 613 (R5) and 653 (R6) copies and `id` in 41, 46
/// and 47 data-type roots, and the one `Element` base class that holds them
/// can have only one type.
String fhirTypeOfElementType(
  Map<String, dynamic> type,
  String path,
  String className,
) {
  final code = type['code'] as String;
  if (!code.startsWith('http://hl7.org/fhirpath/')) return code;
  final segments = path.split('.');
  final isResourceId =
      segments.length == 2 && segments.last == 'id' && className.isResource;
  if (segments.last == 'id' && !isResourceId) return code;
  for (final dynamic extension
      in (type['extension'] as List<dynamic>?) ?? const <dynamic>[]) {
    final map = extension as Map<String, dynamic>;
    if (map['url'] ==
        'http://hl7.org/fhir/StructureDefinition/structuredefinition-fhir-type') {
      return map['valueUrl'] as String? ?? code;
    }
  }
  return code;
}

/// The binding check of [_buildWritableClasses]: a `code` element bound to
/// a value set the generator holds registers that value set. Returns the
/// value set's url when it did.
String? _registerBinding(Map<String, dynamic> element, Generator generator) {
  if (element['binding'] != null &&
      (element['binding'] as Map<String, dynamic>)['valueSet'] != null &&
      element['type'] is List<dynamic> &&
      (element['type'] as List<dynamic>).length == 1 &&
      ((element['type'] as List<dynamic>).first
              as Map<String, dynamic>)['code'] ==
          'code') {
    final fullUrl =
        (element['binding'] as Map<String, dynamic>)['valueSet'] as String;
    final valueSetUrl = fullUrl.splitOffVersion;
    if (generator.codesAndVS.keys.contains(valueSetUrl)) {
      generator.valueSets.add(valueSetUrl);
      return valueSetUrl;
    }
  }
  return null;
}

Map<String, WritableClass> _processBundle(
  String file,
  StringBuffer fieldMapBuffer,
  Generator generator,
  FhirVersionConfig config,
) {
  final content = File(file).readAsStringSync();
  final bundle = jsonDecode(content) as Map<String, dynamic>;
  final classes = <String, WritableClass>{};

  for (final dynamic entry in bundle['entry'] as List<dynamic>) {
    if (_isValidStructureDefinition(entry)) {
      classes.addAll(
        _generateFromSd(
          (entry as Map<String, dynamic>)['resource'] as Map<String, dynamic>,
          fieldMapBuffer,
          generator,
          config,
        ),
      );
    }
  }
  return classes;
}

void _writeFhirFieldMap(
  StringBuffer fhirFieldMapBuffer,
  FhirVersionConfig config,
) {
  // Add the opening lines for fhirFieldMap
  final finalBuffer =
      StringBuffer()
        ..writeln('''
// ignore_for_file: require_trailing_commas

/// FHIR Field
class FhirField {
  /// Constructor
  const FhirField(this.isList, this.type);

  /// Whether the field is a list
  final bool isList;

  /// The type of the field
  final String type;
}

/// Resolves a simple path to a FHIR field, this means it can only have
/// identifiers and ".", it is not in anyway a full FHIRPath implementation
/// Types whose Dart class name is prefixed because Dart reserves the word.
const _renamedTypes = {'Group', 'Endpoint', 'List'};

FhirField? resolveSimplePath(String path) {
  final segments = path.split('.');
  if (segments.isEmpty) return null;

  // See the note in fhir_field_map_runtime.dart: Group, Endpoint and List are
  // keyed by their Dart class names because Dart reserves those words.
  var currentType = _renamedTypes.contains(segments.first)
      ? 'Fhir' + segments.first
      : segments.first;

  // Walk through each segment of the path
  for (var i = 1; i < segments.length; i++) {
    final fieldName = segments[i];

    // Look up the current type in the field map
    final typeFields = fhirFieldMap[currentType];
    if (typeFields == null) return null;

    // Look up the current field
    final field = typeFields[fieldName];
    if (field == null) return null;

    // Update current type for next iteration
    currentType = field.type;

    // If this is the last segment, return the field
    if (i == segments.length - 1) {
      return field;
    }
  }

  return null;
}

/// Field map for FHIR structures
final Map<String, Map<String, FhirField>> fhirFieldMap =
    <String, Map<String, FhirField>>{''')
        // Add the content from the buffer passed during processing
        ..writeln(fhirFieldMapBuffer.toString())
        // Close the map
        ..writeln('};');

  // Write the result to a file (e.g., fhir_field_map.dart)
  File(
    '${config.fhirDirectory}/utils/fhir_field_map.dart',
  ).writeAsStringSync(finalBuffer.toString());
}

Map<String, WritableClass> _generateFromSd(
  Map<String, dynamic> sd,
  StringBuffer fhirFieldMapBuffer,
  Generator generator,
  FhirVersionConfig config,
) {
  final className = sd['name'] as String;
  if (!className.shouldGenerate) return {};
  if (sd['snapshot'] == null ||
      (sd['snapshot'] as Map<String, dynamic>)['element'] == null) {
    print(
      'Error: StructureDefinition does not contain "snapshot" or "element"',
    );
    return {};
  }

  final classes = _buildWritableClasses(
    sd,
    sd['name'] as String,
    generator,
    config,
  );
  _checkEveryBackboneIsUsed(classes);

  final classFileName = sd['name'] as String;

  final writeFileName =
      (sd['name'] as String)
          .fileNameFromClassName(generator.nameMap)
          ?.properFileName;
  if (writeFileName == null) {
    throw Exception(
      'Unable to generate file name from class name $classFileName.',
    );
  }

  final (buffer, polymorphicFields) = generateClassBuffer(
    classes,
    writeFileName,
    fhirFieldMapBuffer,
    config,
  );

  writeToFile(buffer, sd['name'] as String, generator, config.fhirDirectory);

  final copyWith = generateCopyWithFile(classes, writeFileName, config);

  writeToFile(
    copyWith,
    sd['name'] as String,
    generator,
    config.fhirDirectory,
    true,
  );

  final (builderBuffer, builderPolymorphicFields) = generateBuilderClassBuffer(
    classes,
    fhirFieldMapBuffer,
    config,
  );

  writeToFile(
    builderBuffer,
    sd['name'] as String,
    generator,
    config.builderDirectory,
  );

  return classes;
}

Map<String, WritableClass> _buildWritableClasses(
  Map<String, dynamic> sd,
  String className,
  Generator generator,
  FhirVersionConfig config,
) {
  final classes = <String, WritableClass>{};

  final elements =
      (sd['snapshot'] as Map<String, dynamic>)['element'] as List<dynamic>;

  final rootElement =
      elements.firstWhereOrNull(
            (dynamic element) =>
                (element as Map<String, dynamic>)['path'] == className,
          )
          as Map<String, dynamic>?;

  classes[className] = WritableClass(
    classPath: className,
    className: className,
    comment: rootElement?['definition'] as String? ?? '',
  );

  // Choice elements whose short interface name (element name + resource +
  // holding element) is shared by more than one element of this resource:
  // each of those is named by its full path instead (R4B Citation's two
  // relatesTo, R6 TestPlan's two scope, R6 MolecularDefinition's three
  // coordinateInterval start/end).
  final shortChoiceNameCounts = <String, int>{};
  for (final dynamic e in elements) {
    final parts = ((e as Map<String, dynamic>)['path'] as String).split('.');
    if (parts.length < 2 || !parts.last.endsWith('[x]')) continue;
    final holder = parts.sublist(0, parts.length - 1);
    final key = '${parts.last}|${holder.first}|${holder.last}';
    shortChoiceNameCounts[key] = (shortChoiceNameCounts[key] ?? 0) + 1;
  }

  for (final dynamic elementDefinition in elements) {
    final element = elementDefinition as Map<String, dynamic>;
    String? enumName;
    if (className.toLowerCase().contains('param')) {
      print('path: ${element['path']}');
    }

    // Handle ValueSets if binding is present
    final valueSetUrl = _registerBinding(element, generator);
    if (valueSetUrl != null) {
      final newEnumName = getEnumNameFromValueSet(
        valueSetUrl,
        generator.codesAndVS[valueSetUrl]!,
        generator.nameMap,
      );
      if (!badValueSets.contains(newEnumName)) {
        enumName = newEnumName;
      }
    }

    final path = elementDefinition['path'] as String;
    final classPath = path.findLongestMatch(classes.keys.toList());

    if (className.isResource &&
        elementDefinition['type'] is List<dynamic> &&
        (elementDefinition['type'] as List<dynamic>).length == 1 &&
        ((elementDefinition['type'] as List<dynamic>).first
                as Map<String, dynamic>)['code'] ==
            'BackboneElement') {
      _generateBackboneOrElementTypeClass(
        classes,
        path,
        className,
        element,
        true,
      );
    } else if ((className.isDataType ||
            className.isBackboneType ||
            className.isQuantity) &&
        elementDefinition['type'] is List<dynamic> &&
        (elementDefinition['type'] as List<dynamic>).length == 1 &&
        ((elementDefinition['type'] as List<dynamic>).first
                as Map<String, dynamic>)['code'] ==
            'Element') {
      _generateBackboneOrElementTypeClass(
        classes,
        path,
        className,
        element,
        false,
      );
    }

    final types = elementDefinition['type'] as List<dynamic>?;
    final fieldName = path.split('.').last;
    final isRequired =
        (int.tryParse(elementDefinition['min']?.toString() ?? '') ?? 0) >= 1 ||
        elementDefinition['min'] == '+';
    final isList = elementDefinition['max'] == '*';

    if (types == null) {
      if (elementDefinition['path'] != className) {
        String? referenceFieldType;
        final contentReference = (elementDefinition['contentReference']
                as String?)
            ?.replaceFirst('#', '');
        for (final key in classes.keys) {
          referenceFieldType =
              classes[key]!.fields.firstWhereOrNull((field) {
                return field.path.toLowerCase() ==
                    contentReference?.toLowerCase();
              })?.fhirType;
          if (referenceFieldType != null) {
            break;
          }
        }

        if (referenceFieldType == null) {
          print(
            'Warning: No type found for $path '
            '${elementDefinition['contentReference']}',
          );
          continue; // Skip adding this field if type not found.
        }
        final newTypeString =
            referenceFieldType.isPrimitiveType
                ? enumName ?? referenceFieldType
                : referenceFieldType;

        classes[classPath]!.addField(
          Field(
            fhirName: fieldName,
            fhirType: newTypeString,
            comment: element['definition'] as String? ?? '',
            needsElement: referenceFieldType.isPrimitiveType,
            isEnum: newTypeString == enumName,
            path: path,
            isRequired: isRequired,
            isList: isList,
            config: config,
          ),
        );
      }
    } else if (types.length != 1) {
      for (final dynamic type in types) {
        final actualType = (type as Map<String, dynamic>)['code'] as String;
        final newTypeString =
            actualType.isPrimitiveType ? enumName ?? actualType : actualType;

        final oldField = classes[classPath]!.fields.firstWhereOrNull(
          (field) => field.path == path,
        );
        if (oldField != null) {
          oldField.polymorphicTypes.add(newTypeString);
        } else {
          // Resource name + the holding element's name, or the holding
          // element's full path when that short name is shared (above).
          final splitNames = classPath.split('.');
          final shared =
              (shortChoiceNameCounts['$fieldName|${splitNames.first}|'
                      '${splitNames.last}'] ??
                  0) >
              1;
          final localClassName =
              splitNames.length == 1
                  ? splitNames.first.capitalize
                  : shared
                  ? splitNames.map((n) => n.capitalize).join()
                  : splitNames.first.capitalize + splitNames.last.capitalize;
          final newField = Field(
            fhirName: '${fieldName.replaceAll('[x]', 'X')}$localClassName',
            fhirType: newTypeString,
            comment: element['definition'] as String? ?? '',
            needsElement: actualType.isPrimitiveType,
            isEnum: newTypeString == enumName,
            path: path,
            isRequired: isRequired,
            isList: isList,
            isPolymorphic: true,
            config: config,
          );
          newField.polymorphicTypes.add(newTypeString);
          classes[classPath]!.addField(newField);
        }
      }
    } else {
      var fieldType = fhirTypeOfElementType(
        types.first as Map<String, dynamic>,
        path,
        className,
      );
      if ((className.isResource && fieldType == 'BackboneElement') ||
          ((className.isBackboneType ||
                  className.isDataType ||
                  className.isQuantity) &&
              fieldType == 'Element')) {
        // The class made for this element above, under the name it was
        // given there (a second CodeSystemProperty is CodeSystemProperty1).
        fieldType =
            classes[path]?.className ??
            path.split('.').first + path.split('.').last.capitalize;
      }
      final newTypeString =
          fieldType.isPrimitiveType ? enumName ?? fieldType : fieldType;

      classes[classPath]!.addField(
        Field(
          fhirName: fieldName,
          fhirType: newTypeString,
          comment: element['definition'] as String? ?? '',
          needsElement: fieldType.isPrimitiveType,
          isEnum: newTypeString == enumName,
          path: path,
          isRequired: isRequired,
          isList: isList,
          config: config,
        ),
      );
    }
  }

  return classes;
}

String getEnumNameFromValueSet(
  String valueSetUrl,
  Map<String, dynamic> valueSet,
  Map<String, String> nameMap,
) {
  final valueSetName =
      valueSet['name'] as String? ??
      valueSet['title'] as String? ??
      valueSetUrl.split('/').last.split('|').first;

  final enumName = _restoreTypeNameCasing(valueSetName.upperCamelCase, nameMap);
  if (enumName.isResource ||
      nameMap.containsKey(enumName.toLowerCase()) ||
      nameMap.containsValue(enumName.toLowerCase()) ||
      enumNameOverlaps.contains(enumName.toLowerCase())) {
    return '${enumName}Enum';
  }
  return enumName;
}

/// HL7 spec data sometimes writes a multi-word type name as a single
/// lowercase token in a ValueSet name or id (e.g. `medicationrequest-status`,
/// `messageheader-response-request`), so [upperCamelCase] derives names like
/// `MedicationrequestStatus`. When the derived name begins with a known
/// schema type name modulo casing, restore the canonical casing from the
/// schema (`MedicationRequestStatus`).
String _restoreTypeNameCasing(String enumName, Map<String, String> nameMap) {
  final lower = enumName.toLowerCase();
  final candidates =
      nameMap.keys.where(lower.startsWith).toList()
        ..sort((a, b) => b.length.compareTo(a.length));
  for (final key in candidates) {
    final canonical = nameMap[key]!;
    // Only same-letters re-casings of multi-word type names qualify (this
    // skips lowercase primitives like `code` and underscored backbone keys
    // like `MessageHeader_Response`); otherwise fall through to the
    // next-longest candidate.
    if (canonical.toLowerCase() != key ||
        canonical[0] != canonical[0].toUpperCase() ||
        !canonical.substring(1).contains(RegExp('[A-Z]'))) {
      continue;
    }
    if (enumName.startsWith(canonical)) {
      return enumName; // already canonically cased
    }
    return canonical + enumName.substring(canonical.length);
  }
  return enumName;
}

void _generateBackboneOrElementTypeClass(
  Map<String, WritableClass> classes,
  String path,
  String className,
  Map<String, dynamic> element,
  bool isBackboneElement,
) {
  // Generate a base class name
  final baseClassName = path.split('.').first + path.split('.').last.capitalize;

  // Check for duplicate class names and add a number if necessary
  var newClassName = baseClassName;
  var classCount = 1;

  // Keep checking for existing class names, including those with numbers
  while (classes.values.any((c) => c.className == newClassName)) {
    // Increment class name with a number to avoid duplication
    newClassName = baseClassName + classCount.toString();
    classCount++;
  }

  // Create the new class for BackboneElement or Element
  classes[path] = WritableClass(
    className:
        newClassName == 'EvidenceVariable'
            ? 'EvidenceModelCharacteristicVariable'
            : newClassName,
    classPath: path,
    comment: element['definition'] as String? ?? '',
  );
}

Map<String, Map<String, dynamic>> codesAndValueSets(
  String valueSetPath,
  String examplesPath,
  String ndJsonExamplesPath,
) {
  final codesAndVS = <String, Map<String, dynamic>>{};

  final codesString = File(valueSetPath).readAsStringSync();
  final bundle = jsonDecode(codesString) as Map<String, dynamic>;

  for (final dynamic entry in bundle['entry'] as List<dynamic>) {
    if ((entry as Map<String, dynamic>)['resource'] != null &&
        entry['resource'] is Map<String, dynamic> &&
        ((entry['resource'] as Map<String, dynamic>)['resourceType'] ==
                'ValueSet' ||
            (entry['resource'] as Map<String, dynamic>)['resourceType'] ==
                'CodeSystem')) {
      codesAndVS[(entry['resource'] as Map<String, dynamic>)['url'] as String] =
          entry['resource'] as Map<String, dynamic>;
      codesAndVS[(entry['fullUrl'] as String).splitOffVersion] =
          entry['resource'] as Map<String, dynamic>;
    }
  }

  final files =
      Directory(examplesPath)
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (file) =>
                file.path.endsWith('.json') &&
                (file.path.toLowerCase().contains('valueset') ||
                    file.path.toLowerCase().contains('codesystem')),
          )
          .toList();
  for (final file in files) {
    final examplesString = file.readAsStringSync();
    final entry = jsonDecode(examplesString) as Map<String, dynamic>;
    if ((entry['resourceType'] == 'ValueSet' ||
            entry['resourceType'] == 'CodeSystem') &&
        !codesAndVS.containsKey(entry['url'] as String)) {
      codesAndVS[entry['url'] as String] = entry;
    }
  }

  final ndfiles =
      Directory(ndJsonExamplesPath)
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (file) =>
                file.path.endsWith('.ndjson') &&
                (file.path.toLowerCase().contains('valueset') ||
                    file.path.toLowerCase().contains('codesystem')),
          )
          .toList();
  for (final file in ndfiles) {
    final examplesString = file.readAsStringSync();
    final entries = examplesString.split('\n');
    for (final entryString in entries) {
      final entry = jsonDecode(entryString) as Map<String, dynamic>;
      if ((entry['resourceType'] == 'ValueSet' ||
              entry['resourceType'] == 'CodeSystem') &&
          (entry['url'] is String) &&
          !codesAndVS.containsKey(entry['url'] as String)) {
        codesAndVS[entry['url'] as String] = entry;
      }
    }
  }

  return codesAndVS;
}

bool _isValidStructureDefinition(dynamic entry) {
  return entry is Map<String, dynamic> &&
      entry['resource'] != null &&
      entry['resource'] is Map<String, dynamic> &&
      (entry['resource'] as Map<String, dynamic>)['resourceType'] ==
          'StructureDefinition';
}

/// Every class made for a backbone element is the type of the field for
/// that element. A field typed by a rebuilt name instead pointed at another
/// backbone of the same short name (R4B ClaimResponse.addItem.detail read
/// as ClaimResponse.item.detail's class) and left its own class unused, so
/// an unused backbone class stops the run.
void _checkEveryBackboneIsUsed(Map<String, WritableClass> classes) {
  final used = {
    for (final c in classes.values)
      for (final f in c.fields) f.fhirType,
  };
  final unused = [
    for (final c in classes.values)
      if (c.classPath.contains('.') && !used.contains(c.className))
        '${c.classPath} (${c.className})',
  ];
  if (unused.isNotEmpty) {
    throw StateError('Backbone classes no field uses: ${unused.join(', ')}');
  }
}
