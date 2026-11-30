// ignore_for_file: lines_longer_than_80_chars, missing_whitespace_between_adjacent_strings

import 'dart:io';

import 'package:fhir_generator/fhir_generator.dart';

(StringBuffer, List<Field>) generateClassBuffer(
  Map<String, WritableClass> classes,
  String fileName,
  StringBuffer fhirFieldMapBuffer,
  FhirVersionConfig config,
) {
  final fhirVersion = config.packageName;
  final buffer =
      StringBuffer()
        ..writeln("import 'dart:convert';")
        ..writeln("import 'package:$fhirVersion/$fhirVersion.dart';")
        ..writeln("import 'package:yaml/yaml.dart';\n")
        ..writeln("part '$fileName.g.dart';");

  final polymorphicFields = <Field>[];
  for (final writableClass in classes.values) {
    _writeClassHeader(buffer, writableClass, fhirFieldMapBuffer, config);
    polymorphicFields.addAll(_writeConstructor(buffer, writableClass, config));
    // _writeEmptyConstructor(buffer, writableClass);
    _writeFromJson(buffer, writableClass);
    _writeFromYamlFactory(buffer, writableClass);
    _writeFromJsonStringFactory(buffer, writableClass);
    _writeFields(buffer, writableClass, fhirFieldMapBuffer);
    _writeToJson(buffer, writableClass, fhirVersion);
    _writeClassFooter(buffer, writableClass);
  }

  return (buffer, polymorphicFields);
}

void _writeClassHeader(
  StringBuffer buffer,
  WritableClass writableClass,
  StringBuffer fhirFieldMapBuffer,
  FhirVersionConfig config,
) {
  final writableName = writableClass.dartName;

  final formattedComment = formatComment(writableClass.comment);
  buffer.writeln('/// [$writableName]\n$formattedComment');

  final extendsClause = writableClass.extendsClause(config);
  buffer.writeln('class $writableName $extendsClause {');

  // Add to the fhirFieldMapBuffer
  fhirFieldMapBuffer.writeln("'$writableName': <String, FhirField>{");

  // Also initialize the runtime map entry
  fhirFieldMap.putIfAbsent(writableName, () => <String, FhirField>{});
}

