import 'package:fhir_generator/fhir_generator.dart';

class Generator {
  final Map<String, String> nameMap = {};
  final Map<String, Map<String, dynamic>> codesAndVS = {};
  final Set<String> valueSets = {};

  void addCodesAndVs(Map<String, Map<String, dynamic>> newCodesAndVs) {
    codesAndVS.addAll(newCodesAndVs);
  }

  void addNames(Map<String, String> newNames) {
    nameMap.addAll(newNames);
  }
}

class WritableClass {
  WritableClass({
    required this.className,
    required this.classPath,
    required this.comment,
  });

  final String className;
  String get dartName =>
      className == 'EvidenceVariable' && isResource
          ? 'EvidenceVariable'
          : className.fhirToDartTypes;

  final String classPath;
  bool get isBaseClass => classPath.split('.').length == 1;
  String get baseClass => classPath.split('.').first;
  final String comment;
  final List<Field> fields = [];
  bool get isResource => baseClass.isResource && isBaseClass;
  bool get isDomainResource => baseClass.isDomainResource && isBaseClass;
  bool get isCanonicalResource => baseClass.isCanonicalResource && isBaseClass;
  bool get isMetadataResource => baseClass.isMetadataResource && isBaseClass;

  /// Whether this class extends the MetadataResource base: only versions
  /// that have one (R5 on). In R4B a resource on the metadata list extends
  /// DomainResource or CanonicalResource and keeps its own cardinalities.
  bool extendsMetadataResource(FhirVersionConfig config) =>
      isMetadataResource && config.hasMetadataResource;
  bool get isDataType => baseClass.isDataType && isBaseClass;
  bool get isQuantity => baseClass.isQuantity && isBaseClass;
  bool get isBackboneType => baseClass.isBackboneType && isBaseClass;
  bool get isBackboneElement =>
      (baseClass.isResource || baseClass.isDomainResource) && !isBaseClass;
  bool get isElement =>
      (baseClass.isDataType ||
          baseClass.isQuantity ||
          baseClass.isBackboneType) &&
      !isBaseClass;

  void addField(Field field) {
    field.setSuperField(this);
    fields.add(field);
  }

  String extendsClause(FhirVersionConfig config) =>
      isDataType
          ? 'extends DataType'
          : isQuantity
          ? 'extends Quantity'
          : isBackboneType
          ? 'extends BackboneType'
          : isBackboneElement
          ? 'extends BackboneElement'
          : extendsMetadataResource(config)
          ? 'extends MetadataResource'
          : isCanonicalResource
          ? 'extends CanonicalResource'
          : isDomainResource
          ? 'extends DomainResource'
          : isResource
          ? 'extends Resource'
          : isElement
          ? 'extends Element'
          : '';
}

class Field {
  Field({
    required this.fhirName,
    required this.fhirType,
    required this.path,
    required this.comment,
    required this.isList,
    required this.isRequired,
    required this.needsElement,
    required this.isEnum,
    this.isComplex = false,
    this.isPolymorphic = false,
    required this.config,
  });

  final String fhirName;
  String get dartName => fhirName.fhirFieldToDartName;

  /// The field's name in a mapping builder: [dartName], with a trailing
  /// underscore when it would clash with a method the builder base classes
  /// declare (fhir_rN_mapping builders/abstract_types). R6
  /// MolecularDefinition...genomeAssembly.build clashes with build(); no
  /// R4B or R5 element does (census of profiles-resources/types.json).
  String get builderName =>
      _builderBaseMethods.contains(dartName) ? '${dartName}_' : dartName;

  static const _builderBaseMethods = {
    'addAnnotation',
    'addExtension',
    'addModifierExtension',
    'build',
    'clearUserData',
    'clone',
    'compareDeep',
    'compareDeepBases',
    'compareDeepStrings',
    'copy',
    'copyWith',
    'createProperty',
    'equalsDeep',
    'equalsShallow',
    'fromJsonString',
    'fromYaml',
    'getChildByName',
    'getChildrenByName',
    'getExtensionFirstRep',
    'getExtensionsByUrl',
    'getModifierExtensionFirstRep',
    'getModifierExtensionsByUrl',
    'getProperty',
    'getUserData',
    'getUserInt',
    'getUserString',
    'hasExtension',
    'hasExtensionByUrl',
    'hasFormatComment',
    'hasModifierExtension',
    'hasType',
    'hasUserData',
    'hasValues',
    'isEmpty',
    'jsonDecode',
    'listChildrenNames',
    'newId',
    'newIdIfNoId',
    'prettyPrint',
    'removeAnnotations',
    'removeExtension',
    'removeModifierExtension',
    'resourceFromJson',
    'resourceTypeToString',
    'setChildByName',
    'setChildrenByName',
    'setProperty',
    'setUserData',
    'toJson',
    'toJsonString',
    'toYaml',
    'typeByElementName',
    'updateMeta',
    'updateVersion',
    'writeNotNull',
  };
  String fhirType;
  String get dartType => fhirType.fhirToDartTypes;
  final String comment;
  final String path;
  bool needsElement;
  final bool isList;
  final bool isRequired;
  final bool isEnum;
  bool isPolymorphic;
  final List<String> polymorphicTypes = <String>[];
  bool get isPrimitiveType => fhirType.isPrimitiveType;
  bool isSuper = false;
  final bool isComplex;
  final FhirVersionConfig config;

