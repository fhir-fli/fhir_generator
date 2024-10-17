import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';

const termPath = 'lib/terminologies';
const snomedPath = '$termPath/SnomedCT_GPS_PRODUCTION_20231130T120000Z';
const snomedFullPath = '$snomedPath/Full';
const snomedTermPath = '$snomedFullPath/Terminology';
const conceptFilePath = '$snomedTermPath/sct2_Concept_GPSFull_INT_20230731.txt';
const descriptionFilePath =
    '$snomedTermPath/sct2_Description_GPSFull-en_INT_20230731.txt';
const outputCsvPath = 'snomed_subset.csv';

Future<void> etlTerminology() async {
  await extractFileToDisk(
    '$snomedPath.zip',
    termPath,
  );

  // Load active concepts from RF2 concept file
  final activeConcepts = await loadActiveConcepts(conceptFilePath);

  // Load descriptions for active concepts and write to CSV
  await loadDescriptionsAndWriteCsv(
    descriptionFilePath,
    activeConcepts,
    outputCsvPath,
  );

  print('Conversion complete. Output written to $outputCsvPath');
}

Future<Set<String>> loadActiveConcepts(String filePath) async {
  final file = File(filePath);
  final activeConcepts = <String>{};

  // Read the file line by line
  final lines =
      file.openRead().transform(utf8.decoder).transform(const LineSplitter());

  await for (final line in lines) {
    final fields = line.split('\t');
    final conceptId = fields[0]; // First field is the conceptId
    final active = fields[2]; // Third field is the active status

    if (active == '1') {
      activeConcepts.add(conceptId);
    }
  }

  return activeConcepts;
}

Future<void> loadDescriptionsAndWriteCsv(
  String descriptionFilePath,
  Set<String> activeConcepts,
  String outputCsvPath,
) async {
  final descriptionFile = File(descriptionFilePath);
  final outputCsvFile = File(outputCsvPath);
  final sink = outputCsvFile.openWrite()

    // Write CSV header
    ..write('conceptId,term,definitionStatus\n');

  // Read the description file line by line
  final lines = descriptionFile
      .openRead()
      .transform(utf8.decoder)
      .transform(const LineSplitter());

  await for (final line in lines) {
    final fields = line.split('\t');
    final conceptId = fields[4]; // Fifth field is the conceptId
    final term = fields[7]; // Eighth field is the term
    final active = fields[2]; // Third field is the active status
    final typeId = fields[6]; // Seventh field is the description typeId

    // Only use active descriptions and preferred terms
    if (activeConcepts.contains(conceptId) &&
        active == '1' &&
        typeId == '900000000000013009') {
      sink.write('$conceptId,$term,Defined\n');
    }
  }

  await sink.flush();
  await sink.close();
}
