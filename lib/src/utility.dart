// utility.dart
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/fhir_generator.dart';

// Utility method for populating the name map from FHIR schema
Map<String, String> populateNameMap(String fhirSchemaPath) {
  final nameMap = <String, String>{};
  print('Reading FHIR schema from: $fhirSchemaPath');
  final fileString = File(fhirSchemaPath).readAsStringSync();
  final jsonSchema = jsonDecode(fileString) as Map<String, dynamic>;

  (jsonSchema['definitions'] as Map<String, dynamic>).forEach((
    key,
    dynamic value,
  ) {
    nameMap[key.toLowerCase().replaceAll('_', '')] = key;
  });
  return nameMap;
}

String formatComment(String comment, {int indentationLevel = 0}) {
  final maxLineLength =
      80 - (indentationLevel + 4); // Adjust for indentation + '/// '

  // Remove any leading '///' and trim the comment
  final newComment = comment.replaceAll(RegExp(r'^///\s*'), '').trim();

  // Split the comment into lines, then split each line into words
  final commentLines =
      newComment.split('\n').expand((line) {
        final words = line.split(RegExp(r'\s+')); // Split line into words
        final formattedLines = <String>[];
        var currentLine = '/// ';

        for (final word in words) {
          // If adding the next word exceeds the line length, create a new line
          if (currentLine.length + word.length + 1 > maxLineLength) {
            formattedLines.add(currentLine.trim());
            currentLine = '/// $word '; // Start the new line with the word
          } else {
            currentLine += '$word '; // Add the word to the current line
          }
        }

        // Add the last line to the list
        formattedLines.add(currentLine.trim());

        return formattedLines;
      }).toList();

  // Return the formatted comment
  return commentLines.join('\n');
}

void writeToFile(
  StringBuffer buffer,
  String className,
  Generator generator,
  String fhirDirectory, [
  bool generated = false,
]) {
  final writeFileName = className.fileNameFromClassName(generator.nameMap);

  // Early exit if no valid file name is found
  if (writeFileName == null) {
    print(
      'Warning: Skipping file generation for class "$className". '
      'Reason: Invalid file name.',
    );
    return;
  }

  // Prepare the file path based on the class type (resource or data type)
  final fileTypeDirectory =
      className.isResource ? 'resource_types' : 'data_types';
  String filePath;
  if (generated) {
    filePath =
        '$fhirDirectory/$fileTypeDirectory/${writeFileName.properFileName}.g.dart';
  } else {
    filePath =
        '$fhirDirectory/$fileTypeDirectory/${writeFileName.properFileName}.dart';
  }

  if (filePath.contains('builders') && filePath.contains('.g.dart')) {
    return;
  }

  try {
    final fileString = buffer.toString();
    // Write the buffer content to the specified file path
    File(filePath).writeAsStringSync(fileString);
  } on FileSystemException catch (e) {
    stderr.writeln(
      'Error: Unable to write file for class "$className". Details: $e',
    );
    rethrow;
  }
}