List<Field> _writeConstructor(
  StringBuffer buffer,
  WritableClass writableClass,
  FhirVersionConfig config,
) {
  final writableName = writableClass.dartName;

  // A constructor that takes the typed shortcuts of a choice element
  // (deceasedBoolean, deceasedDateTime, ...) checks that only one was given
  // and throws otherwise, so it cannot be const: Dart forbids throwing in a
  // const constructor. formats.html#choice (read 2026-11-29), verbatim: "the
  // authoring system must create a single element with a data type chosen
  // from among the list of permitted data types."
  final takesChoiceShortcuts = writableClass.fields.any(
    (f) => f.fhirName != writableName && f.isPolymorphic && !f.isRequired,
  );
  buffer
    ..writeln('/// Primary constructor for ')
    ..writeln('/// [$writableName]')
    ..writeln(
      '\n  ${takesChoiceShortcuts ? '' : 'const '}$writableName({',
    );

  final polymorphicFields = <Field>[];

  // Add regular fields and collect polymorphic fields
  for (final field in writableClass.fields) {
    if (field.fhirName != writableName) {
      final fieldName =
          field.isPolymorphic
              ? '${field.dartName.split('X').first}X'
              : field.dartName;

      if (field.isPolymorphic) {
        final fieldType = field.dartName.capitalize;
        if (field.isRequired) {
          buffer.writeln(
            '    required ${field.isSuper ? 'super.' : 'this.'}$fieldName,',
          );
        } else {
          // Don't use 'this.fieldName' for polymorphic fields since we'll handle them in initializer
          buffer.writeln(
            '${field.isSuper ? 'super.' : "$fieldType${field.isRequired ? '' : '?'} "}$fieldName,',
          );

          final baseFieldName = field.dartName.split('X').first;
          for (final type in field.polymorphicTypes) {
            final specificFieldName = '$baseFieldName${type.capitalize}';
            final dartType = type.fhirToDartTypes.capitalize;
            buffer.writeln('    $dartType? $specificFieldName,');
          }
        }
        polymorphicFields.add(field);
      } else {
        buffer.writeln(
          '    ${field.isRequired ? 'required ' : ''}'
          '${field.isSuper ? 'super' : 'this'}.$fieldName,',
        );
      }
    }
  }

  // Add FhirBase-specific fields
  buffer.writelnIf(
    condition:
        !writableClass.isDomainResource &&
        !writableClass.isCanonicalResource &&
        !writableClass.isMetadataResource &&
        !writableClass.isResource,
    content: '    super.disallowExtensions,',
  );

  // Close constructor with initialization logic
  if (polymorphicFields.isNotEmpty) {
    buffer.writeln('  }) ');
    var firstTime = true;

    // Add initialization logic for each polymorphic field
    for (var i = 0; i < polymorphicFields.length; i++) {
      final field = polymorphicFields[i];
      if (!field.isRequired) {
        if (firstTime) {
          buffer.write(' : ');
          firstTime = false;
        }
        final baseFieldName = field.dartName.split('X').first;
        final fieldName = '${baseFieldName}X';

        buffer.write(
          "        $fieldName = singleChoice<${field.dartName.capitalize}>("
          "'$writableName.$baseFieldName[x]', [$fieldName",
        );
        for (final type in field.polymorphicTypes) {
          buffer.write(', $baseFieldName${type.capitalize}');
        }
        buffer.write('])');

        // Add comma if not the last field, or if we need to call super
        if (i < polymorphicFields.length - 1 ||
            writableClass.isResource ||
            writableClass.isBackboneElement) {
          buffer.writeln(',');
        } else {
          buffer.writeln();
        }
      }
    }

    // Handle super constructor calls
    if (writableClass.isResource) {
      if (firstTime) {
        buffer.write(' : ');
      }
      buffer
        ..writeln('        super(')
        ..writeln(
          '          resourceType: ${config.version.toUpperCase()}ResourceType.$writableName,',
        )
        ..writeln('        );');
    } else if (writableClass.isBackboneElement) {
      if (firstTime) {
        buffer.write(' : ');
      }
      buffer.writeln('        super();');
    } else {
      buffer.writeln(';');
    }
  } else {
    // No polymorphic fields, use original logic
    if (writableClass.isResource) {
      buffer
        ..writeln('  }) : super(')
        ..writeln(
          '        resourceType: ${config.version.toUpperCase()}ResourceType.$writableName,',
        )
        ..writeln('      );\n');
    } else if (writableClass.isBackboneElement) {
      buffer
        ..writeln('  }) : super(')
        ..writeln('      );\n');
    } else {
      buffer.writeln('  });\n');
    }
  }

  if (polymorphicFields.isEmpty) {
    buffer.writeln();
  }

  return polymorphicFields;
}

void _writeFromJson(StringBuffer buffer, WritableClass writableClass) {
  final writableName = writableClass.dartName;

  buffer
    ..writeln(
      '/// Factory constructor that accepts [Map<String, dynamic>] as an argument',
    )
    ..writeln('factory $writableName.fromJson(')
    ..writeln('    Map<String, dynamic> json,) {')
    ..writeln('  return $writableName(');

  for (final field in writableClass.fields) {
    var fieldType = field.dartType;
    if (fieldType == 'ImplementationGuideResource' &&
        writableClass.dartName == 'ImplementationGuideManifest') {
      fieldType = 'ImplementationGuideResource1';
    }
    if (fieldType == 'ImplementationGuidePage' &&
        writableClass.dartName == 'ImplementationGuideManifest') {
      fieldType = 'ImplementationGuidePage1';
    }
    if (fieldType == 'ValueSetProperty' &&
        writableClass.dartName == 'ValueSetContains') {
      fieldType = 'ValueSetProperty1';
    }

    // Resolve field and JSON key names
    final fieldName =
        field.isPolymorphic
            ? '${field.dartName.split('X').first}X'
            : field.dartName;
    final jsonFieldName =
        fieldName.endsWith('_')
            ? fieldName.substring(0, fieldName.length - 1)
            : fieldName;

    if (field.isPolymorphic) {
      _writePolymorphicField(buffer, field, fieldName);
    } else if (field.isPrimitiveType || field.isEnum) {
      _writePrimitiveField(
        buffer,
        field,
        fieldType,
        fieldName,
        jsonFieldName,
        writableClass.isCanonicalResource,
        writableClass.isMetadataResource,
        writableClass.dartName,
      );
    } else if (field.isList) {
      _writeListField(buffer, field, fieldType, fieldName, jsonFieldName);
    } else {
      _writeComplexField(buffer, field, fieldType, fieldName, jsonFieldName);
    }
  }

  buffer
    ..writeln('  );')
    ..writeln('}');
}

