/// Runtime FHIR field metadata used by the generator.
///
/// This mirrors the [FhirField] class and [fhirFieldMap] that get generated
/// into the output packages (e.g., `fhir_r4/lib/src/utils/fhir_field_map.dart`),
/// but this version lives in the generator itself for use during code generation.

/// A single FHIR field descriptor.
class FhirField {
  const FhirField(this.isList, this.type);
  final bool isList;
  final String type;
}

/// Runtime field map populated during [classesFromStructureDefinitions].
///
/// Keys are FHIR type names (e.g., "Patient", "Identifier"), values are
/// maps of field name → [FhirField].
final Map<String, Map<String, FhirField>> fhirFieldMap =
    <String, Map<String, FhirField>>{};

/// Resolves a dot-separated FHIR path to its terminal [FhirField].
///
/// For example, `resolveSimplePath('Patient.identifier')` returns the
/// FhirField for the `identifier` field on Patient.
FhirField? resolveSimplePath(String path) {
  final segments = path.split('.');
  if (segments.isEmpty) return null;

  String? currentType = segments[0];
  FhirField? lastField;

  for (int i = 1; i < segments.length; i++) {
    if (currentType == null) return null;
    final typeFields = fhirFieldMap[currentType];
    if (typeFields == null) return null;

    lastField = typeFields[segments[i]];
    if (lastField == null) return null;
    currentType = lastField.type;
  }

  return lastField;
}
