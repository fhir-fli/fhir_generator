// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

// import 'package:archive/archive_io.dart';
import 'package:fhir_generator/fhir_generator.dart';

// import 'package:path/path.dart' as path;

// Future<void> extractFhirResources(FhirVersionConfig config) async {
//   final fhirDir = Directory(config.fhirPath);

//   // Step 1: Move zip files to safety
//   final tempDir = Directory.systemTemp.createTempSync('fhir_zips');
//   final zipFiles = [
//     'definitions.json.zip',
//     'examples-json.zip',
//     'examples-ndjson.zip'
//   ];

//   for (final zipName in zipFiles) {
//     final zipFile = File(path.join(config.fhirPath, zipName));
//     if (zipFile.existsSync()) {
//       zipFile.copySync(path.join(tempDir.path, zipName));
//     }
//   }

//   // Step 2: Nuke the directory with all the broken permission files
//   if (fhirDir.existsSync()) {
//     await Process.run('rm', ['-rf', config.fhirPath]);
//   }
//   fhirDir.createSync(recursive: true);

//   // Step 3: Restore zip files
//   for (final zipName in zipFiles) {
//     final tempZip = File(path.join(tempDir.path, zipName));
//     if (tempZip.existsSync()) {
//       tempZip.copySync(path.join(config.fhirPath, zipName));
//     }
//   }

//   // Step 4: Extract each zip to its OWN subdirectory
//   final definitionsDir = path.join(config.fhirPath, 'definitions.json');
//   await extractFileToDisk(config.definitionsPathZip, definitionsDir);
//   await _fixExtractedPermissions(definitionsDir);
//   print('Definitions extracted');

//   final examplesDir = path.join(config.fhirPath, 'examples-json');
//   await extractFileToDisk(config.examplesPathZip, examplesDir);
//   await _fixExtractedPermissions(examplesDir);
//   print('Examples extracted');

//   final ndExamplesDir = path.join(config.fhirPath, 'examples-ndjson');
//   await extractFileToDisk(config.ndJsonExamplesPathZip, ndExamplesDir);
//   await _fixExtractedPermissions(ndExamplesDir);
//   print('ND Examples extracted');

//   // Schema zip should now be in the definitions directory
//   final schemaZipPath = path.join(definitionsDir, 'fhir.schema.json.zip');
//   await extractFileToDisk(schemaZipPath, config.definitionsPath);
//   await _fixExtractedPermissions(config.definitionsPath);
//   print('Schema extracted');

//   // Cleanup
//   tempDir.deleteSync(recursive: true);

//   print('Extraction complete');
//   exampleFiles(config);
//   print('Example files moved');
//   ndExampleFiles(config);
//   print('ND Example files moved');
//   fixBrokenFiles(config);
//   print('Broken files fixed');
// }

// Future<void> _fixExtractedPermissions(String dirPath) async {
//   final dir = Directory(dirPath);
//   if (!dir.existsSync()) return;

//   await Process.run('chmod', ['-R', '644', dirPath]);
//   await Process.run(
//       'find', [dirPath, '-type', 'd', '-exec', 'chmod', '755', '{}', '+']);
// }

// Future<void> extractZipWithPermissions(
//     String zipPath, String outputPath) async {
//   print(
// 'DEBUG: extractZipWithPermissions - zipPath: $zipPath, outputPath:
// $outputPath');
//   final input = InputFileStream(zipPath);
//   final archive = ZipDecoder().decodeStream(input);

//   for (final file in archive) {
//     final filePath = path.join(outputPath, path.normalize(file.name));
//     print('DEBUG: Processing file: ${file.name} -> $filePath');

//     if (!path.isWithin(
//         path.canonicalize(outputPath), path.canonicalize(filePath))) {
//       print('DEBUG: Skipping file outside output path: $filePath');
//       continue;
//     }

//     if (file.isDirectory) {
//       print('DEBUG: Creating directory: $filePath');
//       Directory(filePath).createSync(recursive: true);
//       await _setPosixPermissions(filePath, "755");
//       continue;
//     }

//     if (file.isFile) {
//       print('DEBUG: Creating file: $filePath');
//       // Create parent directory first
//       final parentDir = Directory(path.dirname(filePath));
//       if (!parentDir.existsSync()) {
//         parentDir.createSync(recursive: true);
//       }

//       // Get file content
//       final fileData = file.content as List<int>?;
//       print('DEBUG: File data length: ${fileData?.length ?? 0}');

//       if (fileData == null || fileData.isEmpty) {
//         print('DEBUG: WARNING - File data is null or empty for $filePath');
//         continue;
//       }

//       // Write file content directly using dart:io
//       try {
//         await File(filePath).writeAsBytes(fileData);
//         print('DEBUG: File written successfully: $filePath');
//       } catch (e) {
//         print('DEBUG: ERROR writing file $filePath: $e');
//         continue;
//       }

//       // Set permissions immediately after creating the file
//       await _setPosixPermissions(filePath, "644");
//     }
//   }

