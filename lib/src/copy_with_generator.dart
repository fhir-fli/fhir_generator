// copy_with_generator.dart
// GENERATED CODE - DO NOT MODIFY BY HAND

import 'package:fhir_generator/fhir_generator.dart';

/// This function generates a copyWith helper file for all FHIR classes.
/// It returns a [String] that you can write to a .g.dart file.
StringBuffer generateCopyWithFile(
  Map<String, WritableClass> classes,
  String fileName,
  FhirVersionConfig config,
) {
  final buffer =
      StringBuffer()
        // Header comments and imports
        ..writeln('// GENERATED CODE - DO NOT MODIFY BY HAND')
        ..writeln(
          '// ignore_for_file: public_member_api_docs, sort_constructors_first',
        )
        ..writeln('// ignore_for_file: one_member_abstracts')
        ..writeln()
        ..writeln("part of '$fileName.dart';")
        ..writeln()
        // Assumes that fhirSentinel is defined in FhirBase (and so available
        // to these files)
        ..writeln('/// Using the shared fhirSentinel defined in FhirBase')
        ..writeln();

  // Generate copyWith helper classes for each WritableClass
  for (final writableClass in classes.values) {
    final className = writableClass.dartName;

    // Generate the abstract copyWith interface with fully typed parameters.
    buffer.write('abstract class \$${className}CopyWith<T> ');
    String extendsWhat;
    if (writableClass.isMetadataResource && config.hasMetadataResource) {
      extendsWhat = 'MetadataResource';
    } else if (writableClass.isCanonicalResource) {
      extendsWhat = 'CanonicalResource';
    } else if (writableClass.isDomainResource) {
      extendsWhat = 'DomainResource';
    } else if (writableClass.isResource) {
      extendsWhat = 'Resource';
    } else if (writableClass.isQuantity) {
      extendsWhat = 'Quantity';
    } else if (writableClass.isBackboneElement) {
      extendsWhat = 'BackboneElement';
    } else if (writableClass.isBackboneType) {
      extendsWhat = 'BackboneType';
    } else if (writableClass.isDataType) {
      extendsWhat = 'DataType';
    } else if (writableClass.isElement) {
      extendsWhat = 'Element';
    } else {
      extendsWhat = 'FhirBase';
    }
    buffer
      ..writeln('extends \$${extendsWhat}CopyWith<T> {')
      ..writeln('@override')
      ..write('  T call({');
    for (final field in writableClass.fields) {
      // For polymorphic fields, use the base name plus "X"
      final paramName =
          field.isPolymorphic
              ? '${field.dartName.split('X').first}X'
              : field.dartName;
      final rawType =
          field.isPolymorphic ? field.dartName.capitalize : field.dartType;
      final actualType = field.isList ? 'List<$rawType>' : rawType;

      // Use the field’s declared type (which already includes the proper ? for
      // optionality)
      buffer.write('$actualType? $paramName, ');
    }
    final inherited = _inheritedOnlyParams(writableClass, config);
    for (final name in inherited) {
      buffer.write('${_baseCopyWithParams[name]}? $name, ');
    }
    // Add FhirBase-specific field if not declared in this class.
    final hasDisallow = writableClass.fields.any(
      (f) => f.dartName == 'disallowExtensions',
    );
    if (!hasDisallow) {
      buffer.write('bool? disallowExtensions, ');
    }
    buffer
      ..writeln('});')
      ..writeln('}')
      ..writeln()
      // Generate the concrete implementation using the sentinel fhirSentinel.
      ..writeln(
        'class _\$${className}CopyWithImpl<T> implements '
        '\$${className}CopyWith<T> {',
      )
      ..writeln('  final $className _value;')
      ..writeln('  final T Function($className) _then;')
      ..writeln()
      ..writeln('  _\$${className}CopyWithImpl(this._value, this._then);')
      ..writeln()
      ..writeln('  @override')
      ..writeln('  T call({');
    for (final field in writableClass.fields) {
      final paramName =
          field.isPolymorphic
              ? '${field.dartName.split('X').first}X'
              : field.dartName;
      // Internal parameters are declared as Object? with default fhirSentinel.
      buffer.writeln('    Object? $paramName = fhirSentinel,');
    }
    // Accepted because the base copyWith declares them; this resource has no
    // such element, so the value is not used.
    for (final name in inherited) {
      buffer.writeln('    Object? $name = fhirSentinel,');
    }

    if (!hasDisallow) {
      buffer.writeln('    Object? disallowExtensions = fhirSentinel,');
    }
    buffer
      ..writeln('  }) {')
      ..writeln('    return _then(')
      ..writeln('      $className(');
    for (final field in writableClass.fields) {
      final paramName =
          field.isPolymorphic
              ? '${field.dartName.split('X').first}X'
              : field.dartName;
      final rawType =
          field.isPolymorphic ? field.dartName.capitalize : field.dartType;
      var actualType = field.isList ? 'List<$rawType>' : rawType;
      // The assignment uses identical() with fhirSentinel to determine if the
      // parameter was omitted.
      if (field.isRequired) {
        buffer.writeln(
          '        $paramName: identical($paramName, fhirSentinel) ? '
          '_value.$paramName : ($paramName as $actualType?) ?? '
          '_value.$paramName,',
        );
      } else {
        if (paramName == 'usage' && className == 'NamingSystem') {
          actualType = 'FhirMarkdown';
        }
        buffer.writeln(
          '        $paramName: identical($paramName, fhirSentinel) ? '
          '_value.$paramName : $paramName as $actualType?,',
        );
      }
    }

    if (!hasDisallow && !writableClass.isResource) {
      buffer.writeln(
        '        disallowExtensions: identical(disallowExtensions, '
        'fhirSentinel) ? _value.disallowExtensions : disallowExtensions as '
        'bool?,',
      );
    }
    buffer
      ..writeln('      ),')
      ..writeln('    );')
      ..writeln('  }')
      ..writeln('}')
      ..writeln()
      // Generate an extension on the class to expose the public copyWith
      // getter.
      ..writeln('extension ${className}CopyWithExtension on $className {')
      ..writeln(
        '  \$${className}CopyWith<$className> get copyWith => '
        '_\$${className}CopyWithImpl<$className>(this, (value) => value,);',
      )
      ..writeln('}')
      ..writeln();
  }

  return buffer;
}

/// The parameters of the CanonicalResource and MetadataResource copyWith
/// (abstract_types/canonical_resource.dart, metadata_resource.dart) beyond
/// DomainResource's, with their types.
const _baseCopyWithParams = <String, String>{
  'url': 'FhirUri',
  'version': 'FhirString',
  'status': 'PublicationStatus',
  'experimental': 'FhirBoolean',
  'date': 'FhirDateTime',
  'publisher': 'FhirString',
  'contact': 'List<ContactDetail>',
  'description': 'FhirMarkdown',
  'useContext': 'List<UsageContext>',
  'jurisdiction': 'List<CodeableConcept>',
};

/// The base copyWith parameters a class extending CanonicalResource or
/// MetadataResource must accept (a Dart override keeps every named
/// parameter) but has no element for: R4B ExampleScenario has no
/// description, R5 EvidenceReport no version, date, and so on.
List<String> _inheritedOnlyParams(
  WritableClass writableClass,
  FhirVersionConfig config,
) {
  if (!writableClass.isCanonicalResource &&
      !writableClass.extendsMetadataResource(config)) {
    return const [];
  }
  final own = writableClass.fields.map((f) => f.dartName).toSet();
  return _baseCopyWithParams.keys.where((n) => !own.contains(n)).toList();
}