void writePolymorphicFile(
  StringBuffer buffer,
  Map<String, List<String>> map,
  Generator generator,
  String fhirDirectory,
  FhirVersionConfig config,
) {
  final filePath = '$fhirDirectory/data_types/polymorphic_types.dart';
  final tempMap = <String, List<String>>{};
  final tempSet = <String>{};
  map.forEach((key, value) {
    tempSet.addAll(value);
  });
  for (final entry in tempSet) {
    tempMap[entry] =
        map.keys.where((element) => map[element]!.contains(entry)).toList();
  }

  // ADD THIS SECTION FOR PRIMITIVES:
  final primitiveTypes = [
    'base64Binary',
    'boolean',
    'canonical',
    'code',
    'date',
    'dateTime',
    'decimal',
    'id',
    'instant',
    'integer',
    'integer64',
    'markdown',
    'oid',
    'positiveInt',
    'string',
    'time',
    'unsignedInt',
    'uri',
    'url',
    'uuid',
    'xhtml',
  ];

  final primitiveMap = <String, List<String>>{};
  for (final primitiveType in primitiveTypes) {
    final polymorphicFields = <String>[];
    for (final entry in map.entries) {
      if (entry.value.contains(primitiveType)) {
        polymorphicFields.add(entry.key);
      }
    }
    if (polymorphicFields.isNotEmpty) {
      primitiveMap[primitiveType] = polymorphicFields;
    }
  }

  final combinedMap = <String, List<String>>{...tempMap, ...primitiveMap};
  // END OF ADDITION

  final reallyTempMap = combinedMap.map(MapEntry.new);
  for (final key in reallyTempMap.keys) {
    for (final value in reallyTempMap[key]!) {
      combinedMap[value] ??= [];
      if (!combinedMap[value]!.contains(key)) {
        combinedMap[value]!.add(key);
      }
    }
  }

  // CHANGE THIS LINE:
  File(
    filePath.replaceAll('.dart', '.json'),
  ).writeAsStringSync(jsonEncode(combinedMap));

  // REST OF YOUR ORIGINAL FUNCTION UNCHANGED:
  try {
    var header =
        "import 'package:fhir_${config.version}/fhir_${config.version}.dart';\n\n";
    header += '/// Polymorphic types for FHIR data types.\n';
    header += 'abstract class PolymorphicType {}\n\n';
    var fileString = buffer.toString();
    fileString = '$header$fileString';
    File(filePath).writeAsStringSync(fileString);
  } on FileSystemException catch (e) {
    stderr.writeln(
      'Error: Failed to write polymorphic_types.dart. Details: $e',
    );
    rethrow;
  }

  for (final entry in map.entries) {
    final fileClassName = entry.key;
    final interfaces = entry.value;

    if (!fileClassName.isDataType &&
        !fileClassName.isQuantity &&
        !fileClassName.isBackboneType) {
      print(
        'Warning: Skipping file update for class "$fileClassName". '
        'Reason: Not a data type, quantity, or backbone type.',
      );
      continue;
    }

    final writeFileName = fileClassName.fileNameFromClassName(
      generator.nameMap,
    );
    if (writeFileName == null) {
      print(
        'Warning: Skipping file update for class "$fileClassName". '
        'Reason: Invalid file name.',
      );
      continue;
    }

    final filePath =
        '$fhirDirectory/data_types/${writeFileName.properFileName}.dart';

    try {
      final file = File(filePath);
      if (!file.existsSync()) {
        print(
          'Warning: File for class "$fileClassName" not found at "$filePath".',
        );
        continue;
      }

      final className = fileClassName.fhirToDartTypes;

      var fileContent = file.readAsStringSync();
      if (fileContent.contains('class $className extends DataType ')) {
        fileContent = fileContent.replaceAll(
          'class $className extends DataType ',
          'class $className extends DataType implements '
              '${interfaces.toSet().join(', ')} ',
        );
      } else if (fileContent.contains('class $className extends Quantity ')) {
        fileContent = fileContent.replaceAll(
          'class $className extends Quantity ',
          'class $className extends Quantity implements '
              '${interfaces.toSet().join(', ')} ',
        );
      } else if (fileContent.contains(
        'class $className extends BackboneType ',
      )) {
        fileContent = fileContent.replaceAll(
          'class $className extends BackboneType ',
          'class $className extends BackboneType implements '
              '${interfaces.toSet().join(', ')} ',
        );
      } else if (!className.isPrimitiveType) {
        print('Warning: Class "$className" not found in file "$filePath".');
      }

      file.writeAsStringSync(fileContent);
    } on FileSystemException catch (e) {
      stderr.writeln(
        'Error: Failed to update file for class "$fileClassName". Details: $e',
      );
      rethrow;
    }
  }
}

