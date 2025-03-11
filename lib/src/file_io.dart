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
      .whereType<File>()
      .where((file) => file.path.endsWith('.json'));

  for (final file in jsonFiles) {
    _processFile(file);
  }
}

void _processFile(File file) {
  try {
    final content = file.readAsStringSync();
    final data = json.decode(content) as Map<String, dynamic>;

    final handler = _handlers[data['resourceType']];
    if (handler != null) {
      handler(file, data);
    }
  } catch (e) {
    print('Failed to process file: ${file.path}, error: $e');
  }
}

final Map<String, void Function(File, Map<String, dynamic>)> _handlers = {
  'SearchParameter': _handleSearchParameter,
  'CodeSystem': _handleCodeSystem,
  'ValueSet': _handleValueSet,
};

void _handleSearchParameter(File file, Map<String, dynamic> data) {
  if (!data.containsKey('base')) {
    data['base'] = (data['id'] as String).contains('codesystem')
        ? ['CodeSystem']
        : (data['id'] as String).contains('valueset')
            ? ['ValueSet']
            : ['Resource'];
    _writeUpdatedFile(file, data);
  }
}

void _handleCodeSystem(File file, Map<String, dynamic> data) {
  if (!data.containsKey('status')) {
    data['status'] = 'active';
    _writeUpdatedFile(file, data);
  }
}

void _handleValueSet(File file, Map<String, dynamic> data) {
  if (!data.containsKey('status')) {
    data['status'] = 'active';
    _writeUpdatedFile(file, data);
  }
}

void _writeUpdatedFile(File file, Map<String, dynamic> data) {
  print('Updated file: ${file.path}');
  file.writeAsStringSync(json.encode(data));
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
  final filePath = '$fhirDirectory/primitive_types/enums/$enumFileName';

  final enumFile = File(filePath);
  if (!enumFile.existsSync()) {
    enumFile.createSync(recursive: true);
  }

  enumFile.writeAsStringSync(enumString);
}

void writePrimitiveTypes(String enumString) {
  const filePath = '$fhirDirectory/primitive_types/primitive_types.dart';

  final enumFile = File(filePath);
  if (!enumFile.existsSync()) {
    enumFile.createSync(recursive: true);
  }
  var primitiveFile = """
library fhir_primitives;

/// imports
import 'dart:convert';
import 'dart:typed_data';
import 'package:fhir_r4/fhir_r4.dart';
import 'package:uuid/uuid.dart';
import 'package:xml/xml.dart';
import 'package:yaml/yaml.dart';

/// primitive types
part 'base64binary.dart';
part 'boolean.dart';
part 'canonical.dart';
part 'code_enum.dart';
part 'code.dart';
part 'comparator.dart';
part 'date.dart';
part 'date_time.dart';
part 'date_time_base.dart';
part 'decimal.dart';
part 'extended_duration.dart';
part 'id.dart';
part 'instant.dart';
part 'integer.dart';
part 'integer64.dart';
part 'markdown.dart';
part 'number.dart';
part 'oid.dart';
part 'positive_int.dart';
part 'primitive_type.dart';
part 'string.dart';
part 'time.dart';
part 'unsigned_int.dart';
part 'uri.dart';
part 'url.dart';
part 'uuid.dart';
part 'xhtml.dart';


  /// enums
  """;

  enumFile.writeAsStringSync('$primitiveFile$enumString');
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
