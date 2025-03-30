// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:archive/src/io/posix.dart' as posix;
import 'package:fhir_generator/fhir_generator.dart';
import 'package:path/path.dart' as path;

Future<void> extractFhirResources(FhirVersionConfig config) async {
  await extractFileToDisk(config.definitionsPathZip, config.fhirPath);
  await extractFileToDisk(config.examplesPathZip, config.fhirPath);
  await extractFileToDisk(config.ndJsonExamplesPathZip, config.fhirPath);
  await extractZipWithPermissions(config.schemaPathZip, config.definitionsPath);
  print('Extraction complete');
  _exampleFiles(config);
  print('Example files moved');
  _ndExampleFiles(config);
  print('ND Example files moved');
  _fixBrokenFiles(config);
  print('Broken files fixed');
}

Future<void> extractZipWithPermissions(
    String zipPath, String outputPath) async {
  final input = InputFileStream(zipPath);
  final archive = ZipDecoder().decodeStream(input);

  for (final file in archive) {
    final filePath = path.join(outputPath, path.normalize(file.name));

    if (!path.isWithin(
        path.canonicalize(outputPath), path.canonicalize(filePath))) {
      continue;
    }

    if (file.isDirectory) {
      Directory(filePath).createSync(recursive: true);
      continue;
    }

    if (file.isFile) {
      final output = OutputFileStream(filePath);
      try {
        file.writeContent(output);
      } catch (_) {}
      await output.close();

      // Override permissions directly using posix.chmod
      try {
        if (Platform.isLinux || Platform.isMacOS) {
          // Use dart:io to import posix.dart from the archive package
          await _setPosixPermissions(filePath, "644");
        }
      } catch (e) {
        print('Warning: Could not set permissions on $filePath: $e');
      }
    }
  }

  await input.close();
  await archive.clear();
}

Future<void> _setPosixPermissions(String filePath, String permissions) async {
  if (posix.isPosixSupported()) {
    posix.chmod(filePath, permissions);
  }
}

void _exampleFiles(FhirVersionConfig config) {
  final examplesDir = Directory(config.examplesPath);
  for (final file in examplesDir.listSync()) {
    if (file.path.endsWith('.json') &&
        !file.path.contains('json-edge') &&
        !file.path.contains('__MACOSX')) {
      final fileName = file.path.split('/').last;
      file.renameSync('${config.testFhirAssetsDirectory}/$fileName');
    }
  }
}

void _ndExampleFiles(FhirVersionConfig config) {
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
        File(
          '${config.testFhirAssetsDirectory}/${fileName.replaceAll('.json', '_$i.json')}',
        ).writeAsStringSync(fileStrings[i]);
      }
    }
  }
}

void _fixBrokenFiles(FhirVersionConfig config) {
  final directory = Directory(config.testFhirAssetsDirectory);

  if (!directory.existsSync()) {
    print('Directory does not exist: ${config.examplesPath}');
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
    File('${config.fhirDirectory}/$dir/$dir.dart')
        .writeAsStringSync(exportFile.join('\n'));
  }
}

void writeEnumToFile(
    String enumName, String enumString, FhirVersionConfig config) {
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
    String enumName, String enumString, FhirVersionConfig config) {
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
  var primitiveFile = """
// imports
import 'dart:convert';
import 'dart:typed_data';
import 'package:fhir_r4/fhir_r4.dart';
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
  var primitiveFile = """
// imports
import 'dart:convert';
import 'dart:typed_data';
import 'package:fhir_r4/fhir_r4.dart'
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
        InvalidTypes;
import 'package:fhir_r4_utils/fhir_r4_utils.dart';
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
      } catch (e) {
        // print('Error deleting $dir: $e');
      }
    } else {
      // print('Directory $dir does not exist.');
    }
  }
}