void _writePrimitiveField(
  StringBuffer buffer,
  Field field,
  String fieldTypeIn,
  String fieldName,
  String jsonFieldName,
  bool isCanonicalResource,
  bool isMetadataResource,
  String className,
) {
  var fieldType = fieldTypeIn;
  final fieldNames = ['url', 'description', 'date'];
  final required =
      field.isRequired ||
              !(fieldNames.contains(field.dartName) &&
                  (isCanonicalResource || isMetadataResource))
          ? '!'
          : '';
  if (fieldName == 'usage' && className == 'NamingSystem') {
    fieldType = 'FhirMarkdown';
  }
  if (field.isList) {
    buffer.writeln(
      '    $fieldName: JsonParser.parsePrimitiveList<$fieldType>('
      "json, '$jsonFieldName', "
      '$fieldType.fromJson,'
      ')$required,',
    );
  } else {
    buffer.writeln(
      '    $fieldName: JsonParser.parsePrimitive<$fieldType>('
      "json, '$jsonFieldName', "
      '$fieldType.fromJson,'
      ')$required,',
    );
  }
}

void _writeListField(
  StringBuffer buffer,
  Field field,
  String fieldType,
  String fieldName,
  String jsonFieldName,
) {
  buffer.writeln(
    "$fieldName: (json['$jsonFieldName'] as List<dynamic>"
    "${!field.isRequired ? '?)?' : ')'}"
    '.map<$fieldType>((v) => $fieldType.fromJson('
    '{...v as Map<String, dynamic>},),'
    ').toList(),',
  );
}

void _writePolymorphicField(
  StringBuffer buffer,
  Field field,
  String fieldName,
) {
  buffer
    ..writeln(
      '    $fieldName: JsonParser.parsePolymorphic<${field.dartName.capitalize}>(',
    )
    ..writeln('      json, {');

  for (final type in field.polymorphicTypes) {
    final className = type.capitalize.fhirToDartTypes;
    final jsonKey = '${fieldName.split('X').first}${type.capitalize}';
    buffer.writeln(
      "        '$jsonKey': $className.fromJson,",
    );
  }

  buffer.writeln('      },)${field.isRequired ? "!" : ""},');
}

void _writeComplexField(
  StringBuffer buffer,
  Field field,
  String fieldType,
  String fieldName,
  String jsonFieldName,
) {
  buffer.writeln(
    '    $fieldName: JsonParser.parseObject<$fieldType>('
    "json, '$jsonFieldName', "
    '$fieldType.fromJson,'
    ")${field.isRequired ? '!' : ''},",
  );
}

void _writeFromYamlFactory(StringBuffer buffer, WritableClass writableClass) {
  final writableName = writableClass.dartName;

  buffer.writeln('''
  /// Deserialize [$writableName] 
  /// from a [String] or [YamlMap] object
  factory $writableName.fromYaml(dynamic yaml,) {
    if (yaml is String) {
      return $writableName.fromJson(
        yamlToJson(yaml),
      );
    } else if (yaml is YamlMap) {
      return $writableName.fromJson(
        yamlMapToJson(yaml),
      );
    } else {
      throw ArgumentError(
        '$writableName ''cannot be constructed from the provided input. '
        'It must be a YAML string or YAML map.',
      );
    }
  }
  ''');
}

void _writeFromJsonStringFactory(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final writableName = writableClass.dartName;

  buffer.writeln('''
  /// Factory constructor for 
  /// [$writableName] 
  /// that takes in a [String]
  /// Convenience method to avoid the json Encoding/Decoding normally required
  /// to get data from a [String]
  factory $writableName.fromJsonString(String source,) {
    final dynamic json = fhirJsonDecode(source);
    if (json is Map<String, dynamic>) {
      return $writableName.fromJson(json);
    } else {
      throw FormatException('FormatException: You passed \$json '
          'This does not properly decode to a Map<String, dynamic>.');
    }
  }
  ''');
}

