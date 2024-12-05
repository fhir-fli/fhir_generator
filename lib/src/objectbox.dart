// // ignore_for_file: lines_longer_than_80_chars

// import 'dart:convert';
// import 'dart:io';

// import 'package:fhir_generator/fhir_generator.dart';
// import 'package:fhir_r4/fhir_r4.dart';

// StringBuffer generateObjectBoxBuffer(
//   Map<String, WritableClass> classes,
// ) {
//   // final requiredClassesAndFields =
//   //     extractRequiredClassesAndFieldsFromFile('fhir/search-parameters.json');
//   final buffer = StringBuffer()
//     ..writeln(
//       '// ignore_for_file: always_put_required_named_parameters_first\n',
//     )
//     ..writelnIf(
//       condition: classes.keys.first.isResource,
//       content: "import 'dart:convert';",
//     )
//     ..writeln("import 'package:fhir_ant/fhir_ant.dart' as fhir_ant;")
//     ..writelnIf(
//       condition: classes.keys.first.isResource,
//       content: "import 'package:fhir_r4/fhir_r4.dart' as fhir;",
//     )
//     ..writeln("import 'package:objectbox/objectbox.dart';");

//   if (classes.keys.first.isResource) {
//     var classType = classes.keys.first.fhirToDartTypes;
//     classType = classType == 'EvidenceModelCharacteristicVariable'
//         ? 'EvidenceVariable'
//         : classType;
//     buffer
//       ..writeln(
//         '/// Extension to convert FHIR [fhir.$classType] resources to',
//       )
//       ..writeln('/// [ObjectBox$classType].')
//       ..writeln(
//         'extension ObjectBox${classType}Fhir on fhir.$classType {',
//       )
//       ..writeln('/// Convert a FHIR $classType to an')
//       ..writeln('/// ObjectBox$classType.')
//       ..writeln('ObjectBox$classType toObjectBox() =>')
//       ..writeln('ObjectBox$classType.fromJson(toJson());')
//       ..writeln('}');
//   }

//   for (final writableClass in classes.values) {
//     _writeClassHeader(buffer, writableClass);
//     _writeConstructor(buffer, writableClass);
//     _writeFromJson(buffer, writableClass);
//     _writeFields(buffer, writableClass);
//     _writeClassFooter(buffer, writableClass);
//   }

//   return buffer;
// }

// void _writeClassHeader(
//   StringBuffer buffer,
//   WritableClass writableClass,
// ) {
//   final writableName = writableClass.dartName;

//   final formattedComment = formatComment(writableClass.comment);
//   buffer
//     ..writeln('/// [ObjectBox$writableName]\n$formattedComment')
//     ..writeln('@Entity()');

//   final extendsClause = writableClass.extendsObClause;
//   buffer.writeln('class ObjectBox$writableName $extendsClause {');
// }

// void _writeFields(
//   StringBuffer buffer,
//   WritableClass writableClass,
//   // Map<String, Map<String, Set<String>>> requiredClassesAndFields,
// ) {
//   // final requiredFields = requiredClassesAndFields[writableClass.dartName] ?? {};

//   buffer
//     ..writeln('/// Auto-incrementing ID for ObjectBox.')
//     ..writelnIf(condition: writableClass.isResource, content:'  @override')
//     ..writeln('@Id()')
//     ..writelnIf(condition: writableClass.isResource, content: '  // ignore: overridden_fields')
//     ..writeln('int? dbId;')
//     ..writeln();

//   // Add dbId as the primary key if it’s a resource
//   if (writableClass.isResource) {
//     buffer
//       ..writeln('/// FHIR resource ID')
//       ..writeln('@override')
//       ..writeln('@Index()')
//       ..writeln('  // ignore: overridden_fields')
//       ..writeln('final String id;')
//       ..writeln()
//       ..writeln('/// Date the resource was last updated')
//       ..writeln('@override')
//       ..writeln('@Property(type: PropertyType.date)')
//       ..writeln('  // ignore: overridden_fields')
//       ..writeln('final DateTime metaLastUpdated;')
//       ..writeln()
//       ..writeln('/// JSON representation of the resource')
//       ..writeln('@override')
//       ..writeln('  // ignore: overridden_fields')
//       ..writeln('final String resourceJson;');
//   }