//   await input.close();
//   await archive.clear();
// }

// Future<void> _setPosixPermissions(String filePath, String permissions) async
// {
//   try {
//     if (Platform.isLinux || Platform.isMacOS) {
//       final result = await Process.run('chmod', [permissions, filePath]);
//       if (result.exitCode != 0) {
//         print('Failed to set permissions on $filePath: ${result.stderr}');
//         print('Exit code: ${result.exitCode}');
//       } else {
//         print('Successfully set permissions $permissions on $filePath');
//       }
//     }
//   } catch (e) {
//     print('Error setting permissions on $filePath: $e');
//   }
// }

void exampleFiles(FhirVersionConfig config) {
  final examplesDir = Directory(config.examplesPath);

  // Check if the examples directory exists
  if (!examplesDir.existsSync()) {
    print('Examples directory does not exist: ${config.examplesPath}');
    print('Checking if examples were extracted to root fhir directory...');

    // Look for JSON files in the main fhir directory instead
    final rootDir = Directory(config.fhirPath);
    final jsonFiles =
        rootDir
            .listSync()
            .where(
              (file) =>
                  file is File &&
                  file.path.endsWith('.json') &&
                  !file.path.contains('json-edge') &&
                  !file.path.contains('__MACOSX') &&
                  !file.path.endsWith('.zip'),
            )
            .toList();

    print('Found ${jsonFiles.length} JSON files in root directory');

    // Move the JSON files
    for (final file in jsonFiles) {
      final fileName = file.path.split('/').last;
      if (_isQuarantined(config, fileName)) continue;
      try {
        file.renameSync('${config.testFhirAssetsDirectory}/$fileName');
      } on FileSystemException catch (e) {
        stderr.writeln('Failed to move $fileName: $e');
        rethrow;
      }
    }
    return;
  }

  // Original logic if examples directory exists
  for (final file in examplesDir.listSync()) {
    if (file.path.endsWith('.json') &&
        !file.path.contains('json-edge') &&
        !file.path.contains('__MACOSX')) {
      final fileName = file.path.split('/').last;
      if (_isQuarantined(config, fileName)) continue;
      file.renameSync('${config.testFhirAssetsDirectory}/$fileName');
    }
  }
}

/// True when resources_test has moved [fileName] to test/quarantine (it
/// moves every example that fails to load there); such examples stay there.
bool _isQuarantined(FhirVersionConfig config, String fileName) =>
    File('${config.testDirectory}/quarantine/$fileName').existsSync();

void ndExampleFiles(FhirVersionConfig config) {
  final ndExamplesDir = Directory(config.ndJsonExamplesPath);
  for (final file in ndExamplesDir.listSync()) {
    if (file is File && file.path.endsWith('.ndjson')) {
      final fileName = file.path.split('/').last.replaceAll('.ndjson', '.json');
      final fileString = file.readAsStringSync();
      final fileStrings = fileString.split('\n');
      for (var i = 0; i < fileStrings.length; i++) {
        if (fileStrings[i].isEmpty) {
          continue;
        }
        final lineName = fileName.replaceAll('.json', '_$i.json');
        if (_isQuarantined(config, lineName)) continue;
        File(
          '${config.testFhirAssetsDirectory}/$lineName',
        ).writeAsStringSync(fileStrings[i]);
      }
    }
  }
}

void fixBrokenFiles(FhirVersionConfig config) {
  final directory = Directory(config.testFhirAssetsDirectory);

  if (!directory.existsSync()) {
    print('Directory does not exist: ${config.examplesPath}');
    return;
  }

  directory
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.json'))
      .forEach(_processFile);
}

void _processFile(File file) {
  try {
    final content = file.readAsStringSync();
    final data = json.decode(content) as Map<String, dynamic>;
    if (dropForbiddenNulls(data)) _writeUpdatedFile(file, data);

    final handler = _handlers[data['resourceType']];
    if (handler != null) {
      handler(file, data);
    }
  } on FormatException catch (e) {
    // Malformed JSON in an example file: name it and stop, as generate.sh
    // reads the exit code from nothing else.
    stderr.writeln('Failed to process file: ${file.path}, error: $e');
    rethrow;
  }
}

/// Drops null entries from arrays that are neither a `_name` array nor
/// have a `_name` sibling, and an array left empty.
///
/// hl7.org/fhir/R5/json.html (read 2026-12-25) uses null only to align a
/// repeating primitive with its `_name` array ("JSON null values are used
/// to fill out both arrays so that the id and/or extension are aligned"),
/// and says "If an element is present in the resource, it SHALL have
/// properties as defined for its type, or 1 or more extensions" and "If an
/// array has only null elements, implementations SHOULD omit it entirely".
/// The R6 ballot NDJSON has `[null]` for CodeableConcept arrays
/// (DiagnosticReport conclusionCode, ServiceRequest asNeededFor). Returns
/// true if it changed anything.
bool dropForbiddenNulls(Object? node) {
  var changed = false;
  if (node is Map<String, dynamic>) {
    for (final key in node.keys.toList()) {
      final value = node[key];
      final aligned = key.startsWith('_') || node.containsKey('_$key');
      if (value is List && !aligned && value.contains(null)) {
        value.removeWhere((e) => e == null);
        if (value.isEmpty) node.remove(key);
        changed = true;
      }
      if (node.containsKey(key) && dropForbiddenNulls(node[key])) {
        changed = true;
      }
    }
  } else if (node is List) {
    for (final e in node) {
      if (dropForbiddenNulls(e)) changed = true;
    }
  }
  return changed;
}

