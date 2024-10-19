// ignore_for_file: lines_longer_than_80_chars, missing_whitespace_between_adjacent_strings

import 'package:fhir_generator/fhir_generator.dart';

StringBuffer generateClassBuffer(
  Map<String, WritableClass> classes,
  StringBuffer fhirFieldMapBuffer,
  Generator generator,
) {
  final buffer = StringBuffer()
    ..writeln("import 'dart:convert';")
    ..writeln("import 'package:$fhirVersion/$fhirVersion.dart';")
    ..writeln("import 'package:isar/isar.dart';")
    // ..writeln("import 'package:objectbox/objectbox.dart';")
    ..writeln("import 'package:yaml/yaml.dart';\n"); // Import helper

  final fileName = classes.keys.first
      .fileNameFromClassName(generator.nameMap)
      ?.properFileName;

  if (fileName != null) {
    buffer.writeln("part '$fileName.g.dart';\n");
  }

  for (final writableClass in classes.values) {
    _writeClassHeader(buffer, writableClass, fhirFieldMapBuffer);
    _writeConstructor(buffer, writableClass);
    _writeFromJson(buffer, writableClass);
    _writeFromYamlFactory(buffer, writableClass);
    _writeFromJsonStringFactory(buffer, writableClass);
    _writeFields(buffer, writableClass, fhirFieldMapBuffer);
    _writeToJson(buffer, writableClass);
    _writeClassFooter(buffer, writableClass);
  }

  return buffer;
}

void _writeClassHeader(
  StringBuffer buffer,
  WritableClass writableClass,
  StringBuffer fhirFieldMapBuffer,
) {
  final writableName = writableClass.dartName;

  final formattedComment = formatComment(writableClass.comment);
  buffer.writeln('/// [$writableName]\n$formattedComment')
      // ..writeln('@Collection()');
      // buffer.writeln('@JsonCodable()');
      // buffer.writeln('@Data()');
      // buffer.writeln('@JsonSerializable()');
      // ..writeln('@Entity()')
      ;

  // if (writableClass.isResource) {
  buffer.writeln('@collection');
  // } else {
  //   buffer.writeln('@embedded');
  // }

  final extendsClause = writableClass.extendsClause;
  buffer.writeln('class $writableName $extendsClause {');

  // Add to the fhirFieldMapBuffer
  fhirFieldMapBuffer.writeln("'$writableName': <String, FhirField>{");
}

void _writeFields(
  StringBuffer buffer,
  WritableClass writableClass,
  StringBuffer fhirFieldMapBuffer,
) {
  final writableName = writableClass.dartName;

  // if (writableClass.isResource) {
  buffer
    ..writeln('  /// The ID of the object in the database.')
    ..writeln('Id dbId = Isar.autoIncrement;\n');
  //   ..writeln('/// Auto-incrementing ID for ObjectBox.')
  //   ..writeln('  @Id(assignable: true)')
  //   ..writeln('  @override')
  //   ..writeln('  // ignore: overridden_fields')
  //   ..writeln('  int dbId;\n');
  // }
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
    final fieldType = field.dartType;
    fhirFieldMapBuffer.writeln(
      "'${field.fhirName}': const FhirField($isList, '$fieldType'),",
    );

    // Handle fields that are not super fields
    if (!field.isSuper) {
      final thisType = field.dartType;

      final fieldDeclaration = field.isList
          ? 'List<$thisType>${field.isRequired ? '' : '?'}'
          : '$thisType${field.isRequired ? '' : '?'}';

      // Format field comment
      final formattedComment = formatComment(field.comment);

      buffer.writeln(
        '/// [${field.dartName}] \n$formattedComment',
      );

      // Add @JsonKey annotation with the original field name
      var originalFieldName = field.path.split('.').last;
      originalFieldName = originalFieldName.contains('[x]')
          ? field.dartName
          : originalFieldName;
      // buffer.writeln("@JsonKey(name: '$originalFieldName')");
      buffer.writeln(
        '  final $fieldDeclaration ${field.dartName};',
      );
    }
  }

  // Close the class definition in fhirFieldMapBuffer
  fhirFieldMapBuffer.writeln('},');
}

