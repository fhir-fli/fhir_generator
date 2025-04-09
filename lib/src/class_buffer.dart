// ignore_for_file: lines_longer_than_80_chars, missing_whitespace_between_adjacent_strings

import 'package:fhir_generator/fhir_generator.dart';

(StringBuffer, List<Field>) generateClassBuffer(
  Map<String, WritableClass> classes,
  String fileName,
  StringBuffer fhirFieldMapBuffer,
  FhirVersionConfig config,
) {
  final fhirVersion = config.packageName;
  final buffer = StringBuffer()
    ..writeln("import 'dart:convert';")
    ..writeln("import 'package:$fhirVersion/$fhirVersion.dart';")
    ..writeln("import 'package:yaml/yaml.dart';\n");

    buffer.writeln("part '$fileName.g.dart';");

  final polymorphicFields = <Field>[];
  for (final writableClass in classes.values) {
    _writeClassHeader(buffer, writableClass, fhirFieldMapBuffer);
    polymorphicFields.addAll(_writeConstructor(buffer, writableClass));
    // _writeEmptyConstructor(buffer, writableClass);
    _writeFromJson(buffer, writableClass);
    _writeFromYamlFactory(buffer, writableClass);
    _writeFromJsonStringFactory(buffer, writableClass);
    _writeFields(buffer, writableClass, fhirFieldMapBuffer);
    _writeToJson(buffer, writableClass);
    _writeClassFooter(buffer, writableClass);
  }

  return (buffer, polymorphicFields);
}

void _writeClassHeader(
  StringBuffer buffer,
  WritableClass writableClass,
  StringBuffer fhirFieldMapBuffer,
) {
  final writableName = writableClass.dartName;

  final formattedComment = formatComment(writableClass.comment);
  buffer.writeln('/// [$writableName]\n$formattedComment');

  final extendsClause = writableClass.extendsClause;
  buffer.writeln('class $writableName $extendsClause {');

  // Add to the fhirFieldMapBuffer
  fhirFieldMapBuffer.writeln("'$writableName': <String, FhirField>{");
}

List<Field> _writeConstructor(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final writableName = writableClass.dartName;

  buffer
    ..writeln('/// Primary constructor for ')
    ..writeln('/// [$writableName]')
    ..writeln('\n  const $writableName({');

  final polymorphicFields = <Field>[];
  for (final field in writableClass.fields) {
    if (field.fhirName != writableName) {
      final fieldName = field.isPolymorphic
          ? '${field.dartName.split('X').first}X'
          : field.dartName;
      buffer.writeln('    ${field.isRequired ? 'required ' : ''}'
          '${field.isSuper ? 'super' : 'this'}.$fieldName,');
    }
    if (field.isPolymorphic) {
      polymorphicFields.add(field);
    }
  }

  // Add FhirBase-specific fields
  buffer
    ..writelnIf(
      condition: !writableClass.isDomainResource &&
          !writableClass.isCanonicalResource &&
          !writableClass.isResource,
      content: '    super.disallowExtensions,',
    );

  // Close constructor
  if (writableClass.isResource) {
    buffer
      ..writeln('  }) : super(')
      ..writeln(
        '        resourceType: R4ResourceType.$writableName,',
      )
      ..writeln('      );\n');
  } else if (writableClass.isBackboneElement) {
    buffer
      ..writeln('  }) : super(')
      ..writeln('      );\n');
  } else {
    buffer.writeln('  });\n');
  }

  return polymorphicFields;
}