final Map<String, void Function(File, Map<String, dynamic>)> _handlers = {
  'SearchParameter': _handleSearchParameter,
  'CodeSystem': _handleCodeSystem,
  'ValueSet': _handleValueSet,
};

void _handleSearchParameter(File file, Map<String, dynamic> data) {
  if (!data.containsKey('base')) {
    data['base'] =
        (data['id'] as String).contains('codesystem')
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

void exportFiles(FhirVersionConfig config) {
  for (final dir in config.directories) {
    final exportFile = <String>[];
    final directory = Directory('${config.fhirDirectory}/$dir');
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
    File(
      '${config.fhirDirectory}/$dir/$dir.dart',
    ).writeAsStringSync(exportFile.join('\n'));
  }
}

void writeEnumToFile(
  String enumName,
  String enumString,
  FhirVersionConfig config,
) {
  final enumFileName = '${enumName.snakeCase}.dart';
  final filePath =
      '${config.fhirDirectory}/primitive_types/enums/$enumFileName';

  final enumFile = File(filePath);
  if (!enumFile.existsSync()) {
    enumFile.createSync(recursive: true);
  }

  enumFile.writeAsStringSync(enumString);
}

void writeBuilderEnumToFile(
  String enumName,
  String enumString,
  FhirVersionConfig config,
) {
  final enumFileName = '${enumName.snakeCase}.dart';
  final filePath =
      '${config.builderDirectory}/primitive_types/enums/$enumFileName';

  final enumFile = File(filePath);

  if (!enumFile.existsSync()) {
    enumFile.createSync(recursive: true);
  }
  enumFile.writeAsStringSync(enumString);
}

void writePrimitiveTypes(String enumString, FhirVersionConfig config) {
  final filePath =
      '${config.fhirDirectory}/primitive_types/primitive_types.dart';

  final enumFile = File(filePath);
  if (!enumFile.existsSync()) {
    enumFile.createSync(recursive: true);
  }
  final primitiveFile = """
// imports
import 'dart:convert';
import 'dart:typed_data';
import 'package:fhir_${config.version}/fhir_${config.version}.dart';
import 'package:uuid/uuid.dart';
import 'package:xml/xml.dart';
import 'package:yaml/yaml.dart';

// primitive types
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


  // enums
  """;

  enumFile.writeAsStringSync('$primitiveFile$enumString');
}

void writeBuilderPrimitiveTypes(String enumString, FhirVersionConfig config) {
  final filePath =
      '${config.builderDirectory}/primitive_types/primitive_types.dart';

  final enumFile = File(filePath);
  if (!enumFile.existsSync()) {
    enumFile.createSync(recursive: true);
  }
  final primitiveFile = """
// imports
import 'dart:convert';
import 'dart:typed_data';
import 'package:fhir_${config.version}/fhir_${config.version}.dart'
    show
        FhirBase64Binary,
        FhirBoolean,
        FhirCanonical,
        FhirCode,
        FhirDate,
        FhirDateTime,
        FhirDecimal,
        FhirId,
        FhirInstant,
        FhirInteger,
        FhirInteger64,
        FhirMarkdown,
        FhirOid,
        FhirPositiveInt,
        FhirString,
        FhirTime,
        FhirUnsignedInt,
        FhirUri,
        FhirUrl,
        FhirUuid,
        FhirXhtml,
        FhirJsonNumber,
        InvalidTypes,
        fhirJsonKeepsNumberText,
        isJsonNumberText;
import 'package:fhir_${config.version}_mapping/fhir_${config.version}_mapping.dart';
import 'package:uuid/uuid.dart';
import 'package:xml/xml.dart';
import 'package:yaml/yaml.dart';

// primitive types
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


  // enums
  """;

  enumFile.writeAsStringSync('$primitiveFile$enumString');
}

void deleteDirectories(FhirVersionConfig config) {
  final directories = <String>[
    '${config.fhirPath}/__MACOSX',
    config.definitionsPath,
    config.examplesPath,
    config.ndJsonExamplesPath,
  ];

  for (final dir in directories) {
    final directory = Directory('./$dir');
    if (directory.existsSync()) {
      try {
        directory.deleteSync(recursive: true);
      } on FileSystemException catch (e) {
        // Generating into a directory that could not be cleared would leave
        // stale files beside fresh ones.
        stderr.writeln('Error deleting $dir: $e');
        rethrow;
      }
    } else {
      // print('Directory $dir does not exist.');
    }
  }
}