  void setSuperField(WritableClass writableClass) {
    isSuper = isSuperField(writableClass, config);
    // A field the base class declares takes the base's type. R6
    // MetadataResource.usage is markdown while R6 NamingSystem.usage is
    // string (profiles-resources.json); NamingSystem extends
    // MetadataResource here, so its usage is the base's FhirMarkdown.
    if (isSuper &&
        writableClass.extendsMetadataResource(config) &&
        _metadataResourceTypes[fhirName] != null) {
      fhirType = _metadataResourceTypes[fhirName]!;
    }
  }

  /// MetadataResource element types (R6) that an implementing resource
  /// declares with another type.
  static const _metadataResourceTypes = {'usage': 'markdown'};

  bool isSuperField(WritableClass writableClass, FhirVersionConfig config) {
    if (writableClass.isMetadataResource && config.hasMetadataResource) {
      // Super fields for MetadataResource
      return <String>[
        'id',
        'meta',
        'implicitrules',
        'implicitruleselement',
        'language',
        'languageelement',
        'text',
        'contained',
        'extension',
        'extension_',
        'modifierextension',
        'url',
        'version',
        'status',
        'experimental',
        'date',
        'publisher',
        'contact',
        'description',
        'usecontext',
        'jurisdiction',
        if (config.metadataResourceHasUsage) 'usage',
        'approvaldate',
        'lastreviewdate',
        'effectiveperiod',
        'topic',
        'author',
        'editor',
        'reviewer',
        'endorser',
        'relatedartifact',
      ].contains(dartName.toLowerCase());
    }
    if (writableClass.isCanonicalResource) {
      // Super fields for CanonicalResource
      return <String>[
        'id',
        'meta',
        'implicitrules',
        'implicitruleselement',
        'language',
        'languageelement',
        'text',
        'contained',
        'extension',
        'extension_',
        'modifierextension',
        'url',
        'version',
        'status',
        'experimental',
        'date',
        'publisher',
        'contact',
        'description',
        'usecontext',
        'jurisdiction',
      ].contains(dartName.toLowerCase());
    } else if (writableClass.isDomainResource) {
      // Super fields for DomainResource
      return <String>[
        'id',
        'meta',
        'implicitrules',
        'implicitruleselement',
        'language',
        'languageelement',
        'text',
        'contained',
        'extension',
        'extension_',
        'modifierextension',
      ].contains(dartName.toLowerCase());
    } else if (writableClass.isResource) {
      // Super fields for Resource
      return <String>[
        'id',
        'meta',
        'implicitrules',
        'implicitruleselement',
        'language',
        'languageelement',
      ].contains(dartName.toLowerCase());
    } else if (writableClass.isBackboneType ||
        writableClass.isBackboneElement) {
      // Super fields for BackboneType && BackboneElement
      return <String>[
        'id',
        'extension',
        'extension_',
        'modifierextension',
      ].contains(dartName.toLowerCase());
    } else if (writableClass.isDataType || writableClass.isElement) {
      // Super fields for DataType
      return <String>[
        'id',
        'extension',
        'extension_',
      ].contains(dartName.toLowerCase());
    } else if (writableClass.isQuantity) {
      // Super fields for Quantity
      return <String>[
        'id',
        'extension',
        'extension_',
        'value',
        'valueelement',
        'comparator',
        'comparatorelement',
        'unit',
        'unitelement',
        'system',
        'systemelement',
        'code',
        'codeelement',
      ].contains(dartName.toLowerCase());
    }
    return false;
  }
}

class EnumValue {
  EnumValue({
    required this.code,
    required this.value,
    required this.display,
    required this.definition,
    this.system,
    this.version,
  });

  final String code;
  final String value;
  final String display;
  final String definition;

  /// The CodeSystem the code is defined in: the include's `system`, or the
  /// CodeSystem's own `url`. The generated constant used to carry the
  /// ValueSet's url as its system, which is not a code system, so a
  /// `system|code` search on the value could never match.
  final String? system;

  /// That CodeSystem's version, when its definition is at hand.
  final String? version;
}
