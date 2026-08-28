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
/// Types whose Dart class name is prefixed because Dart reserves the word.
const _renamedTypes = {'Group', 'Endpoint', 'List'};

FhirField? resolveSimplePath(String path) {
  final segments = path.split('.');
  if (segments.isEmpty) return null;

  // The map keys Group, Endpoint and List by their Dart class names, because
  // Dart reserves those words. Search expressions name them as FHIR does, so
  // the leading segment has to be mapped or nothing under those three
  // resolves — which silently produced uncompilable accessors for them.
  String? currentType = _renamedTypes.contains(segments[0])
      ? 'Fhir' + segments[0]
      : segments[0];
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