void _writeConstructor(StringBuffer buffer, WritableClass writableClass) {
  final writableName = writableClass.dartName;

  buffer
        ..writeln('/// Primary constructor for ')
        ..writeln('/// [$writableName]')
        ..writeln('\n  $writableName({')
      // ..writeln('    this.dbId = 0,')
      ;
  for (final field in writableClass.fields) {
    if (field.fhirName != writableName) {
      buffer.writeln('    ${field.isRequired ? 'required ' : ''}'
          '${field.isSuper ? 'super' : 'this'}.${field.dartName},');
    }
  }

  // Add FhirBase-specific fields
  buffer
    ..writeln('    super.userData,')
    ..writeln('    super.formatCommentsPre,')
    ..writeln('    super.formatCommentsPost,')
    ..writeln('    super.annotations,')
    ..writeln('    super.children,')
    ..writeln('    super.namedChildren,');

  // Close constructor
  if (writableClass.isResource) {
    buffer
      ..writeln('  }) : super(')
      ..writeln(
        '        resourceType: R4ResourceType.$writableName,',
      )
      ..writeln('      );\n');
  } else {
    buffer.writeln('  });\n');
  }
}

void _writeToJson(StringBuffer buffer, WritableClass writableClass) {
  buffer
    ..writeln('@override')
    ..writeln('Map<String, dynamic> toJson() {')
    ..writeln('  final json = <String, dynamic>{};');

  // If the class represents a FHIR resource, add the resourceType.
  if (writableClass.isResource) {
    buffer.writeln("  json['resourceType'] = resourceType.toJson();");
  }

  // Counter to generate unique variable names for each field.
  var fieldCounter = 0;

  for (final field in writableClass.fields) {
    final fieldName = field.dartName;

    // Handle FHIR field names with "_" suffix.
    final jsonFieldName = fieldName.endsWith('_')
        ? fieldName.substring(0, fieldName.length - 1)
        : fieldName;

    // Special handling for the `id` field
    if (fieldName == 'id') {
      if (field.isRequired) {
        // Required `id` field - no null check
        buffer.writeln('''
        json['id'] = $fieldName.toJson()['value'];
        ''');
      } else {
        // Optional `id` field - include null check
        buffer.writeln('''
        if ($fieldName != null) {
          json['id'] = $fieldName!.toJson()['value'];
        }
        ''');
      }
      continue; // Skip the rest of the logic for `id`
    }

    // Generate a unique variable name for each field using a counter
    final variableName = 'fieldJson$fieldCounter';
    fieldCounter++;

    if (field.isPrimitiveType || field.isEnum) {
      // Handle primitives with `value` and `_value`
      if (field.isList) {
        // Handle list of primitives
        if (field.isRequired) {
          buffer.writeln('''
          final $variableName = $fieldName.map((e) => e.toJson()).toList();
          json['$jsonFieldName'] = $variableName.map((e) => e['value']).toList();
          if ($variableName.any((e) => e['_value'] != null)) {
            json['_$jsonFieldName'] = $variableName.map((e) => e['_value']).toList();
          }
          ''');
        } else {
          buffer.writeln('''
          if ($fieldName != null && $fieldName!.isNotEmpty) {
            final $variableName = $fieldName!.map((e) => e.toJson()).toList();
            json['$jsonFieldName'] = $variableName.map((e) => e['value']).toList();
            if ($variableName.any((e) => e['_value'] != null)) {
              json['_$jsonFieldName'] = $variableName.map((e) => e['_value']).toList();
            }
          }
          ''');
        }
      } else {
        // Handle single primitive
        if (field.isRequired) {
          buffer.writeln('''
          final $variableName = $fieldName.toJson();
          json['$jsonFieldName'] = $variableName['value'];
          if ($variableName['_value'] != null) {
            json['_$jsonFieldName'] = $variableName['_value'];
          }
          ''');
        } else {
          buffer.writeln('''
          if ($fieldName != null) {
            final $variableName = $fieldName!.toJson();
            json['$jsonFieldName'] = $variableName['value'];
            if ($variableName['_value'] != null) {
              json['_$jsonFieldName'] = $variableName['_value'];
            }
          }
          ''');
        }
      }
    } else {
      // Handle non-primitive fields (complex types)
      if (field.isList) {
        // Handle list of complex types
        if (field.isRequired) {
          buffer.writeln('''
          json['$jsonFieldName'] = $fieldName.map((e) => e.toJson()).toList();
          ''');
        } else {
          buffer.writeln('''
          if ($fieldName != null && $fieldName!.isNotEmpty) {
            json['$jsonFieldName'] = $fieldName!.map((e) => e.toJson()).toList();
          }
          ''');
        }
      } else {
        // Handle single complex type
        if (field.isRequired) {
          buffer.writeln('''
          json['$jsonFieldName'] = $fieldName.toJson();
          ''');
        } else {
          buffer.writeln('''
          if ($fieldName != null) {
            json['$jsonFieldName'] = $fieldName!.toJson();
          }
          ''');
        }
      }
    }
  }

  buffer
    ..writeln('  return json;')
    ..writeln('}');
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
    final fieldType = field.dartType;

    final fieldName = field.dartName;
    final jsonFieldName = fieldName.endsWith('_')
        ? fieldName.substring(0, fieldName.length - 1)
        : fieldName;

    // Special handling for the `id` field (assuming it's a FHIR primitive like FhirString)
    if (fieldName == 'id') {
      buffer.writeln(
        "    $fieldName: json['$jsonFieldName'] != null ? "
        "${field.dartType}.fromJson({'value': json['$jsonFieldName']}) : null,",
      );
      continue;
    }

    if (field.isList) {
      if (field.isPrimitiveType || field.isEnum) {
        // Handle lists of primitives with matching elements
        buffer.writeln(
          field.isRequired
              ? '    $fieldName: ensureNonNullList(parsePrimitiveList<${field.dartType}>('
                  "json['$jsonFieldName'] as List<dynamic>?, "
                  "json['_$jsonFieldName'] as List<dynamic>?, "
                  'fromJson: ${field.dartType}.fromJson,),),'
              : '    $fieldName: parsePrimitiveList<${field.dartType}>('
                  "json['$jsonFieldName'] as List<dynamic>?, "
                  "json['_$jsonFieldName'] as List<dynamic>?, "
                  'fromJson: ${field.dartType}.fromJson,),',
        );
      } else {
        // Handle lists of complex types
        buffer.writeln(
          field.isRequired
              ? "    $fieldName: ensureNonNullList((json['$jsonFieldName'] as List<dynamic>)"
                  '.map<$fieldType>((v) => $fieldType.fromJson(v as Map<String, dynamic>,),).toList(),),'
              : "    $fieldName: json['$jsonFieldName'] != null ? "
                  "(json['$jsonFieldName'] as List<dynamic>).map<$fieldType>((v) => "
                  '$fieldType.fromJson(v as Map<String, dynamic>,),).toList() : null,',
        );
      }
    } else if (field.isPrimitiveType || field.isEnum) {
      // Handle single primitive values with elements
      buffer.writeln(
        field.isRequired
            ? '    $fieldName: ${field.dartType}.fromJson({'
                "'value': json['$jsonFieldName'], "
                "'_value': json['_$jsonFieldName'],"
                '}),'
            : "    $fieldName: (json['$jsonFieldName'] != null || json['_$jsonFieldName'] != null) ? "
                '${field.dartType}.fromJson({'
                "'value': json['$jsonFieldName'], "
                "'_value': json['_$jsonFieldName'],"
                '}) : null,',
      );
    } else {
      // Handle single complex types
      buffer.writeln(
        field.isRequired
            ? "    $fieldName: $fieldType.fromJson(json['$jsonFieldName'] as Map<String, dynamic>,),"
            : "    $fieldName: json['$jsonFieldName'] != null ? "
                "$fieldType.fromJson(json['$jsonFieldName'] as Map<String, dynamic>,) : null,",
      );
    }
  }

  buffer
    ..writeln('  );')
    ..writeln('}');
}

