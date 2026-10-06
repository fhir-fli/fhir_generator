/// Runtime FHIR field metadata used by the generator.
///
/// This mirrors the [FhirField] class and [fhirFieldMap] that get generated
/// into the output packages (e.g., `fhir_r4/lib/src/utils/fhir_field_map.dart`),
/// but this version lives in the generator itself for use during code
/// generation.
library;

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

/// Splits a FHIRPath-shaped search expression on `.` outside parentheses
/// and quotes: `CareTeam.extension('http://hl7.org/x').value` is three
/// segments, not the six a plain split makes of the URL's dots.
List<String> splitPath(String path) {
  final segments = <String>[];
  var depth = 0;
  var quote = false;
  var start = 0;
  for (var i = 0; i < path.length; i++) {
    final c = path[i];
    if (c == "'") quote = !quote;
    if (quote) continue;
    if (c == '(') depth++;
    if (c == ')') depth--;
    if (c == '.' && depth == 0) {
      segments.add(path.substring(start, i));
      start = i + 1;
    }
  }
  segments.add(path.substring(start));
  return segments;
}

FhirField? resolveSimplePath(String path) {
  final segments = splitPath(path);
  if (segments.isEmpty) return null;

  // The map keys Group, Endpoint and List by their Dart class names, because
  // Dart reserves those words. Search expressions name them as FHIR does, so
  // the leading segment has to be mapped or nothing under those three
  // resolves — which silently produced uncompilable accessors for them.
  String? currentType =
      _renamedTypes.contains(segments[0]) ? 'Fhir${segments[0]}' : segments[0];
  FhirField? lastField;

  for (var i = 1; i < segments.length; i++) {
    // A where() filter keeps the element's type and cardinality; only its
    // membership changes. Seen through, so a member after a filter
    // (`item.where(extension('u').exists()).answer.value.ofType(Reference)`,
    // R5 QuestionnaireResponse item-subject) resolves like one without it.
    if (segments[i].startsWith('where(')) continue;
    if (currentType == null) return null;
    final typeFields = fhirFieldMap[currentType];
    if (typeFields == null) return null;

    lastField = typeFields[segments[i]];
    if (lastField == null) return null;
    currentType = lastField.type;
  }

  return lastField;
}
