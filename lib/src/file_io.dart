// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';

import 'package:fhir_generator/fhir_generator.dart';

void moveTerminologies() {
  // for (final file in [
  //   'conceptmaps.json',
  //   'dataelements.json',
  //   'extension-definitions.json',
  //   'profiles-others.json',
  //   'profiles-resources.json',
  //   'profiles-types.json',
  //   'search-parameters.json',
  //   // 'valuesets.json',
  // ]) {
    // File('$definitionsPath/$file').copySync('$fhirAntDirectory/assets/$file');
  // }
}

Future<void> extract() async {
  await extractFileToDisk(definitionsPathZip, fhirPath);
  await extractFileToDisk(examplesPathZip, fhirPath);
  await extractFileToDisk(ndJsonExamplesPathZip, fhirPath);
  await extractFileToDisk(schemaPathZip, definitionsPath);
  _exampleFiles();
  _ndExampleFiles();
  _fixBrokenFiles();
}

void _exampleFiles() {
  final examplesDir = Directory(examplesPath);
  for (final file in examplesDir.listSync()) {
    if (file.path.endsWith('.json') && !file.path.contains('json-edge')) {
      final fileName = file.path.split('/').last;
      file.renameSync('$testFhirAssetsDirectory/$fileName');
    }
  }
}

void _ndExampleFiles() {
  final ndExamplesDir = Directory(ndJsonExamplesPath);
  for (final file in ndExamplesDir.listSync()) {
    if (file is File && file.path.endsWith('.ndjson')) {
      final fileName = file.path.split('/').last.replaceAll('.ndjson', '.json');
      final fileString = file.readAsStringSync();
      final fileStrings = fileString.split('\n');
      for (var i = 0; i < fileStrings.length; i++) {
        if (fileStrings[i].isEmpty) {
          continue;
        }
        File(
          '$testFhirAssetsDirectory/${fileName.replaceAll('.json', '_$i.json')}',
        ).writeAsStringSync(fileStrings[i]);
      }
    }
  }
}

void _fixBrokenFiles() {
  final directory = Directory(testFhirAssetsDirectory);

  if (!directory.existsSync()) {
    print('Directory does not exist: $examplesPath');
    return;
  }

  final jsonFiles = directory
      .listSync(recursive: true)
      .where((entity) => entity is File && entity.path.endsWith('.json'))
      .cast<File>();

  for (final file in jsonFiles) {
    try {
      final content = file.readAsStringSync();
      final data = json.decode(content) as Map<String, dynamic>;

      // Check if "resourceType" is "SearchParameter"
      if (data['resourceType'] == 'SearchParameter') {
        // Check if "base" key is missing
        if (!data.containsKey('base')) {
          data['base'] = (data['id'] as String).contains('codesystem')
              ? ['CodeSystem']
              : (data['id'] as String).contains('valueset')
                  ? ['ValueSet']
                  : ['Resource'];
          print('Updated file: ${file.path}');
          // Write the updated content back to the file
          file.writeAsStringSync(json.encode(data));
        }
      } else if (data['resourceType'] == 'CodeSystem' ||
          data['resourceType'] == 'ValueSet') {
        if (!data.containsKey('status')) {
          data['status'] = 'active';
          print('Updated file: ${file.path}');
          file.writeAsStringSync(json.encode(data));
        }
      }
    } catch (e) {
      print('Failed to process file: ${file.path}, error: $e');
    }
  }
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
