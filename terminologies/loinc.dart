// // ignore_for_file: avoid_print

// import 'dart:convert';
// import 'dart:io';
// import 'package:archive/archive_io.dart';
// import 'package:fhir_r4/fhir_r4.dart' as fhir;

// const extractPath = 'lib/terminologies/loinc';
// const loincZipPath = 'lib/terminologies/Loinc_2.78.zip';
// const loincFilePath = 'lib/terminologies/loinc/LoincTable/Loinc.csv';

// Future<void> processLoincData() async {
//   // Step 1: Extract LOINC zip
//   await extractLoincZip();

//   // Step 2: Parse LOINC data
//   final loincData = await extractLoincData(loincFilePath);

//   // Step 3: Generate FHIR CodeSystem for LOINC
//   final loincCodeSystem = generateLoincCodeSystem(loincData);

//   // Step 4: Save the CodeSystem as JSON or upload to server
//   await saveLoincCodeSystemAsJson(loincCodeSystem);

//   removeLoincFiles();
// }

// void removeLoincFiles() {
//   final loincDir = Directory(extractPath);
//   if (loincDir.existsSync()) {
//     loincDir.deleteSync(recursive: true);
//     print('LOINC files removed');
//   }
// }

// Future<void> extractLoincZip() async {
//   final loincFile = File(loincZipPath);
//   if (loincFile.existsSync()) {
//     await extractFileToDisk(loincZipPath, extractPath);
//     print('LOINC zip extracted to $extractPath');
//   } else {
//     print('LOINC zip file does not exist');
//   }
// }

// Future<List<Map<String, String>>> extractLoincData(String filePath) async {
//   final file = File(filePath);
//   final loincData = <Map<String, String>>[];

//   await file
//       .openRead()
//       .transform(utf8.decoder)
//       .transform(const LineSplitter())
//       .skip(1) // Skip header
//       .forEach((line) {
//     final fields = line.split(',');
//     loincData.add({
//       'loincCode': fields[0], // LOINC code
//       'component': fields[1], // Component
//       'property': fields[2], // Property
//       'scale': fields[3], // Scale
//       'class': fields[4], // Class
//     });
//   });

//   return loincData;
// }

// fhir.CodeSystem generateLoincCodeSystem(List<Map<String, String>> loincData) {
//   final loincConcepts = loincData.map((data) {
//     return fhir.CodeSystemConcept(
//       code: fhir.FhirCode(data['loincCode']),
//       display: fhir.FhirString(data['component']),
//       property: [
//         fhir.CodeSystemProperty1(
//           code: fhir.FhirCode('property'),
//           valueString: fhir.FhirString(data['property']),
//         ),
//         fhir.CodeSystemProperty1(
//           code: fhir.FhirCode('scale'),
//           valueString: fhir.FhirString(data['scale']),
//         ),
//         fhir.CodeSystemProperty1(
//           code: fhir.FhirCode('class'),
//           valueString: fhir.FhirString(data['class']),
//         ),
//       ],
//     );
//   }).toList();

//   return fhir.CodeSystem(
//     id: 'loinc'.toFhirString,
//     name: fhir.FhirString('LOINC'),
//     status: fhir.PublicationStatus.active,
//     content: fhir.CodeSystemContentMode.complete,
//     concept: loincConcepts,
//     version: fhir.FhirString('2.78'),
//     publisher: fhir.FhirString('Regenstrief Institute, Inc.'),
//   );
// }

// Future<void> saveLoincCodeSystemAsJson(fhir.CodeSystem loincCodeSystem) async {
//   const jsonFilePath = '../fhir_ant/assets/loinc_codesystem.json';
//   final jsonFile = File(jsonFilePath);

//   final jsonContent = loincCodeSystem.toJson();
//   jsonFile.writeAsStringSync(jsonEncode(jsonContent));
//   print('LOINC CodeSystem saved as JSON at $jsonFilePath');
// }