void _writeFields(
  StringBuffer buffer,
  WritableClass writableClass,
  StringBuffer fhirFieldMapBuffer,
) {
  final writableName = writableClass.className;

  // Close constructor
  if (writableClass.isResource) {
    buffer
      ..writeln('@override')
      ..writeln("String get fhirType => '$writableName';\n");
  } else if (writableName == 'Quantity') {
    buffer
      ..writeln('@override')
      ..writeln("String get fhirType => 'Quantity';\n");
  } else {
    buffer
      ..writeln('@override')
      ..writeln("String get fhirType => '$writableName';\n");
  }

  for (final field in writableClass.fields) {
    // Add field details to fhirFieldMapBuffer
    final isList = field.isList;
    final fieldType = field.isEnum ? 'FhirCodeEnum' : field.dartType;
    final fieldName =
        field.isPolymorphic
            ? '${field.dartName.split('X').first}X'
            : field.dartName;
    // Get or create the runtime map entry for this class
    final runtimeFields = fhirFieldMap.putIfAbsent(
      writableName,
      () => <String, FhirField>{},
    );

    if (!field.isPolymorphic) {
      fhirFieldMapBuffer.writeln(
        "'${field.fhirName}': const FhirField($isList, '$fieldType'),",
      );
      runtimeFields[field.fhirName] = FhirField(isList, fieldType);
    } else {
      fhirFieldMapBuffer.writeln(
        "'${field.dartName.split('X').first}': const FhirField($isList, 'X'),",
      );
      runtimeFields[field.dartName.split('X').first] = FhirField(isList, 'X');
      for (final type in field.polymorphicTypes) {
        fhirFieldMapBuffer.writeln(
          "'${field.dartName.split('X').first}${type.capitalize}': const FhirField($isList, '${type.capitalize}'),",
        );
        runtimeFields['${field.dartName.split('X').first}${type.capitalize}'] =
            FhirField(isList, type.capitalize);
      }
    }

    // Handle fields that are not super fields - UNCHANGED FROM ORIGINAL
    if (!field.isSuper) {
      var thisType =
          field.isPolymorphic ? field.dartName.capitalize : field.dartType;

      if (thisType == 'ImplementationGuideResource' &&
          writableClass.dartName == 'ImplementationGuideManifest') {
        thisType = 'ImplementationGuideResource1';
      }
      if (thisType == 'ImplementationGuidePage' &&
          writableClass.dartName == 'ImplementationGuideManifest') {
        thisType = 'ImplementationGuidePage1';
      }
      if (fieldType == 'ValueSetProperty' &&
          writableClass.dartName == 'ValueSetContains') {
        thisType = 'ValueSetProperty1';
      }

      final fieldDeclaration =
          field.isList
              ? 'List<$thisType>${field.isRequired ? '' : '?'}'
              : '$thisType${field.isRequired ? '' : '?'}';

      // Format field comment
      final formattedComment = formatComment(field.comment);

      buffer
        ..writeln('/// [$fieldName] \n$formattedComment')
        ..writeln('  final $fieldDeclaration $fieldName;');
    }

    // Generate polymorphic getters - UNCHANGED FROM ORIGINAL
    if (field.isPolymorphic) {
      for (final type in field.polymorphicTypes) {
        final getterName =
            '${field.dartName.split('X').first}${type.capitalize}';
        buffer
          ..writeln(
            '/// Getter for [$getterName] as a ${type.fhirToDartTypes.capitalize}'
            '',
          )
          ..writeln('${type.fhirToDartTypes.capitalize}? get $getterName => ')
          ..write("$fieldName${field.isRequired ? '' : '?'}")
          ..write('.isAs<${type.fhirToDartTypes.capitalize}>();');
      }
    }
  }

  // Close the class definition in fhirFieldMapBuffer
  fhirFieldMapBuffer.writeln('},');
}

