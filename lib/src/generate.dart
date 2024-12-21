// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:collection/collection.dart';

import 'package:fhir_generator/src/export.dart';

void classesFromStructureDefinitions(Generator generator) {
  final definitionBundles = _getStructureDefinitionBundles();
  final fieldMapBuffer = StringBuffer();
  final classes = <String, WritableClass>{};

  for (final file in definitionBundles) {
    classes.addAll(_processBundle(file, fieldMapBuffer, generator));
  }

  _writeFhirFieldMap(fieldMapBuffer);

  // Generate polymorphic types after processing all bundles
  _generatePolymorphicPartsFromClasses(classes, generator);
}

String resolveFilePath(String className, Generator generator) {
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
) {
  final polymorphicBuffer = StringBuffer();

  // final polymorphicFieldsByFile = <String, StringBuffer>{};

  for (final entry in classes.entries) {
    // final className = entry.key;
    final writableClass = entry.value;

    // Resolve the file path dynamically
    // final filePath = resolveFilePath(className.split('.').first, generator);

    // Ensure a buffer exists for the file
    // final polymorphicBuffer = polymorphicFieldsByFile.putIfAbsent(
    //   filePath,
    //   () => StringBuffer()
    //     ..write(
    //       "part of '${filePath.split('/').last.replaceFirst('.dart', '')}.dart';\n\n",
    //     ),
    // );

    // Check for polymorphic fields in the class
    for (final field in writableClass.fields.where((f) => f.isPolymorphic)) {
      final fieldName = field.dartName.capitalize;
      polymorphicBuffer
        ..writeln(formatComment(field.comment))
        ..writeln('sealed class $fieldName extends DataType {}');

      //     for (final subField in field.polymorphicTypes) {
      //       final subClassName =
      //           '${subField.capitalize}${fieldName.replaceFirst('X', '')}';
      //       final superClassName =
      //           subField.isPrimitiveType && !subField.startsWith('Fhir')
      //               ? 'Fhir${subField.capitalize}'
      //               : subField.capitalize.fhirToDartTypes;

      //       // Generate code for special handling of Date, DateTime, Instant, primitives, or complex objects
      //       if (subField.capitalize == 'Date') {
      //         _handleDateConstructor(
      //           polymorphicBuffer,
      //           subClassName,
      //           superClassName,
      //           fieldName,
      //         );
      //       } else if (subField.capitalize == 'DateTime' ||
      //           subField.capitalize == 'Instant') {
      //         _handleDateTimeOrInstantConstructor(
      //           polymorphicBuffer,
      //           subClassName,
      //           superClassName,
      //           fieldName,
      //         );
      //       } else if (subField.isPrimitiveType) {
      //         _handlePrimitiveConstructor(
      //           polymorphicBuffer,
      //           subClassName,
      //           superClassName,
      //           fieldName,
      //         );
      //       } else {
      //         _handleComplexConstructor(
      //           polymorphicBuffer,
      //           subClassName,
      //           superClassName,
      //           fieldName,
      //           classes,
      //         );
      //       }
      //     }
      //   }
      // }

      // // Write all buffers to their corresponding files
      // polymorphicFieldsByFile.forEach((filePath, buffer), {
      //   ,,,if (buffer.toString().split('\n').length > 3) {
      //     final polymorphicFilePath = filePath.replaceFirst('.dart', '.g.dart');
      //     File(polymorphicFilePath).writeAsStringSync(buffer.toString());
      //     print('Successfully wrote polymorphic types to: $polymorphicFilePath');
      //   }
      // });
    }
  }
}