void _writeEmptyConstructor(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final className = writableClass.dartName;

  buffer
    ..writeln('/// An empty constructor for partial usage.')
    ..writeln('/// All required fields are assigned placeholder values, so')
    ..writeln('/// you can instantiate and fill them in later if desired.');

  final requiredBuffer = StringBuffer();
  // For each field, if it's required, assign some placeholder value
  for (final field in writableClass.fields) {
    if (field.isRequired) {
      // Figure out an appropriate placeholder
      final placeholderValue = _placeholderForField(field, writableClass);
      final paramName = field.isPolymorphic
          ? '${field.dartName.split('X').first}X'
          : field.dartName;

      requiredBuffer.writeln('  $paramName: $placeholderValue,');
    }
  }

  if (requiredBuffer.isEmpty) {
    buffer.writeln('factory $className.empty() => const $className();\n');
  } else {
    buffer..writeln('factory $className.empty() => const $className(');
    buffer.write(requiredBuffer.toString());
    buffer.writeln(');\n');
  }
}

String _placeholderForField(Field field, WritableClass writableClass) {
  // 1) If it's a list, return an empty list
  if (field.isList) {
    // e.g. List<SomeType>.
    // We'll remove any '?' from the type in case generator uses "SomeType?"
    final rawType = field.dartType.replaceAll('?', '');
    if (writableClass.dartName == 'ImplementationGuideManifest' &&
        rawType == 'ImplementationGuideResource') {
      return '<ImplementationGuideResource1>[]';
    }
    return '<$rawType>[]';
  }

  // 2) If it's an enum, pick the first enumerated value
  if (field.isEnum) {
    // e.g. MyEnum.values.first
    return '${field.dartType}.values.first';
  }

  // 3) If it's a known FHIR primitive like `FhirString` or `FhirUri`:
  //    provide some minimal initializer, e.g. FhirString(''), FhirUri(''), etc.
  //    If it's just `String`, you might do "''".
  if (field.isPrimitiveType) {
    // If it's `String`, just return "''"
    if (field.dartType == 'String') {
      return "''";
    }
    // For other FHIR primitives like FhirDateTime, FhirUri, Code, etc.
    // pick a minimal default
    return '${field.dartType}.empty()';
  }

  // 4) If it’s a complex type (e.g. CodeableConcept, Patient, Period, etc.)
  //    you might call that type’s `.empty()` constructor *if it exists*
  //    or just instantiate it with minimal constructor.
  //    But you only can do this if you also generate `.empty()` for *every* class.
  //    Otherwise, provide something minimal.
  //
  //    For instance:
  return '${field.dartType}.empty()';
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

    // Resolve field and JSON key names
    final fieldName = field.isPolymorphic
        ? '${field.dartName.split('X').first}X'
        : field.dartName;
    final jsonFieldName = fieldName.endsWith('_')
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
  String fieldType,
  String fieldName,
  String jsonFieldName,
  bool isCanonicalResource,
) {
  final fieldNames = ['status', 'url', 'description', 'date'];
  final required = field.isRequired &&
          !(fieldNames.contains(field.dartName) && isCanonicalResource)
      ? '!'
      : '';
  if (field.isList) {
    buffer.writeln(
      '    $fieldName: JsonParser.parsePrimitiveList<$fieldType>('
      "json, '$jsonFieldName', "
      '$fieldType.fromJson,'
      ")$required,",
    );
  } else {
    buffer.writeln(
      '    $fieldName: JsonParser.parsePrimitive<$fieldType>('
      "json, '$jsonFieldName', "
      '$fieldType.fromJson,'
      ")$required,",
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
  buffer.writeln("$fieldName: (json['$jsonFieldName'] as List<dynamic>"
      "${!field.isRequired ? '?)?' : ')'}"
      '.map<$fieldType>((v) => $fieldType.fromJson('
      '{...v as Map<String, dynamic>},),'
      ').toList(),');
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
    final dynamic json = jsonDecode(source);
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
    final fieldName = field.isPolymorphic
        ? '${field.dartName.split('X').first}X'
        : field.dartName;
    if (!field.isPolymorphic) {
      fhirFieldMapBuffer.writeln(
        "'${field.fhirName}': const FhirField($isList, '$fieldType'),",
      );
    } else {
      fhirFieldMapBuffer.writeln(
        "'${field.dartName.split('X').first}': const FhirField($isList, 'X'),",
      );
      for (final type in field.polymorphicTypes) {
        fhirFieldMapBuffer.writeln(
          "'${field.dartName.split('X').first}${type.capitalize}': const FhirField($isList, '${type.capitalize}'),",
        );
      }
    }

    // Handle fields that are not super fields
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

      final fieldDeclaration = field.isList
          ? 'List<$thisType>${field.isRequired ? '' : '?'}'
          : '$thisType${field.isRequired ? '' : '?'}';

      // Format field comment
      final formattedComment = formatComment(field.comment);

      buffer
        ..writeln('/// [$fieldName] \n$formattedComment')
        ..writeln('  final $fieldDeclaration $fieldName;');
    }

    // Generate polymorphic getters
    if (field.isPolymorphic) {
      for (final type in field.polymorphicTypes) {
        final getterName =
            '${field.dartName.split('X').first}${type.capitalize}';
        buffer
          ..writeln(
              '/// Getter for [$getterName] as a ${type.fhirToDartTypes.capitalize}'
              '')
          ..writeln('${type.fhirToDartTypes.capitalize}? get $getterName => ')
          ..write("$fieldName${field.isRequired ? '' : '?'}")
          ..write('.isAs<${type.fhirToDartTypes.capitalize}>();');
      }
    }
  }

  // Close the class definition in fhirFieldMapBuffer
  fhirFieldMapBuffer.writeln('},');
}