//   for (final field in writableClass.fields) {
//     if (field.dartName == 'id' && writableClass.isResource) continue;
//     // if (requiredFields.containsKey(writableClass.dartName) &&
//     //     requiredFields[writableClass.dartName]!.contains(field.dartName)) {
//     final thisType = field.isEnum
//         ? field.isList
//             ? 'List<String>'
//             : 'String'
//         : field.isPrimitiveType
//             ? field.isList
//                 ? 'List<${field.objectBoxType}>'
//                 : field.objectBoxType
//             : field.isList
//                 ? 'ToMany<fhir_ant.${field.objectBoxType}>'
//                 : 'ToOne<fhir_ant.${field.objectBoxType}>';
//     final fieldDeclaration =
//         field.isRequired || (!field.isEnum && !field.isPrimitiveType)
//             ? thisType
//             : '$thisType?';

//     // Format field comment
//     final formattedComment = formatComment(field.comment);

//     buffer
//       ..writeln('/// [${field.dartName}] \n$formattedComment')
//       ..writeln('final $fieldDeclaration ${field.dartName}');

//     if (!field.isEnum && !field.isPrimitiveType) {
//       final assign = field.isList
//           ? 'ToMany<fhir_ant.${field.objectBoxType}>()'
//           : 'ToOne<fhir_ant.${field.objectBoxType}>()';
//       buffer.writeln('  = $assign;');
//     } else {
//       buffer.writeln(';');
//     }
//     // }
//   }
// }

// void _writeConstructor(
//   StringBuffer buffer,
//   WritableClass writableClass,
//   // Map<String, Map<String, Set<String>>> requiredClassesAndFields,
// ) {
//   final writableName = writableClass.dartName;
//   // final requiredFields = requiredClassesAndFields[writableClass.dartName] ?? {};

//   buffer.writeln('/// Primary constructor for \n///ObjectBox$writableName');

//   // Determine if there are any fields to include in the constructor
//   final hasFields = writableClass.isResource ||
//       writableClass.fields.any(
//         (field) =>
//             // requiredFields.containsKey(writableClass.dartName) &&
//             // requiredFields[writableClass.dartName]!.contains(field.dartName) &&
//             field.isEnum ||
//             (field.isPrimitiveType &&
//                 !(writableClass.isResource && field.dartName == 'id')),
//       );

//   // Start the constructor with `{` only if there are fields
//   if (hasFields) {
//     buffer.writeln('ObjectBox$writableName({');

//     // Required resource fields, if applicable
//     if (writableClass.isResource) {
//       buffer.writeln(
//         'required this.id, required this.metaLastUpdated, required this.resourceJson,',
//       );
//     }

//     // Add each field as a parameter
//     for (final field in writableClass.fields) {
//       if (
//           // requiredFields.containsKey(writableClass.dartName) &&
//           //   requiredFields[writableClass.dartName]!.contains(field.dartName) &&
//           field.isEnum ||
//               (field.isPrimitiveType &&
//                   !(writableClass.isResource && field.dartName == 'id'))) {
//         buffer.writeln(
//           '    ${field.isRequired ? 'required ' : ''}this.${field.dartName},',
//         );
//       }
//     }

//     // Close constructor with braces
//     buffer.writeln('})\n');
//   } else {
//     // If there are no fields, use a simple constructor without braces
//     buffer.writeln('ObjectBox$writableName()\n');
//   }

//   if (writableClass.isResource) {
//     buffer.writeln(
//       '    : super(id: id, metaLastUpdated: metaLastUpdated, resourceJson: resourceJson,)',
//     );
//   }

//   buffer.writeln(';');
// }

// void _writeFromJson(
//   StringBuffer buffer,
//   WritableClass writableClass,
//   // Map<String, Map<String, Set<String>>> requiredClassesAndFields,
// ) {
//   final writableName = writableClass.dartName;
//   // final requiredFields = requiredClassesAndFields[writableClass.dartName] ?? {};

