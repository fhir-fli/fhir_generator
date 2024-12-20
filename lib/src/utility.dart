// utility.dart
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:fhir_generator/fhir_generator.dart';

// Utility method for populating the name map from FHIR schema
Map<String, String> populateNameMap(String fhirSchemaPath) {
  final nameMap = <String, String>{};
  final fileString = File(fhirSchemaPath).readAsStringSync();
  final jsonSchema = jsonDecode(fileString) as Map<String, dynamic>;

  (jsonSchema['definitions'] as Map<String, dynamic>)
      .forEach((String key, dynamic value) {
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
  final commentLines = newComment.split('\n').expand((String line) {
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
  List<Field> polymorphicFields,
) {
  final writeFileName = className.fileNameFromClassName(generator.nameMap);

  // Early exit if no valid file name is found
  if (writeFileName == null) {
    print(
      'Warning: Skipping file generation for class $className, invalid file '
      'name.',
    );
    return;
  }

  // Prepare the file path based on the class type (resource or data type)
  final fileTypeDirectory =
      className.isResource ? 'resource_types' : 'data_types';
  final filePath =
      '$fhirDirectory/$fileTypeDirectory/${writeFileName.properFileName}.dart';

  try {
    final fileString = polymorphicFields.isEmpty
        ? buffer.toString()
        : buffer.toString().replaceFirst(
            "import 'package:yaml/yaml.dart';",
            "import 'package:yaml/yaml.dart';\n\n"
                "part '${writeFileName.properFileName}.g.dart';\n");
    // Write the buffer content to the specified file path
    File(filePath).writeAsStringSync(fileString);
    print('Successfully wrote to: $filePath');
    if (polymorphicFields.isNotEmpty) {
      final polymorphicBuffer = StringBuffer()
        ..write("part of '${writeFileName.properFileName}.dart';\n\n");
      for (final field in polymorphicFields) {
        polymorphicBuffer.writeln(formatComment(field.comment));
        final fieldName = field.dartName.capitalize;
        polymorphicBuffer
          .writeln('sealed class $fieldName extends DataType{}');
        for (final subField in field.polymorphicTypes) {
          polymorphicBuffer.writeln(formatComment(field.comment));
          final className =
              '${subField.capitalize}${fieldName.replaceFirst('X', '')}';
          polymorphicBuffer.writeln('class $className');
          final superClassName =
              subField.isPrimitiveType && !subField.startsWith('Fhir')
                  ? 'Fhir${subField.capitalize}'
                  : subField.capitalize.fhirToDartTypes;
          polymorphicBuffer
            ..writeln('    extends $superClassName')
            ..writeln('    implements $fieldName {');
          if (subField.isPrimitiveType) {
            if (subField.isDateTime) {
              polymorphicBuffer
                ..writeln(
                  '  /// Factory constructor to create a [$superClassName] from a [String]',
                )
                ..writeln('  factory $className.fromString(')
                ..writeln('    String input, {')
                ..writeln('    Element? element,')
                ..writeln('    FhirString? id,')
                ..writeln('    List<FhirExtension>? extension_,')
                ..writeln('    }) =>')
                ..writeln('      $superClassName.fromString(')
                ..writeln('        input,')
                ..writeln('        element: element,')
                ..writeln('        id: id,')
                ..writeln('        extension_: extension_,')
                ..writeln('      ) as $className;')
                ..writeln()
                ..writeln(
                  '  /// Factory constructor to create a [$superClassName] from a [DateTime]',
                )
                ..writeln(
                  '  factory $className.fromDateTime(DateTime input, [Element? element,]) =>',
                )
                ..writeln(
                  '      $superClassName.fromDateTime(input, element: element) as $className;',
                );
            } else {
              polymorphicBuffer
                ..writeln('/// Constructor for [$className]')
                ..writeln('  $className(')
                ..writeln('  super.input, {')
                ..writeln('  super.element,')
                ..writeln('  super.id,')
                ..writeln('  super.extension_,')
                ..writeln('});');
            }
          }

          polymorphicBuffer
            ..writeln('/// Factory constructor for super class')
            ..writeln(
              '  factory $className.fromJson(Map<String, dynamic> json,) =>',
            )
            ..writeln('      $superClassName.fromJson(json) as $className;\n')
            ..writeln('}');
        }
      }
      final polymorphicFilePath = filePath.replaceFirst('.dart', '.g.dart');
      File(polymorphicFilePath).writeAsStringSync(polymorphicBuffer.toString());
      print('Successfully wrote to: $polymorphicFilePath');
    }
  } catch (e) {
    // print('Error: Failed to write file for class $className. Error: $e');
  }
}