void _handleDateConstructor(
  StringBuffer buffer,
  String className,
  String superClassName,
  String fieldName,
) {
  buffer
    ..writeln(formatComment('[$className]'))
    ..writeln('class $className extends $superClassName')
    ..writeln('    implements $fieldName {')
    ..writeln(formatComment('Constructor for $className'))
    ..writeln('  $className.fromBase({')
    ..writeln('  required super.year,')
    ..writeln('  super.month,')
    ..writeln('  super.day,')
    ..writeln('  super.isUtc = false,')
    ..writeln('  super.element,')
    ..writeln('}) : super.fromBase();\n')
    ..writeln(formatComment('Factory constructor using [$superClassName]'))
    ..writeln('  factory $className.fromJson(Map<String, dynamic> json,) {')
    ..writeln('    final superClass = $superClassName.fromJson(json);')
    ..writeln('    return $className.fromBase(')
    ..writeln('      year: superClass.year,')
    ..writeln('      month: superClass.month,')
    ..writeln('      day: superClass.day,')
    ..writeln('      isUtc: superClass.isUtc,')
    ..writeln('      element: superClass.element,')
    ..writeln('    );')
    ..writeln('  }')
    ..writeln('}');
}

void _handleDateTimeOrInstantConstructor(
  StringBuffer buffer,
  String className,
  String superClassName,
  String fieldName,
) {
  buffer
    ..writeln(formatComment('[$className]'))
    ..writeln('class $className extends $superClassName')
    ..writeln('    implements $fieldName {')
    ..writeln(formatComment('Constructor for $className'))
    ..writeln('  $className.fromBase({')
    ..writeln('  required super.year,')
    ..writeln('  super.month,')
    ..writeln('  super.day,')
    ..writeln('  super.hour,')
    ..writeln('  super.minute,')
    ..writeln('  super.second,')
    ..writeln('  super.millisecond,')
    ..writeln('  super.microsecond,')
    ..writeln('  super.timeZoneOffset,')
    ..writeln('  super.isUtc = false,')
    ..writeln('  super.element,')
    ..writeln('}) : super.fromBase();\n')
    ..writeln(formatComment('Factory constructor using [$superClassName]'))
    ..writeln('  factory $className.fromJson(Map<String, dynamic> json,) {')
    ..writeln('    final superClass = $superClassName.fromJson(json);')
    ..writeln('    return $className.fromBase(')
    ..writeln('      year: superClass.year,')
    ..writeln('      month: superClass.month,')
    ..writeln('      day: superClass.day,')
    ..writeln('      hour: superClass.hour,')
    ..writeln('      minute: superClass.minute,')
    ..writeln('      second: superClass.second,')
    ..writeln('      millisecond: superClass.millisecond,')
    ..writeln('      microsecond: superClass.microsecond,')
    ..writeln('      timeZoneOffset: superClass.timeZoneOffset,')
    ..writeln('      isUtc: superClass.isUtc,')
    ..writeln('      element: superClass.element,')
    ..writeln('    );')
    ..writeln('  }')
    ..writeln('}');
}

void _handlePrimitiveConstructor(
  StringBuffer buffer,
  String className,
  String superClassName,
  String fieldName,
) {
  buffer
    ..writeln(formatComment('[$className]'))
    ..writeln('class $className extends $superClassName')
    ..writeln('    implements $fieldName {')
    ..writeln(formatComment('Constructor for $className'))
    ..writeln('  $className(')
    ..writeln('    super.input,{')
    ..writeln('    super.id,')
    ..writeln('    super.element,')
    ..writeln('    super.extension_,')
    ..writeln('  });\n')
    ..writeln(formatComment('Factory constructor using [$superClassName]'))
    ..writeln('  factory $className.fromJson(Map<String, dynamic> json,) {')
    ..writeln('    final superClass = $superClassName.fromJson(json);')
    ..writeln('    return $className(')
    ..writeln(
      '      superClass.${superClassName.requiresToString ? "input" : "value"},',
    )
    ..writeln('      id: superClass.id,')
    ..writeln('      element: superClass.element,')
    ..writeln('      extension_: superClass.extension_,')
    ..writeln('    );')
    ..writeln('  }')
    ..writeln('}');
}