//   buffer
//     ..writeln(
//       '/// Factory constructor that accepts [Map<String, dynamic>] as an argument',
//     )
//     ..writeln(
//       'factory ObjectBox$writableName.fromJson(Map<String, dynamic> json,) {',
//     )
//     ..writelnIf(
//       condition: writableClass.isResource,
//       content: 'json..ensureId()..ensureMeta();',
//     )

//     // Start constructing the ObjectBox class with primitive and enum fields
//     ..writeln('final obj = ObjectBox$writableName(')
//     ..writelnIf(
//       condition: writableClass.isResource,
//       content: "id: json['id'] as String,",
//     )
//     ..writelnIf(
//       condition: writableClass.isResource,
//       content:
//           "metaLastUpdated: (json['meta'] as Map<String, dynamic>)['lastUpdated'] as DateTime,",
//     )
//     ..writelnIf(
//       condition: writableClass.isResource,
//       content: 'resourceJson: jsonEncode(json),',
//     );

//   // Add primitive and enum fields to the constructor
//   for (final field in writableClass.fields) {
//     // if (requiredFields.containsKey(writableClass.dartName) &&
//     //     requiredFields[writableClass.dartName]!.contains(field.dartName)) {
//     if (field.isEnum || field.isPrimitiveType) {
//       final fieldName = field.dartName;
//       final jsonFieldName = fieldName.endsWith('_')
//           ? fieldName.substring(0, fieldName.length - 1)
//           : fieldName;

//       if (fieldName == 'id') continue; // Skip 'id' field for constructor
//       final thisType = field.isEnum ? 'String' : field.objectBoxType;

//       buffer.writeln(
//         "$fieldName: json['$jsonFieldName'] as "
//         "${field.isList ? 'List<$thisType>' : thisType}"
//         "${field.isRequired ? '' : '?'},",
//       );
//     }
//     // }
//   }

//   buffer.writeln(');'); // End of constructor

//   // Handle complex fields (ToOne and ToMany) after the object is constructed
//   for (final field in writableClass.fields) {
//     if (
//         // requiredFields.containsKey(writableClass.dartName) &&
//         //   requiredFields[writableClass.dartName]!.contains(field.dartName) &&
//         !field.isEnum && !field.isPrimitiveType) {
//       final fieldName = field.dartName;
//       final jsonFieldName = fieldName.endsWith('_')
//           ? fieldName.substring(0, fieldName.length - 1)
//           : fieldName;

//       if (field.isList) {
//         // Handle ToMany relationship for lists
//         buffer
//           ..writeln("if (json['$jsonFieldName'] != null) {")
//           ..writeln('obj.$fieldName.clear();')
//           ..writeln(
//             "obj.$fieldName.addAll((json['$jsonFieldName'] as List).map((e) => fhir_ant.${field.objectBoxType}.fromJson(e as Map<String, dynamic>,),),);",
//           )
//           ..writeln('}');
//       } else {
//         // Handle ToOne relationship for single objects
//         buffer
//           ..writeln("if (json['$jsonFieldName'] != null) {")
//           ..writeln(
//             "obj.$fieldName.target = fhir_ant.${field.objectBoxType}.fromJson(json['$jsonFieldName'] as Map<String, dynamic>,);",
//           )
//           ..writeln('}');
//       }
//     }
//   }

//   buffer
//     ..writeln('return obj;')
//     ..writeln('}');
// }

// void _writeClassFooter(StringBuffer buffer, WritableClass writableClass) {
//   buffer.writeln('}');
// }

// /// Reads a FHIR bundle and extracts required classes and fields based on
// /// SearchParameter expressions.
// Map<String, Map<String, Set<String>>> extractRequiredClassesAndFieldsFromFile(
//   String filePath,
// ) {
//   final bundleFile = File(filePath);
//   final bundleContent =
//       jsonDecode(bundleFile.readAsStringSync()) as Map<String, dynamic>;
//   return extractRequiredClassesAndFields(bundleContent);
// }

// /// Extracts required classes and fields for each resource type and nested
// /// data type based on SearchParameter expressions.
// Map<String, Map<String, Set<String>>> extractRequiredClassesAndFields(
//   Map<String, dynamic> bundle,
// ) {
//   final requiredClassesAndFields = <String, Map<String, Set<String>>>{};