void _writeClassFooter(StringBuffer buffer, WritableClass writableClass) {
  final writableName = writableClass.dartName;

  buffer
    ..writeln('@override')
    ..writeln(
      '$writableName clone() => throw UnimplementedError();',
    );

  _writeCopyFunction(buffer, writableClass);

  buffer.writeln('}\n');
}

void _writeFromYamlFactory(StringBuffer buffer, WritableClass writableClass) {
  final writableName = writableClass.dartName;

  buffer.writeln('''
  /// Deserialize [$writableName] 
  /// from a [String] or [YamlMap] object
  factory $writableName.fromYaml(dynamic yaml,) => yaml is String
      ? $writableName.fromJson(
          jsonDecode(jsonEncode(loadYaml(yaml))) as Map<String, Object?>,)
      : yaml is YamlMap
          ? $writableName.fromJson(
              jsonDecode(jsonEncode(yaml)) as Map<String, Object?>,)
          : throw ArgumentError(
              '$writableName ''cannot be constructed from input provided, ''it is neither a yaml string nor a yaml map.',);
  ''');
}

void _writeFromJsonStringFactory(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final writableName = writableClass.dartName;

  buffer.writeln('''
  /// Factory constructor for [$writableName] 
  /// that takes in a [String]
  /// Convenience method to avoid the json Encoding/Decoding normally required
  /// to get data from a [String]
  factory $writableName.fromJsonString(String source,) {
    final dynamic json = jsonDecode(source);
    if (json is Map<String, Object?>) {
      return $writableName.fromJson(json);
    } else {
      throw FormatException('FormatException: You passed \$json '
          'This does not properly decode to a Map<String, Object?>.');
    }
  }
  ''');
}