void _writeToJson(StringBuffer buffer, WritableClass writableClass) {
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
    ..writeln("    if (!(field is FhirBase? || field is List<FhirBase>?)) {")
    ..writeln("      throw ArgumentError('\"field\" must be a FhirBase type');")
    ..writeln('    }')
    ..writeln('    if (field is PrimitiveType) {')
    ..writeln('      final fieldMap = field.toJson();')
    ..writeln("      final val = fieldMap['value'];")
    ..writeln("      final ext = fieldMap['_value'];")
    ..writeln('      final hasVal = isNonEmpty(val);')
    ..writeln('      final hasExt = isNonEmpty(ext);')
    ..writeln('      if (hasVal) json[key] = val;')
    ..writeln("      if (hasExt) json['_\$key'] = ext;")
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
    ..writeln('        json[key] = tempList;')
    ..writeln('        final anyExt = tempExtensions.any(isNonEmpty);')
    ..writeln('        if (anyExt) {')
    ..writeln("          json['_\$key'] = tempExtensions;")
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
    final fieldName = field.isPolymorphic
        ? '${field.dartName.split('X').first}X'
        : field.dartName;
    final jsonFieldName = fieldName.endsWith('_')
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

  // _writeChildren(buffer, writableClass);
  // _writegetChildrenByName(buffer, writableClass);
  // _writeGetChildByName(buffer, writableClass);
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

void _writeCopyFunction(StringBuffer buffer, WritableClass writableClass){
  final writableName = writableClass.dartName;
  buffer..writeln('/// Copy function for [$writableName]')
    ..writeln('/// Returns a copy of the current instance with the provided fields modified.')
    ..writeln('/// If a field is not provided, it will retain its original value.')
    ..writeln('/// If a null is provided, this will clearn the field, unless the ')
    ..writeln('/// field is required, in which case it will keep its current value.')
    ..writeln('@override')
    ..writeln(' \$${writableName}CopyWith<$writableName> get copyWith =>')
    ..writeln('     _\$${writableName}CopyWithImpl<$writableName>(this, (value) => value,);');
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
    final fieldName = field.isPolymorphic
        ? '${field.dartName.split('X').first}X'
        : field.dartName;

    if (field.isList) {
      buffer.writeln(
        '  if (!listEquals<${field.dartType}>($fieldName, o.$fieldName,)) {return false;}',
      );
    } else if (field.isPolymorphic) {
      buffer.writeln(
        '  if (!equalsDeepWithNull($fieldName,o.$fieldName,)) {return false;}',
      );
    } else {
      buffer.writeln(
        '  if (!equalsDeepWithNull($fieldName,o.$fieldName,)) {return false;}',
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

void _writegetChildrenByName(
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
      buffer
        ..writeln(
          "    case '$fieldName':",
        )
        ..writeln(
          '        fields.add(${fieldName}X${field.isRequired ? "" : "!"});',
        )
        ..writeln(
          "    case '${fieldName}X':",
        )
        ..writeln(
          '        fields.add(${fieldName}X${field.isRequired ? "" : "!"});',
        );
      for (final type in field.polymorphicTypes) {
        buffer
          ..writeln(
            "    case '$fieldName${type.capitalize}':",
          )
          ..writeln(
            '      if (${fieldName}X is ${type.fhirToDartTypes.capitalize}) {',
          )
          ..writeln(
            '        fields.add(${fieldName}X${field.isRequired ? "" : "!"});',
          )
          ..writeln('      }');
      }
    } else {
      final fieldNames = ['status', 'url', 'description', 'date'];
      buffer.writeln("    case '${field.fhirName}':");
      if (field.isList) {
        buffer
          ..writelnIf(
            condition: !field.isRequired ||
                (writableClass.isCanonicalResource &&
                    fieldNames.contains(field.dartName)),
            content: '      if (${field.dartName} != null) {',
          )
          ..writeln(
            '        fields.addAll(${field.dartName}'
            '${field.isRequired && !(writableClass.isCanonicalResource && fieldNames.contains(field.dartName)) ? "" : "!"});',
          )
          ..writelnIf(
            condition: !field.isRequired ||
                (writableClass.isCanonicalResource &&
                    fieldNames.contains(field.dartName)),
            content: '      }',
          );
      } else {
        buffer
          ..writelnIf(
            condition: !field.isRequired ||
                (writableClass.isCanonicalResource &&
                    fieldNames.contains(field.dartName)),
            content: '      if (${field.dartName} != null) {',
          )
          ..writeln(
            '        fields.add(${field.dartName}'
            '${field.isRequired && !(writableClass.isCanonicalResource && fieldNames.contains(field.dartName)) ? "" : "!"});',
          )
          ..writelnIf(
            condition: !field.isRequired ||
                (writableClass.isCanonicalResource &&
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

/// Generates the `setChildByName` method for the given class.
/// Appends the method code to [buffer].
void _writeSetChildByName(StringBuffer buffer, WritableClass writableClass) {
  buffer
    ..writeln('  @override')
    ..writeln('  FhirBase setChildByName(String childName, dynamic child) {')
    ..writeln('    // child must be null, or a (List of) FhirBase(s).')
    ..writeln('    // We only do runtime checks; if incorrect, we throw.')
    ..writeln('    if (child == null) {')
    ..writeln(
      r"      throw Exception('Cannot set child to null value for $childName');",
    )
    ..writeln('    }')
    ..writeln('    if (child is! FhirBase && child is! List<FhirBase>) {')
    ..writeln(
        r"      throw Exception('Cannot set child value for $childName');")
    ..writeln('    }')
    ..writeln()
    ..writeln('    switch (childName) {');

  for (final field in writableClass.fields) {
    // The field name in the constructor / copyWith signature:
    final fieldName = field.isPolymorphic
        ? '${field.dartName.split('X').first}X'
        : field.dartName;

    // The actual JSON or FHIR field name:
    final fieldFhirName = field.fhirName;
    // For a list field, the type is e.g. List<CodeableConcept>, so we want the inner type:
    // For a single field, just the single type.
    // Polymorphic fields have a "base" type plus multiple sub‐types.
    var innerType = field.isPolymorphic
        ? field.dartName.capitalize // e.g. 'SubjectX' (the "union" type).
        : field.dartType; // e.g. 'CodeableConcept'

    // Special edge cases your code might need:
    if (innerType == 'ImplementationGuideResource' &&
        writableClass.dartName == 'ImplementationGuideManifest') {
      innerType = 'ImplementationGuideResource1';
    }
    if (innerType == 'ImplementationGuidePage' &&
        writableClass.dartName == 'ImplementationGuideManifest') {
      innerType = 'ImplementationGuidePage1';
    }

    if (!field.isPolymorphic) {
      // --- NON-POLYMORPHIC FIELD ---

      // We'll generate one `case '<fhirName>':`
      buffer.writeln("      case '$fieldFhirName': {");

      if (field.isList) {
        // List field handling
        buffer
          ..writeln('        if (child is List<$innerType>) {')
          ..writeln('          // Add all elements from passed list')
          ..writeln(
              '          final newList = [...${field.isRequired ? "" : "?"}$fieldName, ...child];')
          ..writeln('          return copyWith($fieldName: newList);')
          ..writeln('        } else if (child is $innerType) {')
          ..writeln(
              '          // Add single element to existing list or create new list')
          ..writeln(
              '          final newList = [...${field.isRequired ? "" : "?"}$fieldName, child,];')
          ..writeln('          return copyWith($fieldName: newList);')
          ..writeln('        } else {')
          ..writeln(
              r"          throw Exception('Invalid child type for $childName');")
          ..writeln('        }');
      } else {
        // Single-value field handling
        buffer
          ..writeln('        if (child is $innerType) {')
          ..writeln('          return copyWith($fieldName: child);')
          ..writeln('        } else {')
          ..writeln(
              r"          throw Exception('Invalid child type for $childName');")
          ..writeln('        }');
      }

      buffer.writeln('      }');
    } else {
      // POLYMORPHIC FIELD
      final baseName = field.dartName.split('X').first;
      final subTypes = field.polymorphicTypes;

      // Handle the "umbrella" case
      buffer
        ..writeln("      case '$baseName':")
        ..writeln("      case '${baseName}X': {")
        ..writeln('        if (child is $innerType) {')
        ..writeln('          return copyWith($fieldName: child);')
        ..writeln('        } else {');

      // Handle when a specific subtype is passed to the umbrella field
      for (final subtype in subTypes) {
        final capitalSubtype = subtype.fhirToDartTypes.capitalize;
        buffer
          ..writeln('          if (child is $capitalSubtype) {')
          ..writeln('            return copyWith($fieldName: child);')
          ..writeln('          }');
      }

      buffer
        ..writeln('        }')
        ..writeln(
            r"        throw Exception('Invalid child type for $childName');")
        ..writeln('      }');

      // Handle each subtype case
      for (final subtype in subTypes) {
        final capitalSubtype = subtype.fhirToDartTypes.capitalize;
        final typedCaseName = '$baseName$capitalSubtype';

        buffer
          ..writeln("      case '$typedCaseName': {")
          ..writeln('        if (child is $capitalSubtype) {')
          ..writeln('          return copyWith($fieldName: child);')
          ..writeln('        } else {')
          ..writeln(
              r"          throw Exception('Invalid child type for $childName');")
          ..writeln('        }')
          ..writeln('      }');
      }

      // Optional baseName handling if needed
      // buffer.writeln("      case '$baseName': { ... }");
    }
  }

  // Default - unknown name
  buffer
    ..writeln('      default:')
    ..writeln(
        r"        throw Exception('Cannot set child value for $childName');")
    ..writeln('    }') // end switch
    ..writeln('  }') // end method
    ..writeln();
}

/// Writes a `typeByElement` method for a given [writableClass].
/// This method returns a list of strings representing the type(s) of the field
/// matching the passed-in `fieldName`.
void _writeTypeByElement(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  buffer
    ..writeln(
      '/// Return the possible Dart types for the field named [fieldName].\n'
      '/// For polymorphic fields, multiple types are possible.\n'
      '@override\n'
      'List<String> typeByElementName(String fieldName) {',
    )
    ..writeln('  switch (fieldName) {');

  for (final field in writableClass.fields) {
    //
    // 1) Handle polymorphic fields
    //
    if (field.isPolymorphic) {
      // The "base name" is everything before "X"
      // e.g. field dartName 'onsetX' => baseName = 'onset'
      final baseName = field.dartName.split('X').first;

      // Collect each polymorphic sub-type, e.g. ['FhirDateTime', 'Age', 'Period'...]
      // If it's a list field, we might want 'List<FhirDateTime>', etc.
      // but typically for FHIR we treat them as single items.
      // Adjust if you want 'List<SomeType>' to reflect a truly multi-valued field.
      final allSubTypes = field.polymorphicTypes
          .map((t) => t.fhirToDartTypes.capitalize)
          .toList();

      // --- case for the baseName and baseName + 'X' ---
      // e.g. case 'onset': case 'onsetX': return ['FhirDateTime','Age',...];
      final joinedAllSubTypes = allSubTypes.map((s) => "'$s'").join(', ');
      buffer
        ..writeln("    case '$baseName':")
        ..writeln("    case '${baseName}X':")
        ..writeln('      return [$joinedAllSubTypes,];');

      // --- cases for each polymorphic subfield name ---
      // e.g. 'onsetDateTime' => ['FhirDateTime']
      //      'onsetAge'      => ['Age']
      // etc.
      for (final type in field.polymorphicTypes) {
        final subtypeName = '$baseName${type.capitalize}';
        final dartType = field.isList
            ? 'List<${type.fhirToDartTypes.capitalize}>'
            : type.fhirToDartTypes.capitalize;
        buffer
          ..writeln("    case '$subtypeName':")
          ..writeln("      return ['$dartType'];");
      }
    }
    //
    // 2) Handle single-type fields
    //
    else {
      final fieldFhirName = field.fhirName;
      // For a list field, you might want to return 'List<SomeType>'
      // Remove any '?' from the type to keep it clean
      final cleanType =
          field.isEnum ? 'FhirCode' : field.dartType.replaceAll('?', '');

      buffer
        ..writeln("    case '$fieldFhirName':")
        ..writeln("      return ['$cleanType'];");
    }
  }

  // Default case if the fieldName doesn't match
  buffer
    ..writeln('    default:')
    ..writeln('      return <String>[];')
    ..writeln('  }')
    ..writeln('}');
}

/// Writes a `createProperty` method for the given [writableClass].
/// Appends the method code to [buffer].
void _writeCreateProperty(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final writableName = writableClass.dartName;

  buffer
    ..writeln('/// Creates a new [$writableName]')
    ..writeln('///  with a chosen field set to an empty object.')
    ..writeln(
      '/// If [propertyName] matches the field, that field is replaced by its ',
    )
    ..writeln('/// `.empty()` variant (or list of `.empty()`).')
    ..writeln('@override')
    ..writeln('$writableName createProperty(String propertyName,) {')
    ..writeln('  switch (propertyName) {');

  for (final field in writableClass.fields) {
    // The "display" name in FHIR JSON
    final fhirFieldName = field.fhirName;
    // The actual field name in Dart
    final dartFieldName = field.isPolymorphic
        ? '${field.dartName.split('X').first}X'
        : field.dartName;

    // If it's polymorphic, we’ll generate multiple cases:
    //   - The base name (and baseName + 'X'), if you want
    //   - Each polymorphic sub‐type name, e.g. 'onsetDateTime'
    if (field.isPolymorphic) {
      final baseName = field.dartName.split('X').first; // e.g. "onset"
      final subTypes = field.polymorphicTypes; // e.g. ["DateTime", "Age", ...]

      // 1) Base name / umbrella:
      buffer
        ..writeln("    case '$baseName':")
        ..writeln("    case '${baseName}X':");

      // 2) Sub‐type cases, e.g. "onsetDateTime", "onsetPeriod", ...
      for (final subtype in subTypes) {
        final subtypeName = '$baseName${subtype.capitalize}';
        // Convert FHIR type to correct Dart type, e.g. "dateTime" => "FhirDateTime"
        final subtypeDartType = subtype.fhirToDartTypes.capitalize;
        final finalType =
            field.isList ? '<$subtypeDartType>[]' : '$subtypeDartType.empty()';

        buffer
          ..writeln("    case '$subtypeName': {")
          ..writeln(
            '      return copyWith($dartFieldName: $finalType,);',
          )
          ..writeln('    }');
      }
    } else {
      // Non‐polymorphic field (single type).
      // We'll generate a single case for the FHIR field name.
      buffer.writeln("    case '$fhirFieldName': {");
      // Get the correct type name, handling any custom special cases:
      var fieldType = field.dartType.replaceAll('?', '');

      // Example edge case: ImplementationGuideResource => ImplementationGuideResource1
      if (fieldType == 'ImplementationGuideResource' &&
          writableClass.dartName == 'ImplementationGuideManifest') {
        fieldType = 'ImplementationGuideResource1';
      }
      if (fieldType == 'ImplementationGuidePage' &&
          writableClass.dartName == 'ImplementationGuideManifest') {
        fieldType = 'ImplementationGuidePage1';
      }

      // For a list, create one-element list with `.empty()`.
      // For a single, just `.empty()`.
      final placeholder =
          field.isList ? '<$fieldType>[]' : '$fieldType.empty()';

      buffer
        ..writeln('      return copyWith($dartFieldName: $placeholder,);')
        ..writeln('    }');
    }
  }

  // Default case if not matched:
  buffer
    ..writeln('    default:')
    ..writeln(
      r"      throw ArgumentError('No matching property: $propertyName');",
    )
    ..writeln('  }') // end switch
    ..writeln('}'); // end method
}

/// Writes a `clear` method for the given [writableClass].
/// This method creates a new instance where each field is either copied over
/// or, if the corresponding clear flag is true, set to null.
void _writeClearFunction(StringBuffer buffer, WritableClass writableClass) {
  final className = writableClass.dartName;

  buffer
    ..writeln('  /// Clears specific fields in this object')
    ..writeln('  @override')
    ..writeln('  $className clear({');

  // Add a boolean parameter for each field that can be null (i.e. non-required).
  for (final field in writableClass.fields) {
    if (!field.isRequired) {
      // For polymorphic fields, use the base name (without the trailing "X")
      final paramName = field.isPolymorphic
          ? field.dartName.split('X').first
          : field.dartName;
      buffer.writeln('    bool $paramName = false,');
    }
  }
  buffer
    ..writeln('  }) {')
    ..writeln('    return $className(');

  // For each field, assign either null or the current value.
  for (final field in writableClass.fields) {
    // For polymorphic fields, the actual field name in the class has an "X" suffix.
    final fieldName = field.isPolymorphic
        ? '${field.dartName.split('X').first}X'
        : field.dartName;
    if (!field.isRequired) {
      final paramName = field.isPolymorphic
          ? field.dartName.split('X').first
          : field.dartName;
      buffer.writeln(
          '      $fieldName: $paramName ? null : ${field.isPolymorphic ? "" : "this."}$fieldName,');
    } else {
      // Required fields simply carry over the existing value.
      buffer.writeln('      $fieldName: $fieldName,');
    }
  }

  buffer
    ..writeln('    );')
    ..writeln('  }');
}

extension StringBufferX on StringBuffer {
  void writelnIf({required bool condition, required String content}) {
    if (condition) {
      writeln(content);
    }
  }
}