void _writeToJson(
  StringBuffer buffer,
  WritableClass writableClass,
  String version,
) {
  stdout.writeln('Version: $version');
  buffer
    ..writeln('@override')
    ..writeln('Map<String, dynamic> toJson() {')
    ..writeln('  final json = <String, dynamic>{};')
    // Helper to check for non-empty
    ..writeln('  bool isNonEmpty(dynamic val) {')
    ..writeln('    if (val == null) return false;')
    ..writeln('    if (val is List && val.isEmpty) return false;')
    ..writeln('    if (val is Map && val.isEmpty) return false;')
    ..writeln('    return true;')
    ..writeln('  }')
    ..writeln('  void addField(String key, dynamic field) {')
    ..writeln('    if (field == null) return;')
    ..writeln('    if (!(field is FhirBase? || field is List<FhirBase>?)) {')
    ..writeln("      throw ArgumentError('\"field\" must be a FhirBase type');")
    ..writeln('    }')
    ..writeln('    if (field is PrimitiveType) {')
    ..writeln('      final fieldMap = field.toJson();')
    ..writeln("      final val = fieldMap['value'];")
    ..writeln("      final ext = fieldMap['_value'];")
    ..writeln('      final hasVal = isNonEmpty(val);')
    ..writeln('      final hasExt = isNonEmpty(ext);')
    ..writeln('      if (hasVal) json[key] = val;')
    ..writeln(r"      if (hasExt) json['_$key'] = ext;")
    ..writeln('    } else if (field is List<FhirBase>) {')
    ..writeln('      if (field.isEmpty) return;')
    ..writeln('      final isPrimitive = field.first is PrimitiveType;')
    ..writeln('      final tempList = <dynamic>[];')
    ..writeln('      final tempExtensions = <dynamic>[];')
    ..writeln('      for (final e in field) {')
    ..writeln('        final itemMap = e.toJson();')
    ..writeln('        if (!isNonEmpty(itemMap)) {')
    ..writeln('          continue;')
    ..writeln('        }')
    ..writeln('        if (isPrimitive) {')
    ..writeln("          final v = itemMap['value'];")
    ..writeln("          final x = itemMap['_value'];")
    ..writeln('          tempList.add(v);')
    ..writeln('          tempExtensions.add(x);')
    ..writeln('        } else {')
    ..writeln('          tempList.add(itemMap);')
    ..writeln('        }')
    ..writeln('      }')
    ..writeln('      if (tempList.isEmpty) return;')
    ..writeln('      if (isPrimitive) {')
    ..writelnIf(
      condition: ['r5', 'r6', 'fhir_r5', 'fhir_r6'].contains(version),
      content: '        final hasAnyValues = tempList.any((v) => v != null);',
    )
    ..writelnIf(
      condition: ['r5', 'r6', 'fhir_r5', 'fhir_r6'].contains(version),
      content: '        if (hasAnyValues) {',
    )
    ..writeln('        json[key] = tempList;')
    ..writelnIf(
      condition: ['r5', 'r6', 'fhir_r5', 'fhir_r6'].contains(version),
      content: '        }',
    )
    ..writeln('        final anyExt = tempExtensions.any(isNonEmpty);')
    ..writeln('        if (anyExt) {')
    ..writeln(r"          json['_$key'] = tempExtensions;")
    ..writeln('        }')
    ..writeln('      } else {')
    ..writeln('        json[key] = tempList;')
    ..writeln('      }')
    ..writeln('    } else if (field is FhirBase) {')
    ..writeln('      final subMap = field.toJson();')
    ..writeln('      if (isNonEmpty(subMap)) {')
    ..writeln('        json[key] = subMap;')
    ..writeln('      }')
    ..writeln('    }')
    ..writeln('  }');

  // Add resourceType if the class represents a FHIR resource
  if (writableClass.isResource) {
    buffer.writeln("  json['resourceType'] = resourceType.toJson();");
  }

  // Process each field in the class
  for (final field in writableClass.fields) {
    final fieldName =
        field.isPolymorphic
            ? '${field.dartName.split('X').first}X'
            : field.dartName;
    final jsonFieldName =
        fieldName.endsWith('_')
            ? fieldName.substring(0, fieldName.length - 1)
            : fieldName;

    if (field.isPolymorphic) {
      if (field.isRequired) {
        buffer.writeln('''
          final ${fieldName}FhirType = $fieldName.fhirType;
          addField('${jsonFieldName.split('X').first}\${${fieldName}FhirType.capitalize()}', $fieldName,);
        ''');
      } else {
        buffer.writeln('''
          if ($fieldName != null) {
            final fhirType = $fieldName!.fhirType;
            addField('${jsonFieldName.split('X').first}\${fhirType.capitalize()}', $fieldName,);
          }
        ''');
      }
    } else {
      buffer.writeln("addField('$jsonFieldName', $fieldName,);");
    }
  }

  buffer
    ..writeln('  return json;')
    ..writeln('}');
}

void _writeClassFooter(StringBuffer buffer, WritableClass writableClass) {
  final writableName = writableClass.dartName;

  _writeChildren(buffer, writableClass);
  _writeGetChildrenByName(buffer, writableClass);
  _writeGetChildByName(buffer, writableClass);
  // _writeSetChildByName(buffer, writableClass);
  // _writeTypeByElement(buffer, writableClass);
  // _writeCreateProperty(buffer, writableClass);
  // _writeClearFunction(buffer, writableClass);

  buffer
    ..writeln('@override')
    ..writeln('$writableName clone() => copyWith();');

  _writeCopyFunction(buffer, writableClass);
  _writeEqualsDeep(buffer, writableClass);

  buffer.writeln('}\n');
}