void _handleComplexConstructor(
  StringBuffer buffer,
  String className,
  String superClassName,
  String fieldName,
  Map<String, WritableClass> classes,
) {
  final superFields =
      _collectAllFields(superClassName.replaceFirst('Fhir', ''), classes);
  final addedFields = <String>{};

  buffer
    ..writeln(formatComment('[$className]'))
    ..writeln('class $className extends $superClassName')
    ..writeln('    implements $fieldName {')
    ..writeln(formatComment('Constructor for $className'))
    ..writeln('  $className({');

  for (final field in superFields) {
    if (addedFields.add(field.dartName)) {
      buffer.writeln(
        '    ${field.isRequired ? 'required ' : ''}super.${field.dartName},',
      );
    }
  }

  buffer
    ..writeln('  });\n')
    ..writeln(formatComment('Factory constructor using [$superClassName]'))
    ..writeln('  factory $className.fromJson(Map<String, dynamic> json,) {')
    ..writeln('    final superClass = $superClassName.fromJson(json);')
    ..writeln('    return $className(');

  addedFields.clear();
  for (final field in superFields) {
    if (addedFields.add(field.dartName)) {
      buffer.writeln('      ${field.dartName}: superClass.${field.dartName},');
    }
  }

  buffer.writeln('    );');
  buffer.writeln('  }');
  buffer.writeln('}');
}

List<Field> _collectAllFields(
  String superClassName,
  Map<String, WritableClass> classes,
) {
  final fields = <Field>[];

  String? currentClassName = superClassName;
  while (currentClassName != null && classes.containsKey(currentClassName)) {
    final currentClass = classes[currentClassName]!;
    fields.addAll(currentClass.fields);

    // Move to the superclass
    currentClassName = currentClass.extendsClause.replaceFirst('extends ', '');
  }

  return fields;
}

List<String> _getStructureDefinitionBundles() {
  return <String>[resourceProfilesPath, typeProfilesPath];
}

Map<String, WritableClass> _processBundle(
  String file,
  StringBuffer fieldMapBuffer,
  Generator generator,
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
        ),
      );
    }
  }
  return classes;
}

void _writeFhirFieldMap(StringBuffer fhirFieldMapBuffer) {
  // Add the opening lines for fhirFieldMap
  final finalBuffer = StringBuffer()
    ..writeln('''
// ignore_for_file: require_trailing_commas

/// FHIR Field
class FhirField {
  /// Constructor
  // ignore: avoid_positional_boolean_parameters
  const FhirField(this.isList, this.type);

  /// Whether the field is a list
  final bool isList;

  /// The type of the field
  final String type;
}

/// Field map for FHIR structures
final Map<String, Map<String, FhirField>> fhirFieldMap =
    <String, Map<String, FhirField>>{''')

    // Add the content from the buffer passed during processing
    ..writeln(fhirFieldMapBuffer.toString())

    // Close the map
    ..writeln('};');

  // Write the result to a file (e.g., fhir_field_map.dart)
  File('$codeDirectory/utils/fhir_field_map.dart')
      .writeAsStringSync(finalBuffer.toString());
}

Map<String, WritableClass> _generateFromSd(
  Map<String, dynamic> sd,
  StringBuffer fhirFieldMapBuffer,
  Generator generator,
) {
  final className = sd['name'] as String;
  if (!className.shouldGenerate) return {};

  final classes = _buildWritableClasses(sd, className, generator);

  final (buffer, polymorphicFields) =
      generateClassBuffer(classes, fhirFieldMapBuffer);

  writeToFile(buffer, className, generator);
  return classes;
}

