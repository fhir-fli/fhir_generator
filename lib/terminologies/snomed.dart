// import 'dart:convert';
// import 'dart:io';

// import 'package:archive/archive_io.dart';
// import 'package:fhir_r4/fhir_r4.dart' as fhir;

// // Define the correct file paths for GPS and US edition
// const extractPath = 'lib/terminologies';
// const gpsPath = 'lib/terminologies/SnomedCT_GPS_PRODUCTION_20231130T120000Z';
// const usPath =
//     'lib/terminologies/SnomedCT_ManagedServiceUS_PRODUCTION_US1000124_20240901T120000Z';

// // File paths for GPS and US Edition data
// const gpsConceptFilePath =
//     '$gpsPath/Snapshot/Refset/Content/der2_Refset_GPSSimpleSnapshot_INT_20230731.txt';
// const usConceptFilePath =
//     '$usPath/Snapshot/Terminology/sct2_Concept_Snapshot_US1000124_20240901.txt';
// const usDescriptionFilePath =
//     '$usPath/Snapshot/Terminology/sct2_Description_Snapshot-en_US1000124_20240901.txt';
// const outputCsvPath = 'lib/terminologies/snomed_gps_with_us_descriptions.csv';
// const outputJsonPath = '../fhir_ant/assets/snomed_codesystem.json';

// Future<void> processSnomedGps() async {
//   await _extractFiles();
//   // Step 1: Extract the GPS concepts
//   final gpsConcepts = await _extractGpsConcepts(gpsConceptFilePath);
//   if (gpsConcepts.isEmpty) {
//     return;
//   }

//   // Step 2: Cross-reference the GPS concepts with US descriptions and other
//   // details
//   final enrichedData = await _enrichGpsWithUsDescriptions(
//     gpsConcepts,
//     usConceptFilePath,
//     usDescriptionFilePath,
//   );
//   if (enrichedData.isEmpty) {
//     return;
//   }

//   // Step 3: Write the enriched data to CSV
//   await _writeToCsv(enrichedData, outputCsvPath);

//   // Step 4: Create FHIR CodeSystem from enriched data
//   final codeSystem = _createFhirCodeSystem(enrichedData);

//   // Step 5: Write the CodeSystem to JSON file
//   await _writeCodeSystemToJson(codeSystem, outputJsonPath);

//   _removeDirectories();
// }

// Future<void> _extractFiles() async {
//   final usFile = File('$usPath.zip');
//   final gpsFile = File('$gpsPath.zip');
//   if (usFile.existsSync()) {
//     await extractFileToDisk('$usPath.zip', extractPath);
//   }
//   if (gpsFile.existsSync()) {
//     await extractFileToDisk('$gpsPath.zip', extractPath);
//   }
// }

// void _removeDirectories() {
//   final usDir = Directory(usPath);
//   if (usDir.existsSync()) {
//     usDir.deleteSync(recursive: true);
//   }
//   final gpsDir = Directory(gpsPath);
//   if (gpsDir.existsSync()) {
//     gpsDir.deleteSync(recursive: true);
//   }
// }

// // Extract GPS concept IDs
// Future<Set<String>> _extractGpsConcepts(String filePath) async {
//   final file = File(filePath);
//   final gpsConcepts = <String>{};

//   await file
//       .openRead()
//       .transform(utf8.decoder)
//       .transform(const LineSplitter())
//       .skip(1) // Skip header
//       .forEach((line) {
//     final fields = line.split('\t');
//     if (fields.length >= 6) {
//       gpsConcepts.add(fields[5].trim()); // Add referencedComponentId
//     }
//   });

//   return gpsConcepts;
// }

// // Cross-reference GPS concepts with US SNOMED CT descriptions and extract
// // other details
// Future<Set<Map<String, String>>> _enrichGpsWithUsDescriptions(
//   Set<String> gpsConcepts,
//   String conceptFilePath,
//   String descriptionFilePath,
// ) async {
//   final conceptFile = File(conceptFilePath);
//   final descriptionFile = File(descriptionFilePath);
//   final enrichedData = <Map<String, String>>{};

//   // Map concept ID to its details (active status, moduleId, effectiveTime,
//   // definitionStatus)
//   final conceptDetails = <String, Map<String, String>>{};