void _writeCopyFunction(StringBuffer buffer, WritableClass writableClass) {
  final writableName = writableClass.dartName;
  buffer
    ..writeln('/// Copy function for [$writableName]')
    ..writeln(
      '/// Returns a copy of the current instance with the provided fields modified.',
    )
    ..writeln(
      '/// If a field is not provided, it will retain its original value.',
    )
    ..writeln(
      '/// If a null is provided, this will clearn the field, unless the ',
    )
    ..writeln(
      '/// field is required, in which case it will keep its current value.',
    )
    ..writeln('@override')
    ..writeln(' \$${writableName}CopyWith<$writableName> get copyWith =>')
    ..writeln(
      '     _\$${writableName}CopyWithImpl<$writableName>(this, (value) => value,);',
    );
}

// void _writeCopyFunction(StringBuffer buffer, WritableClass writableClass) {
//   final writableName = writableClass.dartName;

//   // First, write the private _copyWith method with sentinel values
//   buffer
//     ..writeln('  $writableName _copyWith<T>({')
//     ..writeln('    required T Function(T) then,');

//   // Add each field as an optional parameter with sentinel, but only for non-required fields
//   for (final field in writableClass.fields) {
//     final fieldName = field.isPolymorphic
//         ? '${field.dartName.split('X').first}X'
//         : field.dartName;

//     buffer.writeln('    Object? $fieldName = fhirSentinel,');
//   }

//   buffer.writeln('    Object? disallowExtensions = fhirSentinel,');

//   // Add FhirBase-specific fields with sentinel
//   buffer.writeln('  }) {');

//   // Return with the then function
//   buffer
//     ..writeln('    return then(')
//     ..writeln('      $writableName(');

//   // Assign each field in the constructor, respecting sentinel for optional fields
//   for (final field in writableClass.fields) {
//     final fieldName = field.isPolymorphic
//         ? '${field.dartName.split('X').first}X'
//         : field.dartName;
//     var fieldType =
//         field.isPolymorphic ? field.dartName.capitalize : field.dartType;

//     if (fieldType == 'ImplementationGuideResource' &&
//         writableClass.dartName == 'ImplementationGuideManifest') {
//       fieldType = 'ImplementationGuideResource1';
//     }
//     if (fieldType == 'ImplementationGuidePage' &&
//         writableClass.dartName == 'ImplementationGuideManifest') {
//       fieldType = 'ImplementationGuidePage1';
//     }

//     if (!writableClass.isResource &&
//         !writableClass.isBackboneElement &&
//         field.dartName == 'element') {
//       // Special handling for element field
//       buffer
//         ..writeln('        element: identical($fieldName, fhirSentinel)')
//         ..writeln('            ? this.element?.copyWith(');
//     } else {
//       if (field.isRequired) {
//         final immediateType =
//             field.isList ? 'List<$fieldType>' : '$fieldType';
//         // Required fields - just pass through directly
//         if (field.isList) {
//           buffer.writeln(
//               '        $fieldName: $fieldName as $immediateType? ?? this.$fieldName,');
//         } else {
//           buffer.writeln(
//               '        $fieldName: $fieldName as $immediateType? ?? this.$fieldName,');
//         }
//       } else {
//         // Optional fields - use sentinel pattern
//         if (field.isList) {
//           if (field.dartType == 'Resource') {
//             buffer.writeln(
//                 '        $fieldName: identical($fieldName, fhirSentinel) ? this.$fieldName : $fieldName as List<$fieldType>?,');
//           } else {
//             buffer
//               ..writeln(
//                   '        $fieldName: identical($fieldName, fhirSentinel)')
//               ..writeln('            ? this.$fieldName')
//               ..writeln(
//                   '            : ($fieldName as List<$fieldType>?)?.map((e) => e,).toList()')
//               ..writeln(
//                   '              ${field.isPolymorphic ? "as List<${field.dartName.capitalize}>?" : ""},');
//           }
//         } else {
//           if (field.dartType == 'Resource') {
//             buffer.writeln(
//                 '        $fieldName: identical($fieldName, fhirSentinel) ? this.$fieldName : $fieldName as $fieldType?,');
//           } else {
//             buffer
//               ..writeln(
//                   '        $fieldName: identical($fieldName, fhirSentinel)')
//               ..writeln('            ? this.$fieldName')
//               ..writeln('            : $fieldName as $fieldType?,');
//           }
//         }
//       }
//     }
//   }

