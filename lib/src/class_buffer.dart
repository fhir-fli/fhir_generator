// ignore_for_file: lines_longer_than_80_chars, missing_whitespace_between_adjacent_strings

import 'package:fhir_generator/fhir_generator.dart';

StringBuffer generateClassBuffer(
  Map<String, WritableClass> classes,
  StringBuffer fhirFieldMapBuffer,
) {
  final buffer = StringBuffer()
    ..writeln("import 'dart:convert';")
    ..writeln("import 'package:$fhirVersion/$fhirVersion.dart';")
    ..writeln("import 'package:yaml/yaml.dart';"); // Import helper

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
  buffer.writeln('/// [$writableName]\n$formattedComment');
  // ..writeln('@Collection()');
  // buffer.writeln('@JsonCodable()');
  // buffer.writeln('@Data()');
  // buffer.writeln('@JsonSerializable()');
  // ..writeln('@Entity()');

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

  // buffer
  //   ..writeln('/// Auto-incrementing ID for ObjectBox.')
  //   ..writeln('  @Id(assignable: true)')
  //   ..writeln('  @override')
  //   ..writeln('  // ignore: overridden_fields')
  //   ..writeln('  int dbId;\n');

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
    ..writeln('  final json = <String, dynamic>{};')

    // Add a reusable helper function for field addition
    ..writeln('  void addField(String key, FhirBase? field) {')
    ..writeln('    if (field != null) {')
    ..writeln("      json[key] = field.toJson()['value'];")
    ..writeln("      if (field.toJson()['_value'] != null) {")
    ..writeln(r"        json['_$key'] = field.toJson()['_value'];")
    ..writeln('      }')
    ..writeln('    }')
    ..writeln('  }');

  // Add resourceType if the class represents a FHIR resource
  if (writableClass.isResource) {
    buffer.writeln("  json['resourceType'] = resourceType.toJson();");
  }

  // Counter for unique variable names (if needed for lists)
  var fieldCounter = 0;

  for (final field in writableClass.fields) {
    final fieldName = field.dartName;
    final jsonFieldName = fieldName.endsWith('_')
        ? fieldName.substring(0, fieldName.length - 1)
        : fieldName;

    if (field.isPrimitiveType || field.isEnum) {
      if (field.isList) {
        if (field.isRequired) {
          buffer.writeln('''
        if ($fieldName.isNotEmpty) {
          final fieldJson${fieldCounter++} = $fieldName.map((e) => e.toJson()).toList();
          json['$jsonFieldName'] = fieldJson${fieldCounter - 1}.map((e) => e['value']).toList();
          if (fieldJson${fieldCounter - 1}.any((e) => e['_value'] != null)) {
            json['_$jsonFieldName'] = fieldJson${fieldCounter - 1}.map((e) => e['_value']).toList();
          }
        }
        ''');
        } else {
          buffer.writeln('''
        if ($fieldName != null && $fieldName!.isNotEmpty) {
          final fieldJson${fieldCounter++} = $fieldName!.map((e) => e.toJson()).toList();
          json['$jsonFieldName'] = fieldJson${fieldCounter - 1}.map((e) => e['value']).toList();
          if (fieldJson${fieldCounter - 1}.any((e) => e['_value'] != null)) {
            json['_$jsonFieldName'] = fieldJson${fieldCounter - 1}.map((e) => e['_value']).toList();
          }
        }
        ''');
        }
      } else {
        buffer.writeln("addField('$jsonFieldName', $fieldName);");
      }
    } else {
      if (field.isList) {
        if (field.isRequired) {
          buffer.writeln('''
        if ($fieldName.isNotEmpty) {
          json['$jsonFieldName'] = $fieldName.map((e) => e.toJson()).toList();
        }
        ''');
        } else {
          buffer.writeln('''
        if ($fieldName != null && $fieldName!.isNotEmpty) {
          json['$jsonFieldName'] = $fieldName!.map((e) => e.toJson()).toList();
        }
        ''');
        }
      } else if (field.isRequired) {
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

    // Special handling for the id field (assuming it's a FHIR primitive like FhirString)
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
