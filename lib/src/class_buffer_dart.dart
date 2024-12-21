// ignore_for_file: lines_longer_than_80_chars, missing_whitespace_between_adjacent_strings

import 'package:fhir_generator/fhir_generator.dart';

(StringBuffer, List<Field>) generateClassBuffer(
  Map<String, WritableClass> classes,
  StringBuffer fhirFieldMapBuffer,
) {
  final buffer = StringBuffer()
    ..writeln("import 'dart:convert';")
    ..writeln("import 'package:$fhirVersion/$fhirVersion.dart';")
    ..writeln("import 'package:yaml/yaml.dart';");

  final polymorphicFields = <Field>[];
  for (final writableClass in classes.values) {
    _writeClassHeader(buffer, writableClass, fhirFieldMapBuffer);
    polymorphicFields.addAll(_writeConstructor(buffer, writableClass));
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

void _writeFields(
  StringBuffer buffer,
  WritableClass writableClass,
  StringBuffer fhirFieldMapBuffer,
) {
  final writableName = writableClass.dartName;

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
    final fieldName = field.isPolymorphic
        ? '${field.dartName.split('X').first}X'
        : field.dartName;
    fhirFieldMapBuffer.writeln(
      "'${field.fhirName}': const FhirField($isList, '$fieldType'),",
    );

    // Handle fields that are not super fields
    if (!field.isSuper) {
      final thisType =
          field.isPolymorphic ? field.dartName.capitalize : field.dartType;

      final fieldDeclaration = field.isList
          ? 'List<$thisType>${field.isRequired ? '' : '?'}'
          : '$thisType${field.isRequired ? '' : '?'}';

      // Format field comment
      final formattedComment = formatComment(field.comment);

      buffer
        ..writeln(
          '/// [$fieldName] \n$formattedComment',
        )
        ..writeln(
          '  final $fieldDeclaration $fieldName;',
        );
    }
  }

  // Close the class definition in fhirFieldMapBuffer
  fhirFieldMapBuffer.writeln('},');
}

List<Field> _writeConstructor(
  StringBuffer buffer,
  WritableClass writableClass,
) {
  final writableName = writableClass.dartName;

  buffer
        ..writeln('/// Primary constructor for ')
        ..writeln('/// [$writableName]')
        ..writeln('\n  const $writableName({')
      // ..writeln('    this.dbId = 0,')
      ;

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
  buffer.writelnIf(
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
  } else {
    buffer.writeln('  });\n');
  }

  return polymorphicFields;
}

void _writeToJson(StringBuffer buffer, WritableClass writableClass) {
  buffer
    ..writeln('@override')
    ..writeln('Map<String, dynamic> toJson() {')
    ..writeln('  final json = <String, dynamic>{};')

    // Add a reusable helper function for field addition
    ..writeln('  void addField(String key, FhirBase? field) {')
    ..writeln('    if (field != null) {')
    ..writeln('      if(field is PrimitiveType) {')
    ..writeln("        json[key] = field.toJson()['value'];")
    ..writeln("          if (field.toJson()['_value'] != null) {")
    ..writeln(r"          json['_$key'] = field.toJson()['_value'];")
    ..writeln('          }')
    ..writeln('      } else {')
    ..writeln('        json[key] = field.toJson();')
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
    final fieldName = field.isPolymorphic
        ? '${field.dartName.split('X').first}X'
        : field.dartName;
    var jsonFieldName = fieldName.endsWith('_')
        ? fieldName.substring(0, fieldName.length - 1)
        : fieldName;
    if (field.isPolymorphic) {
      jsonFieldName = field.isRequired
          ? '${jsonFieldName.split('X').first}\${$jsonFieldName.fhirType.capitalize()}'
          : '${jsonFieldName.split('X').first}\${$jsonFieldName!.fhirType.capitalize()}';
    }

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
      } else if (field.isRequired) {
        buffer.writeln("addField('$jsonFieldName', $fieldName);");
      } else {
        buffer.writeln('''
        if ($fieldName != null) {
          addField('$jsonFieldName', $fieldName);
        }
        ''');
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
      _writePrimitiveField(buffer, field, fieldType, fieldName, jsonFieldName);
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
) {
  if (field.isList) {
    buffer.writeln(
      '    $fieldName: JsonParser.parsePrimitiveList<$fieldType>('
      "json, '$jsonFieldName', $fieldType.fromJson,)${field.isRequired ? '!' : ''},",
    );
  } else {
    buffer.writeln(
      '    $fieldName: JsonParser.parsePrimitive<$fieldType>('
      "json, '$jsonFieldName', $fieldType.fromJson,)${field.isRequired ? '!' : ''},",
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
  if (field.isRequired) {
    buffer.writeln(
      "    $fieldName: (json['$jsonFieldName'] as List<dynamic>)"
      '.map<$fieldType>((v) => $fieldType.fromJson(v as Map<String, dynamic>,),).toList(),',
    );
  } else {
    buffer.writeln(
      "    $fieldName: (json['$jsonFieldName'] as List<dynamic>?)"
      '?.map<$fieldType>((v) => $fieldType.fromJson(v as Map<String, dynamic>,),).toList(),',
    );
  }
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

  buffer.writeln('      })${field.isRequired ? "!" : ""},');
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
    "json, '$jsonFieldName', $fieldType.fromJson,)${field.isRequired ? '!' : ''},",
  );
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
    final fieldName = field.isPolymorphic
        ? '${field.dartName.split('X').first}X'
        : field.dartName;
    final fieldType =
        field.isPolymorphic ? field.dartName.capitalize : field.dartType;

    final fieldDeclaration = field.isList ? 'List<$fieldType>?' : '$fieldType?';

    buffer.writeln('    $fieldDeclaration $fieldName,');
  }

  // Add FhirBase-specific fields
  buffer
    ..writeln('    Map<String, Object?>? userData,')
    ..writeln('    List<String>? formatCommentsPre,')
    ..writeln('    List<String>? formatCommentsPost,')
    ..writeln('    List<dynamic>? annotations,')
    ..writeln('  }) {')
    ..writeln('    return $writableName(');

  // Assign each field in the constructor
  for (final field in writableClass.fields) {
    final fieldName = field.isPolymorphic
        ? '${field.dartName.split('X').first}X'
        : field.dartName;
    if (!writableClass.isResource &&
        !writableClass.isBackboneElement &&
        field.dartName == 'element') {
      buffer
        ..writeln('element: (element ?? this.element)?.copyWith(')
        ..writeln('userData: userData ?? this.element?.userData,')
        ..writeln(
          'formatCommentsPre: formatCommentsPre ?? this.element?.formatCommentsPre,',
        )
        ..writeln(
          'formatCommentsPost: formatCommentsPost ?? this.element?.formatCommentsPost,',
        )
        ..writeln('annotations: annotations ?? this.element?.annotations,')
        ..writeln('),');
    } else {
      buffer.writeln('      $fieldName:'
          ' $fieldName ?? this.$fieldName,');
    }
  }

  // Assign FhirBase fields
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