//   if (!writableClass.isResource) {
//     buffer.writeln(
//         '        disallowExtensions: identical(disallowExtensions, fhirSentinel) ? this.disallowExtensions : disallowExtensions as bool?,');
//   }

//   // Close private method
//   buffer
//     ..writeln('      ) as T,')
//     ..writeln('    ) as $writableName;')
//     ..writeln('  }');

//   // Now write the public copyWith method that calls the private one
//   buffer
//     ..writeln('@override')
//     ..writeln('$writableName copyWith({');

//   // Add each field as an optional parameter
//   for (final field in writableClass.fields) {
//     final fieldName = field.isPolymorphic
//         ? '${field.dartName.split('X').first}X'
//         : field.dartName;
//     var fieldType =
//         field.isPolymorphic ? field.dartName.capitalize : field.dartType;

//     if (fieldType == 'ImplementationGuideResource' &&
//         writableClass.dartName == 'ImplementationGuideManifest') {
//       fieldType = 'ImplementationGuideResource1';
//     }
//     if (fieldType == 'ImplementationGuidePage' &&
//         writableClass.dartName == 'ImplementationGuideManifest') {
//       fieldType = 'ImplementationGuidePage1';
//     }

//     // Skip required fields in the public interface if they can't be null
//     final fieldDeclaration = field.isList ? 'List<$fieldType>?' : '$fieldType?';
//     buffer.writeln('    $fieldDeclaration $fieldName,');
//   }

//   buffer.writeln('   bool? disallowExtensions,');

//   // Add FhirBase-specific fields
//   buffer..writeln('  }) {');

//   // Call the private method with the parameters
//   buffer
//     ..writeln('    return _copyWith<$writableName>(')
//     ..writeln('      then: (value) => value,');

//   // Pass each non-required field to the private method
//   for (final field in writableClass.fields) {
//     final fieldName = field.isPolymorphic
//         ? '${field.dartName.split('X').first}X'
//         : field.dartName;

//     buffer.writeln('      $fieldName: $fieldName,');
//   }

//   buffer.writeln('      disallowExtensions: disallowExtensions,');

//   // Pass the remaining parameters
//   buffer
//     ..writeln('    );')
//     ..writeln('  }');
// }

void _writeEqualsDeep(StringBuffer buffer, WritableClass writableClass) {
  final writableName = writableClass.dartName;

  buffer
    ..writeln('/// Performs a deep comparison between two instances.')
    ..writeln('@override')
    ..writeln('bool equalsDeep(FhirBase? o) {')
    ..writeln('  if (o is! $writableName){ return false;}')
    ..writeln('  if (identical(this, o)) return true;')
    ..writeln('  if (runtimeType != o.runtimeType) return false;');

  // Compare all fields
  for (final field in writableClass.fields) {
    final fieldName =
        field.isPolymorphic
            ? '${field.dartName.split('X').first}X'
            : field.dartName;

    if (field.isList) {
      buffer.writeln(
        '  if (!FhirBase.listEquals<${field.dartType}>($fieldName, o.$fieldName,)) {return false;}',
      );
    } else if (field.isPolymorphic) {
      buffer.writeln(
        '  if (!FhirBase.equalsDeepWithNull($fieldName,o.$fieldName,)) {return false;}',
      );
    } else {
      buffer.writeln(
        '  if (!FhirBase.equalsDeepWithNull($fieldName,o.$fieldName,)) {return false;}',
      );
    }
  }

  buffer
    ..writeln('  return true;')
    ..writeln('}');
}

void _writeChildren(StringBuffer buffer, WritableClass writableClass) {
  buffer
    ..writeln('/// Lists the JSON keys for the object.')
    ..writeln('@override')
    ..writeln('List<String> listChildrenNames() {')
    ..writeln('  return [');
  for (final field in writableClass.fields) {
    buffer.writeln(
      field.isPolymorphic
          ? "    '${field.dartName.split('X').first}X',"
          : "    '${field.fhirName}',",
    );
  }
  buffer
    ..writeln('  ];')
    ..writeln('}');
}