//   // Load the concept details (active, moduleId, effectiveTime,
//   // definitionStatus)
//   await conceptFile
//       .openRead()
//       .transform(utf8.decoder)
//       .transform(const LineSplitter())
//       .skip(1) // Skip header
//       .forEach((line) {
//     final fields = line.split('\t');
//     if (fields.length >= 5) {
//       final conceptId = fields[0].trim(); // First column is conceptId
//       final effectiveTime = fields[1].trim(); // Second column is effectiveTime
//       final active = fields[2].trim(); // Third column is active
//       final moduleId = fields[3].trim(); // Fourth column is moduleId
//       final definitionStatusId =
//           fields[4].trim(); // Fifth column is definitionStatusId

//       if (gpsConcepts.contains(conceptId)) {
//         conceptDetails[conceptId] = {
//           'effectiveTime': effectiveTime,
//           'active': active == '1' ? 'true' : 'false',
//           'moduleId': moduleId,
//           'definitionStatus': definitionStatusId == '900000000000073002'
//               ? 'Fully Defined'
//               : 'Primitive',
//         };
//       }
//     }
//   });

//   // Cross-reference the descriptions with the GPS concepts
//   await descriptionFile
//       .openRead()
//       .transform(utf8.decoder)
//       .transform(const LineSplitter())
//       .skip(1) // Skip header
//       .forEach((line) {
//     final fields = line.split('\t');
//     if (fields.length >= 8) {
//       final conceptId = fields[4].trim(); // Fifth field is conceptId
//       final term = fields[7].trim(); // Eighth field is the term
//       final active = fields[2]; // Third field is the active status
//       final typeId = fields[6]; // Seventh field is the description typeId

//       // Only include active preferred terms
//       if (conceptDetails.containsKey(conceptId) &&
//           active == '1' &&
//           typeId == '900000000000013009') {
//         enrichedData.add({
//           'conceptId': conceptId,
//           'term': term,
//           'effectiveTime': conceptDetails[conceptId]?['effectiveTime'] ?? '',
//           'active': conceptDetails[conceptId]?['active'] ?? '',
//           'moduleId': conceptDetails[conceptId]?['moduleId'] ?? '',
//           'definitionStatus':
//               conceptDetails[conceptId]?['definitionStatus'] ?? '',
//         });
//       }
//     }
//   });

//   return enrichedData;
// }

// // Write the enriched data to a CSV
// Future<void> _writeToCsv(
//   Set<Map<String, String>> enrichedData,
//   String outputCsvPath,
// ) async {
//   final outputFile = File(outputCsvPath);
//   final sink = outputFile.openWrite()

//     // Write CSV header
//     ..write('conceptId,term,effectiveTime,active,moduleId,definitionStatus\n');

//   // Write each enriched row
//   for (final data in enrichedData) {
//     sink.write(
//       '${data['conceptId']},${data['term']},${data['effectiveTime']},'
//       '${data['active']},${data['moduleId']},${data['definitionStatus']}\n',
//     );
//   }

//   await sink.flush();
//   await sink.close(); // Ensure file is properly closed after writing
// }

// fhir.CodeSystem _createFhirCodeSystem(Set<Map<String, String>> enrichedData) {
//   final concepts = enrichedData.map((data) {
//     return fhir.CodeSystemConcept(
//       code: fhir.FhirCode(data['conceptId'] ?? ''),
//       display: fhir.FhirString(data['term']),
//       property: [
//         fhir.CodeSystemProperty1(
//           code: fhir.FhirCode('active'),
//           valueBoolean: fhir.FhirBoolean(data['active'] == 'true'),
//         ),
//         fhir.CodeSystemProperty1(
//           code: fhir.FhirCode('definitionStatus'),
//           valueString: fhir.FhirString(data['definitionStatus']),
//         ),
//       ],
//     );
//   }).toList();

//   return fhir.CodeSystem(
//     id: fhir.FhirString('snomed-ct'),
//     url: fhir.FhirUri('http://snomed.info/sct'),
//     version: fhir.FhirString(
//         '20240901',), // Version based on your SNOMED data release
//     name: fhir.FhirString('SNOMED CT US Edition'),
//     status: fhir.PublicationStatus.active,
//     content: fhir.CodeSystemContentMode.complete,
//     concept: concepts,
//   );
// }

// Future<void> _writeCodeSystemToJson(
//   fhir.CodeSystem codeSystem,
//   String outputFilePath,
// ) async {
//   final jsonString = jsonEncode(codeSystem.toJson());
//   final file = File(outputFilePath);
//   await file.writeAsString(jsonString);
// }