void _writeCopyFunction(StringBuffer buffer, WritableClass writableClass) {
  final writableName = writableClass.dartName;

  buffer
    ..writeln('@override')
    ..writeln('$writableName copyWith({');

  // Add each field as an optional parameter
  for (final field in writableClass.fields) {
    final fieldType = field.dartType;

    final fieldDeclaration = field.isList ? 'List<$fieldType>?' : '$fieldType?';

    buffer.writeln('    $fieldDeclaration ${field.dartName},');
  }

  // Add FhirBase-specific fields
  buffer
    ..writeln('    Map<String, Object?>? userData,')
    ..writeln('    List<String>? formatCommentsPre,')
    ..writeln('    List<String>? formatCommentsPost,')
    ..writeln('    List<dynamic>? annotations,')
    ..writeln('    List<FhirBase>? children,')
    ..writeln('    Map<String, FhirBase>? namedChildren,')
    ..writeln('  }) {')
    ..writeln('    return $writableName(');

  // Assign each field in the constructor
  for (final field in writableClass.fields) {
    buffer.writeln('      ${field.dartName}:'
        ' ${field.dartName} ?? this.${field.dartName},');
  }

  // Assign FhirBase fields
  buffer
    ..writeln('      userData: userData ?? this.userData,')
    ..writeln(
      '      formatCommentsPre: formatCommentsPre ?? this.formatCommentsPre,',
    )
    ..writeln(
      '      formatCommentsPost: formatCommentsPost ?? '
      'this.formatCommentsPost,',
    )
    ..writeln('      annotations: annotations ?? this.annotations,')
    ..writeln('      children: children ?? this.children,')
    ..writeln('      namedChildren: namedChildren ?? this.namedChildren,')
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
