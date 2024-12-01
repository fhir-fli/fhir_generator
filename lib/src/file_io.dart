// ignore_for_file: avoid_print

import 'dart:io';

import 'package:archive/archive_io.dart';

import 'package:fhir_generator/fhir_generator.dart';

void moveTerminologies() {
  for (final file in [
    'conceptmaps.json',
    'dataelements.json',
    'extension-definitions.json',
    'profiles-others.json',
    'profiles-resources.json',
    'profiles-types.json',
    'search-parameters.json',
    // 'valuesets.json',
  ]) {
    // File('$definitionsPath/$file').copySync('$fhirAntDirectory/assets/$file');
  }
}

Future<void> extract() async {
  await extractFileToDisk(definitionsPathZip, fhirPath);
  await extractFileToDisk(examplesPathZip, fhirPath);
  await extractFileToDisk(ndJsonExamplesPathZip, fhirPath);
  await extractFileToDisk(schemaPathZip, definitionsPath);
}

void exportFiles() {
  for (final dir in directories) {
    final exportFile = <String>[];
    final directory = Directory('$fhirDirectory/$dir');
    final files = directory.listSync();
    for (final file in files) {
      final fileName = file.path.split('/').last;
      if (fileName.endsWith('.dart') &&
          !fileName.endsWith('$dir.dart') &&
          !fileName.contains('.g.')) {
        exportFile.add("export '$fileName';");
      }
    }
    exportFile.sort();
    File('$fhirDirectory/$dir/$dir.dart')
        .writeAsStringSync(exportFile.join('\n'));
  }
}

void writeEnumToFile(String enumName, String enumString) {
  final enumFileName = '${enumName.snakeCase}.dart';
  final filePath = '$fhirDirectory/enums/$enumFileName';

  final enumFile = File(filePath);
  if (!enumFile.existsSync()) {
    enumFile.createSync(recursive: true);
  }

  enumFile.writeAsStringSync(enumString);
}

void deleteDirectories() {
  final directories = <String>[
    '$fhirPath/__MACOSX',
    definitionsPath,
    examplesPath,
    ndJsonExamplesPath,
  ];

  for (final dir in directories) {
    final directory = Directory('./$dir');
    if (directory.existsSync()) {
      try {
        directory.deleteSync(recursive: true);
      } catch (e) {
        // print('Error deleting $dir: $e');
      }
    } else {
      // print('Directory $dir does not exist.');
    }
  }
}