Map<String, WritableClass> _buildWritableClasses(
  Map<String, dynamic> sd,
  String className,
  Generator generator,
) {
  final classes = <String, WritableClass>{};

  final elements =
      (sd['snapshot'] as Map<String, dynamic>)['element'] as List<dynamic>;

  final rootElement = elements.firstWhereOrNull(
    (dynamic element) => (element as Map<String, dynamic>)['path'] == className,
  ) as Map<String, dynamic>?;

  classes[className] = WritableClass(
    classPath: className,
    className: className,
    comment: rootElement?['definition'] as String? ?? '',
  );

  for (final dynamic elementDefinition in elements) {
    if ((elementDefinition['path'] as String?)?.startsWith('Patient') ??
        false) {
      print('PATH: ${elementDefinition["path"]}');
    }
    final element = elementDefinition as Map<String, dynamic>;
    String? enumName;

    // Handle ValueSets if binding is present
    if (element['binding'] != null &&
        (element['binding'] as Map<String, dynamic>)['valueSet'] != null) {
      final fullUrl =
          (element['binding'] as Map<String, dynamic>)['valueSet'] as String;
      final valueSetUrl = fullUrl.splitOffVersion;
      if (generator.codesAndVS.keys.contains(valueSetUrl)) {
        generator.valueSets.add(valueSetUrl);
        final newEnumName = getEnumNameFromValueSet(
          valueSetUrl,
          generator.codesAndVS[valueSetUrl]!,
          generator.nameMap,
        );
        if (!badValueSets.contains(newEnumName)) {
          enumName = newEnumName;
        }
      } else {
        // print('Error: $valueSetUrl');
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
        final contentReference =
            (elementDefinition['contentReference'] as String?)
                ?.replaceFirst('#', '');
        for (final key in classes.keys) {
          referenceFieldType =
              classes[key]!.fields.firstWhereOrNull((Field field) {
            return field.path.toLowerCase() == contentReference?.toLowerCase();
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
        var newTypeString = referenceFieldType.isPrimitiveType
            ? enumName ?? referenceFieldType
            : referenceFieldType;
        if (newTypeString == 'CodeSystemProperty' &&
            classPath == 'CodeSystem.concept') {
          newTypeString = 'CodeSystemProperty1';
        }

        if (newTypeString.toLowerCase().contains('define')) {
          print('DefinedType: $newTypeString');
          print(badValueSets.contains(newTypeString));
          print('1newTypeString: $newTypeString');
        }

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
          ),
        );
      }
    } else if (types.length != 1) {
      for (final dynamic type in types) {
        final actualType = (type as Map<String, dynamic>)['code'] as String;
        var newTypeString =
            actualType.isPrimitiveType ? enumName ?? actualType : actualType;
        if (newTypeString == 'CodeSystemProperty' &&
            classPath == 'CodeSystem.concept') {
          newTypeString = 'CodeSystemProperty1';
        }

        if (newTypeString.toLowerCase().contains('define')) {
          print('DefinedType: $newTypeString');
          print(badValueSets.contains(newTypeString));
          print('2newTypeString: $newTypeString');
        }
        if (classPath.toLowerCase().contains('activitydefinition')) {
          print('ActivityDefinition: $newTypeString');
        }
        final oldField = classes[classPath]!.fields.firstWhereOrNull(
              (Field field) => field.path == path,
            );
        if (oldField != null) {
          oldField.polymorphicTypes.add(newTypeString);
        } else {
          final splitNames = classPath.split('.');

          final localClassName = splitNames.length == 1
              ? splitNames.first.capitalize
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
          );
          newField.polymorphicTypes.add(newTypeString);
          classes[classPath]!.addField(newField);
        }
      }
    } else {
      var fieldType = (types.first as Map<String, dynamic>)['code'] as String;
      if ((className.isResource && fieldType == 'BackboneElement') ||
          ((className.isBackboneType ||
                  className.isDataType ||
                  className.isQuantity) &&
              fieldType == 'Element')) {
        fieldType = path.split('.').first + path.split('.').last.capitalize;
      }
      var newTypeString =
          fieldType.isPrimitiveType ? enumName ?? fieldType : fieldType;
      if (newTypeString == 'CodeSystemProperty' &&
          classPath == 'CodeSystem.concept') {
        newTypeString = 'CodeSystemProperty1';
      }

      if (newTypeString.toLowerCase().contains('define')) {
        print('DefinedType: $newTypeString');
        print(badValueSets.contains(newTypeString));
        print('3newTypeString: $newTypeString');
      }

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
        ),
      );
    }
  }

  return classes;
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
  while (classes.values.any((WritableClass c) => c.className == newClassName)) {
    // Increment class name with a number to avoid duplication
    newClassName = baseClassName + classCount.toString();
    classCount++;
  }

  // Create the new class for BackboneElement or Element
  classes[path] = WritableClass(
    className: newClassName == 'EvidenceVariable'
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

  final files = Directory(examplesPath)
      .listSync(recursive: true)
      .whereType<File>()
      .where(
        (File file) =>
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

  final ndfiles = Directory(ndJsonExamplesPath)
      .listSync(recursive: true)
      .whereType<File>()
      .where(
        (File file) =>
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
