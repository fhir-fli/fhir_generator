/// One SearchParameter resource from a definitions Bundle
/// (search-parameters.json), its shared fields read and typed once.
///
/// Four readers used to pull `entry['resource']` apart on `dynamic`, each
/// with its own casts (generate_db_search_parameters.dart three times,
/// parse_search_parameters.dart, generate_search_parameter_types.dart).
/// What a reader requires of a definition is still its own decision: every
/// field here is nullable and the reader skips or throws as it did before.
/// [json] is the whole resource for the fields only one reader needs
/// (`comparator`, `target`, `modifier`).
class SearchParameterDefinition {
  SearchParameterDefinition(this.json)
    : name = json['name'] as String?,
      code = json['code'] as String?,
      url = json['url'] as String?,
      type = json['type'] as String?,
      expression = json['expression'] as String?,
      bases = (json['base'] as List<dynamic>?)?.cast<String>().toList(),
      components =
          ((json['component'] as List<dynamic>?) ?? const <dynamic>[])
              .cast<Map<String, dynamic>>()
              .toList();

  /// The resource as decoded.
  final Map<String, dynamic> json;

  /// `SearchParameter.name`.
  final String? name;

  /// `SearchParameter.code`, the name used in a search URL.
  final String? code;

  /// `SearchParameter.url`, the canonical a composite's components cite.
  final String? url;

  /// `SearchParameter.type` as declared: string, token, reference, ...
  final String? type;

  /// `SearchParameter.expression`, the FHIRPath the parameter indexes.
  final String? expression;

  /// `SearchParameter.base`, the resource types the parameter applies to.
  final List<String>? bases;

  /// `SearchParameter.component`, empty for anything but a composite.
  final List<Map<String, dynamic>> components;
}

/// Every SearchParameter in [bundle], in file order. An entry whose resource
/// is not a SearchParameter is left out.
Iterable<SearchParameterDefinition> searchParameterDefinitions(
  Map<String, dynamic> bundle,
) sync* {
  for (final entry
      in (bundle['entry'] as List<dynamic>?) ?? const <dynamic>[]) {
    final resource = (entry as Map<String, dynamic>)['resource'];
    if (resource is! Map<String, dynamic> ||
        resource['resourceType'] != 'SearchParameter') {
      continue;
    }
    yield SearchParameterDefinition(resource);
  }
}