//   final entries = bundle['entry'] as List<dynamic>;
//   for (final entry in entries) {
//     final searchParameter =
//         (entry as Map<String, dynamic>)['resource'] as Map<String, dynamic>;
//     final base = searchParameter['base'] as List<dynamic>?;
//     final expression = searchParameter['expression'] as String?;

//     if (base != null && expression != null) {
//       for (final dynamic resourceType in base) {
//         final resourceTypeStr = resourceType as String;

//         // Parse the expression, collecting fields for the resource and nested types
//         parseExpression(resourceTypeStr, expression)
//             .forEach((String classType, Set<String> classFields) {
//           requiredClassesAndFields
//               .putIfAbsent(classType, () => <String, Set<String>>{})
//               .putIfAbsent(classType, () => <String>{})
//               .addAll(classFields);
//         });
//       }
//     }
//   }

//   return requiredClassesAndFields;
// }

// /// Parses an expression to identify all required fields for each class in the
// /// path, including nested classes.
// Map<String, Set<String>> parseExpression(
//   String resourceType,
//   String expression,
// ) {
//   final fieldHierarchy = <String, Set<String>>{};

//   final paths = expression.split('|').map((e) => e.trim()).toList();
//   for (final path in paths) {
//     final parsedPath = parsePath(path);
//     fieldHierarchy.addAll(resolveFields(resourceType, parsedPath));
//   }

//   return fieldHierarchy;
// }

// /// Parses an individual path expression to remove `where` clauses and handle
// /// polymorphic `as` types.
// String parsePath(String path) {
//   final sanitizedPath = path.replaceAll(RegExp(r'\.where\(.*?\)'), '');
//   final polymorphicRegex = RegExp(r'\((.*?) as (.*?)\)');
//   return sanitizedPath.replaceAllMapped(polymorphicRegex, (match) {
//     final field = match.group(1);
//     final type = match.group(2);
//     return '$field${type?.replaceFirst(type[0], type[0].toUpperCase())}';
//   });
// }

// /// Recursively resolves a parsed path, mapping required fields to each class
// /// in the path, including nested data types.
// Map<String, Set<String>> resolveFields(String resourceType, String path) {
//   final parts = path.split('.')..removeAt(0);
//   final fieldHierarchy = <String, Set<String>>{};

//   String? currentType = resourceType.fhirToDartTypes;
//   for (final part in parts) {
//     final currentPart = part.fhirToDartTypes;

//     if (currentType == null || !fhirFieldMap.containsKey(currentType)) {
//       break;
//     }

//     final fieldMap = fhirFieldMap[currentType];
//     final fhirField = fieldMap?[currentPart];

//     if (fhirField != null) {
//       // Add current field to the appropriate class in the hierarchy
//       fieldHierarchy
//           .putIfAbsent(currentType, () => <String>{})
//           .add(currentPart);

//       // Update current type to the field type if it’s a nested data type
//       currentType = fhirField.type;
//     } else {
//       break;
//     }
//   }

//   return fieldHierarchy;
// }

// /// Generates an export file for each directory, excluding the file itself
// /// and ordering the exports alphabetically.
// void createExportFile(String directoryPath, String exportFileName) {
//   final directory = Directory(directoryPath);
//   final exportFile = File('${directory.path}/$exportFileName');

//   // Get all .dart files in the directory except for the export file itself.
//   final filesToExport = directory
//       .listSync()
//       .where((entity) => entity is File && entity.path.endsWith('.dart'))
//       .map((entity) => File(entity.path).uri.pathSegments.last)
//       .where((fileName) => fileName != exportFileName)
//       .toList()
//     ..sort(); // Sort files alphabetically

//   // Write the export statements to the export file.
//   final buffer = StringBuffer();
//   for (final file in filesToExport) {
//     buffer.writeln("export '$file';");
//   }
//   exportFile.writeAsStringSync(buffer.toString());
// }

// void exportObjectboxFiles() {
//   // Generate export files for each directory.
//   // createExportFile(
//   //   '$fhirAntObDirectory/resource_types/',
//   //   'resource_types.dart',
//   // );
//   // createExportFile('$fhirAntObDirectory/data_types', 'data_types.dart');
// }