void writeBuilderPolymorphicFile(
  StringBuffer buffer,
  Map<String, List<String>> map,
  Generator generator,
  String fhirDirectory,
  FhirVersionConfig config,
) {
  final filePath = '$fhirDirectory/data_types/polymorphic_types.dart';
  final tempMap = <String, List<String>>{};
  final tempSet = <String>{};
  map.forEach((key, value) {
    tempSet.addAll(value);
  });
  for (final entry in tempSet) {
    tempMap[entry] =
        map.keys.where((element) => map[element]!.contains(entry)).toList();
  }
  final reallyTempMap = tempMap.map(MapEntry.new);
  for (final key in reallyTempMap.keys) {
    for (final value in reallyTempMap[key]!) {
      tempMap[value] ??= [];
      if (!tempMap[value]!.contains(key)) {
        tempMap[value]!.add(key);
      }
    }
  }
  File(
    filePath.replaceAll('.dart', '.json'),
  ).writeAsStringSync(jsonEncode(tempMap));
  try {
    var header =
        "import 'package:fhir_${config.version}_mapping/fhir_${config.version}_mapping.dart';\n\n";
    header += '/// Polymorphic types for FHIR data types.\n';
    header += 'abstract class PolymorphicTypeBuilder {}\n\n';
    var fileString = buffer.toString();
    fileString = fileString
        .replaceAll('extends DataType', 'extends DataTypeBuilder')
        .replaceAll(
          'implements PolymorphicType',
          'implements PolymorphicTypeBuilder',
        )
        .replaceAllMapped(
          RegExp(r'abstract class ([A-Za-z0-9_]+)(?=\s)'),
          (match) => 'abstract class ${match[1]}Builder',
        );
    fileString = '$header$fileString';
    // Write the buffer content to the specified file path
    File(filePath).writeAsStringSync(fileString);
  } on FileSystemException catch (e) {
    stderr.writeln(
      'Error: Failed to write polymorphic_types.dart. Details: $e',
    );
    rethrow;
  }

  for (final entry in map.entries) {
    final fileClassName = entry.key;
    final interfaces = entry.value.map((e) => '${e}Builder').toList();

    // Determine if the class is a data type
    if (!fileClassName.isDataType &&
        !fileClassName.isQuantity &&
        !fileClassName.isBackboneType) {
      print(
        'Warning: Skipping file update for class "$fileClassName". '
        'Reason: Not a data type, quantity, or backbone type.',
      );
      continue;
    }

    // Locate the file for the data type
    final writeFileName = fileClassName.fileNameFromClassName(
      generator.nameMap,
    );
    if (writeFileName == null) {
      print(
        'Warning: Skipping file update for class "$fileClassName". '
        'Reason: Invalid file name.',
      );
      continue;
    }

    final filePath =
        '$fhirDirectory/data_types/${writeFileName.properFileName}.dart';

    try {
      // Read the file content
      final file = File(filePath);
      if (!file.existsSync()) {
        print(
          'Warning: File for class "$fileClassName" not found at "$filePath".',
        );
        continue;
      }

      final className = '${fileClassName.fhirToDartTypes}Builder';

      var fileContent = file.readAsStringSync();
      if (fileContent.contains('class $className extends DataTypeBuilder ')) {
        fileContent = fileContent.replaceAll(
          'class $className extends DataTypeBuilder ',
          'class $className extends DataTypeBuilder implements '
              '${interfaces.toSet().join(', ')} ',
        );
      } else if (fileContent.contains(
        'class $className extends QuantityBuilder ',
      )) {
        fileContent = fileContent.replaceAll(
          'class $className extends QuantityBuilder ',
          'class $className extends QuantityBuilder implements '
              '${interfaces.toSet().join(', ')} ',
        );
      } else if (fileContent.contains(
        'class $className extends BackboneTypeBuilder ',
      )) {
        fileContent = fileContent.replaceAll(
          'class $className extends BackboneTypeBuilder ',
          'class $className extends BackboneTypeBuilder implements '
              '${interfaces.toSet().join(', ')} ',
        );
      } else if (!className.isPrimitiveType) {
        print('Warning: Class "$className" not found in file "$filePath".');
      }

      // Write the updated content back to the file
      file.writeAsStringSync(fileContent);
    } on FileSystemException catch (e) {
      stderr.writeln(
        'Error: Failed to update file for class "$fileClassName". Details: $e',
      );
      rethrow;
    }
  }
}