void _writeGetChildrenByName(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  buffer
    ..writeln(
      '/// Retrieves all matching child fields by name. \n///Optionally validates the name.',
    )
    ..writeln('@override')
    ..writeln(
      'List<FhirBase> getChildrenByName(String fieldName, [bool checkValid = false,]) {',
    )
    ..writeln('  final fields = <FhirBase>[];')
    ..writeln('  switch (fieldName) {');

  for (final field in writableClass.fields) {
    if (field.isPolymorphic) {
      final fieldName = field.dartName.split('X').first;

      // Handle the base field name case
      buffer.writeln("    case '$fieldName':");
      if (field.isRequired) {
        buffer.writeln('        fields.add(${fieldName}X);');
      } else {
        buffer
          ..writeln('        if (${fieldName}X != null) {')
          ..writeln('          fields.add(${fieldName}X!);')
          ..writeln('        }');
      }

      // Handle the fieldNameX case
      buffer.writeln("    case '${fieldName}X':");
      if (field.isRequired) {
        buffer.writeln('        fields.add(${fieldName}X);');
      } else {
        buffer
          ..writeln('        if (${fieldName}X != null) {')
          ..writeln('          fields.add(${fieldName}X!);')
          ..writeln('        }');
      }

      // Handle specific polymorphic type cases
      for (final type in field.polymorphicTypes) {
        buffer.writeln("    case '$fieldName${type.capitalize}':");
        if (field.isRequired) {
          buffer
            ..writeln(
              '      if (${fieldName}X is ${type.fhirToDartTypes.capitalize}) {',
            )
            ..writeln('        fields.add(${fieldName}X);')
            ..writeln('      }');
        } else {
          buffer
            ..writeln(
              '      if (${fieldName}X is ${type.fhirToDartTypes.capitalize}) {',
            )
            ..writeln('        fields.add(${fieldName}X!);')
            ..writeln('      }');
        }
      }
    } else {
      final fieldNames = ['status', 'url', 'description', 'date'];
      buffer.writeln("    case '${field.fhirName}':");
      if (field.isList) {
        buffer
          ..writelnIf(
            condition:
                !field.isRequired ||
                ((writableClass.isCanonicalResource ||
                        writableClass.isMetadataResource) &&
                    fieldNames.contains(field.dartName)),
            content: '      if (${field.dartName} != null) {',
          )
          ..writeln(
            '        fields.addAll(${field.dartName}'
            '${field.isRequired && !((writableClass.isCanonicalResource || writableClass.isMetadataResource) && fieldNames.contains(field.dartName)) ? "" : "!"});',
          )
          ..writelnIf(
            condition:
                !field.isRequired ||
                ((writableClass.isCanonicalResource ||
                        writableClass.isMetadataResource) &&
                    fieldNames.contains(field.dartName)),
            content: '      }',
          );
      } else {
        buffer
          ..writelnIf(
            condition:
                !field.isRequired ||
                ((writableClass.isCanonicalResource ||
                        writableClass.isMetadataResource) &&
                    fieldNames.contains(field.dartName)),
            content: '      if (${field.dartName} != null) {',
          )
          ..writeln(
            '        fields.add(${field.dartName}'
            '${field.isRequired && !((writableClass.isCanonicalResource || writableClass.isMetadataResource) && fieldNames.contains(field.dartName)) ? "" : "!"});',
          )
          ..writelnIf(
            condition:
                !field.isRequired ||
                ((writableClass.isCanonicalResource ||
                        writableClass.isMetadataResource) &&
                    fieldNames.contains(field.dartName)),
            content: '      }',
          );
      }
    }
  }

  buffer
    ..writeln('    default:')
    ..writeln('      if (checkValid) {')
    ..writeln(r"        throw ArgumentError('Invalid name: $fieldName');")
    ..writeln('      }')
    ..writeln('  }')
    ..writeln('  return fields;')
    ..writeln('}');
}

void _writeGetChildByName(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  buffer
    ..writeln('/// Retrieves a single field value by its name.')
    ..writeln('@override')
    ..writeln('FhirBase? getChildByName(String name) {')
    ..writeln('  final values = getChildrenByName(name);')
    ..writeln('  if (values.length > 1) {')
    ..writeln(r"    throw StateError('Too many values for $name found');")
    ..writeln('  }')
    ..writeln('  return values.isNotEmpty ? values.first : null;')
    ..writeln('}');
}

extension StringBufferX on StringBuffer {
  void writelnIf({required bool condition, required String content}) {
    if (condition) {
      writeln(content);
    }
  }
}
