extension FhirGenerate on String {
  bool get shouldGenerate {
    const excludedTypes = <String>[
      'resourcelist',
      'base64binary',
      'boolean',
      'canonical',
      'code',
      'date',
      'datetime',
      'decimal',
      'id',
      'instant',
      'integer',
      'markdown',
      'oid',
      'positiveint',
      'string',
      'time',
      'unsignedint',
      'uri',
      'url',
      'uuid',
      'xhtml',
      'resource',
      'domainresource',
      'canonicalresource',
      'metadataresource',
      'backboneelement',
      'backbonetype',
      'element',
      'moneyquantity',
      'simplequantity',
      'primitivetype',
      'base',
      'datatype',
      'integer64',
      'fhirinteger64',
      'primitivetype',
    ];
    return !excludedTypes.contains(toLowerCase());
  }

  /// Centralized type mappings for different contexts (Dart)
  static const _typeMappings = {
    'string': ['FhirString'],
    'base64binary': ['FhirBase64Binary'],
    'boolean': ['FhirBoolean'],
    'canonical': ['FhirCanonical'],
    'code': ['FhirCode'],
    'date': ['FhirDate'],
    'decimal': ['FhirDecimal'],
    'datetime': ['FhirDateTime'],
    'uri': ['FhirUri'],
    'url': ['FhirUrl'],
    'id': ['FhirId'],
    'instant': ['FhirInstant'],
    'integer': ['FhirInteger'],
    'integer64': ['FhirInteger64'],
    'markdown': ['FhirMarkdown'],
    'oid': [
      'FhirOid',
    ],
    'positiveint': [
      'FhirPositiveInt',
    ],
    'time': [
      'FhirTime',
    ],
    'unsignedint': [
      'FhirUnsignedInt',
    ],
    'uuid': [
      'FhirUuid',
    ],
    'duration': [
      'FhirDuration',
    ],
    'xhtml': [
      'FhirXhtml',
    ],
    'meta': [
      'FhirMeta',
    ],
    'expression': ['FhirExpression'],
    'list': [
      'FhirList',
    ],
    'extension': ['FhirExtension'],
    'resourceList': [
      'Resource',
    ],
    'group': [
      'FhirGroup',
    ],
    'endpoint': [
      'FhirEndpoint',
    ],
    'http://hl7.org/fhirpath/system.string': [
      'FhirString',
    ],
    'evidencevariable': ['EvidenceModelCharacteristicVariable'],
  };

  /// Helper method to retrieve the type mapping based on the provided index.
  String _getTypeMapping(String key, int index) =>
      _typeMappings[key.toLowerCase()]?[index] ?? key;

  String get resourceTypesToDart =>
      ['List', 'Group', 'Endpoint'].contains(this) ? 'Fhir$this' : this;

  String get fhirToDartTypes => _getTypeMapping(this, 0);

  bool get needsGoTimeFormat => <String>[
        'date',
        'fhirdate',
        'fhir.date',
        'datetime',
        'fhirdatetime',
        'fhir.datetime',
        'instant',
        'fhirinstant',
        'time',
        'fhirtime',
        'fhir.time',
      ].contains(toLowerCase());

  bool get needsGoString => <String>[
        'canonical',
        'fhircanonical',
        'date',
        'fhirdate',
        'fhir.date',
        'datetime',
        'fhirdatetime',
        'fhir.datetime',
        'instant',
        'fhirinstant',
        'time',
        'fhirtime',
        'fhir.time',
        'uri',
        'fhiruri',
        'fhir.uri',
        'url',
        'fhirurl',
        'uuid',
        'fhiruuid',
      ].contains(toLowerCase());

  bool get requiresToString => <String>[
        'canonical',
        'fhircanonical',
        'uri',
        'fhiruri',
        'fhir.uri',
        'url',
        'fhirurl',
        'uuid',
        'fhiruuid',
      ].contains(toLowerCase());

  bool get isDateTime => <String>[
        'date',
        'fhirdate',
        'fhir.date',
        'datetime',
        'fhirdatetime',
        'fhir.datetime',
        'instant',
        'fhirinstant',
      ].contains(toLowerCase());

  bool get inputIsString => <String>[
        'base64binary',
        'fhirbase64binary',
        'fhir.base64binary',
        'code',
        'fhircode',
        'fhir.code',
        'fhircodeenum',
        'id',
        'fhirid',
        'markdown',
        'fhirmarkdown',
        'oid',
        'fhiroid',
        'string',
        'fhirstring',
        'fhir.string',
        'time',
        'fhirtime',
        'fhir.time',
        'xhtml',
        'fhirxhtml',
        'http://hl7.org/fhirpath/system.string',
      ].contains(toLowerCase());

  bool get isPrimitiveType => <String>[
        'base64binary',
        'fhirbase64binary',
        'fhir.base64binary',
        'bool',
        'boolean',
        'fhirboolean',
        'fhir.boolean',
        'canonical',
        'fhircanonical',
        'code',
        'fhircode',
        'fhir.code',
        'fhircodeenum',
        'date',
        'fhirdate',
        'fhir.date',
        'datetime',
        'fhirdatetime',
        'fhir.datetime',
        'double',
        'decimal',
        'fhirdecimal',
        'fhir.decimal',
        'num',
        'id',
        'fhirid',
        'instant',
        'fhirinstant',
        'int',
        'integer',
        'fhirinteger',
        'fhir.integer',
        'integer64',
        'fhirinteger64',
        'markdown',
        'fhirmarkdown',
        'oid',
        'fhiroid',
        'positiveint',
        'fhirpositiveint',
        'string',
        'fhirstring',
        'fhir.string',
        'time',
        'fhirtime',
        'fhir.time',
        'unsignedint',
        'fhirunsignedint',
        'uri',
        'fhiruri',
        'fhir.uri',
        'url',
        'fhirurl',
        'uuid',
        'fhiruuid',
        'xhtml',
        'fhirxhtml',
        'http://hl7.org/fhirpath/system.string',
      ].contains(toLowerCase());

  bool get isDataType {
    return <String>[
      'address',
      'annotation',
      'attachment',
      'availability',
      'codeableconcept',
      'codeablereference',
      'coding',
      'contactdetail',
      'contactpoint',
      'contributor',
      'datarequirement',
      'expression',
      'extendedcontactdetail',
      'extension',
      'fhirextension',
      'humanname',
      'identifier',
      'meta',
      'fhirmeta',
      'monetarycomponent',
      'money',
      'narrative',
      'parameterdefinition',
      'period',
      'quantity',
      'range',
      'ratio',
      'ratiorange',
      'reference',
      'relatedartifact',
      'relativetime',
      'sampleddata',
      'signature',
      'triggerdefinition',
      'usagecontext',
      'virtualservicedetail',
    ].contains(toLowerCase());
  }

  bool get isQuantity {
    return <String>[
      'age',
      'count',
      'distance',
      'duration',
      'fhirduration',
    ].contains(toLowerCase());
  }

  bool get isBackboneType {
    return <String>[
      'dosage',
      'elementdefinition',
      'marketingstatus',
      'population',
      'prodcharacteristic',
      'productshelflife',
      'timing',
    ].contains(toLowerCase());
  }

  bool get isResource =>
      <String>['binary', 'bundle', 'parameters'].contains(toLowerCase()) ||
      isDomainResource;

  bool get isDomainResource => <String>[
        'account',
        'activitydefinition',
        'actordefinition',
        'administrableproductdefinition',
        'adverseevent',
        'allergyintolerance',
        'appointment',
        'appointmentresponse',
        'artifactassessment',
        'auditevent',
        'basic',
        'biologicallyderivedproduct',
        'biologicallyderivedproductdispense',
        'bodystructure',
        'capabilitystatement',
        'careplan',
        'careteam',
        'catalogentry',
        'chargeitem',
        'chargeitemdefinition',
        'citation',
        'claim',
        'claimresponse',
        'clinicalassessment',
        'clinicalimpression',
        'clinicalusedefinition',
        'codesystem',
        'communication',
        'communicationrequest',
        'compartmentdefinition',
        'composition',
        'conceptmap',
        'condition',
        'conditiondefinition',
        'consent',
        'contract',
        'coverage',
        'coverageeligibilityrequest',
        'coverageeligibilityresponse',
        'detectedissue',
        'device',
        'devicealert',
        'deviceassociation',
        'devicedefinition',
        'devicedispense',
        'devicemetric',
        'devicerequest',
        'deviceusage',
        'deviceusestatement',
        'diagnosticreport',
        'documentmanifest',
        'documentreference',
        'encounter',
        'encounterhistory',
        'endpoint',
        'enrollmentrequest',
        'enrollmentresponse',
        'episodeofcare',
        'eventdefinition',
        'evidence',
        'evidencereport',
        'evidencevariable',
        'examplescenario',
        'explanationofbenefit',
        'familymemberhistory',
        'flag',
        'formularyitem',
        'genomicstudy',
        'goal',
        'graphdefinition',
        'group',
        'guidanceresponse',
        'healthcareservice',
        'imagingselection',
        'imagingstudy',
        'immunization',
        'immunizationevaluation',
        'immunizationrecommendation',
        'implementationguide',
        'ingredient',
        'insuranceplan',
        'insuranceproduct',
        'inventoryitem',
        'inventoryreport',
        'invoice',
        'library',
        'linkage',
        'list',
        'location',
        'manufactureditemdefinition',
        'measure',
        'measurereport',
        'media',
        'medication',
        'medicationadministration',
        'medicationdispense',
        'medicationknowledge',
        'medicationrequest',
        'medicationstatement',
        'medicinalproductdefinition',
        'messagedefinition',
        'messageheader',
        'moleculardefinition',
        'molecularsequence',
        'namingsystem',
        'nutritionintake',
        'nutritionorder',
        'nutritionproduct',
        'observation',
        'observationdefinition',
        'operationdefinition',
        'operationoutcome',
        'organization',
        'organizationaffiliation',
        'packagedproductdefinition',
        'patient',
        'paymentnotice',
        'paymentreconciliation',
        'permission',
        'person',
        'personalrelationship',
        'plandefinition',
        'practitioner',
        'practitionerrole',
        'procedure',
        'provenance',
        'questionnaire',
        'questionnaireresponse',
        'regulatedauthorization',
        'relatedperson',
        'requestgroup',
        'requestorchestration',
        'requirements',
        'researchdefinition',
        'researchelementdefinition',
        'researchstudy',
        'researchsubject',
        'riskassessment',
        'schedule',
        'searchparameter',
        'servicerequest',
        'slot',
        'specimen',
        'specimendefinition',
        'structuredefinition',
        'structuremap',
        'subscription',
        'subscriptionstatus',
        'subscriptiontopic',
        'substance',
        'substancedefinition',
        'substancenucleicacid',
        'substancepolymer',
        'substanceprotein',
        'substancereferenceinformation',
        'substancesourcematerial',
        'supplydelivery',
        'supplyrequest',
        'task',
        'terminologycapabilities',
        'testplan',
        'testreport',
        'testscript',
        'transport',
        'valueset',
        'verificationresult',
        'visionprescription',
        'fhirlist',
        'fhirgroup',
        'fhirendpoint',
      ].contains(toLowerCase());

  bool get isCanonicalResource => <String>[
        'activitydefinition',
        'actordefinition',
        'capabilitystatement',
        'compartmentdefinition',
        'codesystem',
        'conceptmap',
        'eventdefinition',
        'examplescenario',
        'graphdefinition',
        'implementationguide',
        'library',
        'measure',
        'messagedefinition',
        'operationdefinition',
        'requirements',
        'plandefinition',
        'questionnaire',
        'searchparameter',
        'structuredefinition',
        'structuremap',
        'subscriptiontopic',
        'terminologycapabilities',
        'testplan',
        'testscript',
        'valueset',
      ].contains(toLowerCase());

  bool get isMetadataResource => <String>[
        'activitydefinition',
        'chargeitemdefinition',
        'citation',
        'codesystem',
        'conceptmap',
        'conditiondefinition',
        'eventdefinition',
        'evidence',
        'evidencereport',
        'evidencevariable',
        'library',
        'measure',
        'namingsystem',
        'observationdefinition',
        'plandefinition',
        'questionnaire',
        'specimendefinition',
        'valueset',
      ].contains(toLowerCase());

  String get fhirFieldToDartName => const <String>[
        'abstract',
        'else',
        'import',
        'show',
        'as',
        'enum',
        'in',
        'static',
        'assert',
        'export',
        'interface',
        'super',
        'async',
        'extends',
        'is',
        'switch',
        'await',
        'extension',
        'late',
        'sync',
        'break',
        'external',
        'library',
        'this',
        'case',
        'factory',
        'mixin',
        'throw',
        'catch',
        'false',
        'new',
        'true',
        'class',
        'final',
        'null',
        'try',
        'const',
        'finally',
        'on',
        'typedef',
        'continue',
        'for',
        'operator',
        'var',
        'covariant',
        'function',
        'part',
        'void',
        'default',
        'get',
        'required',
        'while',
        'deferred',
        'hide',
        'rethrow',
        'with',
        'do',
        'if',
        'return',
        'yield',
        'dynamic',
        'implements',
        'set',
      ].contains(this)
          ? '${this}_'
          : this;

  String get properFileName {
    final upperCase = RegExp('(?<!^)([A-Z])');
    final snakeCase = replaceAllMapped(upperCase, (Match match) {
      return '_${match.group(1)!.toLowerCase()}';
    });
    return snakeCase.toLowerCase();
  }

  String get capitalize {
    if (isEmpty) {
      return this;
    }
    return this[0].toUpperCase() + substring(1);
  }

  String get camelCase {
    final parts = split(RegExp('[^A-Za-z0-9]'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return '';
    }
    final camelCaseString = StringBuffer(parts.first.toLowerCase());
    for (var i = 1; i < parts.length; i++) {
      final part = parts[i];
      camelCaseString
          .write(part[0].toUpperCase() + part.substring(1).toLowerCase());
    }
    return camelCaseString.toString();
  }

  String get snakeCaseToCamelCase {
    final parts = split('_');
    if (parts.isEmpty) {
      return '';
    }
    if (parts.length == 1) {
      if (parts.first.isNotEmpty) {
        if (parts.first.length == 1) {
          return parts.first.toLowerCase();
        } else {
          return parts.first[0].toLowerCase() + parts.first.substring(1);
        }
      }
      return parts.first;
    }
    final camelCaseString = StringBuffer(parts.first.toLowerCase());
    for (var i = 1; i < parts.length; i++) {
      final part = parts[i];
      if (part.isEmpty) {
        continue;
      }
      camelCaseString
          .write(part[0].toUpperCase() + part.substring(1).toLowerCase());
    }
    return camelCaseString.toString();
  }

  // Convert a string to snake_case
  String get snakeCase {
    return replaceAllMapped(
      RegExp('([a-z0-9])([A-Z])'),
      (Match match) => '${match.group(1)}_${match.group(2)?.toLowerCase()}',
    ).toLowerCase().replaceAll('-', '_');
  }

// Helper function to convert enum value format
  String get enumValue {
    return replaceAll('-', '_').replaceAll(' ', '_').camelCase;
  }

  String get splitOffVersion {
    final lastPipeIndex = lastIndexOf('|');

    if (lastPipeIndex == -1) {
      // No version number present, return the input string as is
      return this;
    }

    // Split the base string and version
    return substring(0, lastPipeIndex);
  }

  String get upperCamelCase {
    return
        // Replace hyphens, underscores, spaces, and slashes with a space
        // (temporary)
        replaceAll(RegExp('[-_/()]'), ' ')
            // Split by space and capitalize each word
            .split(' ')
            .where((String word) => word.isNotEmpty) // Remove any empty words
            .map((String word) => word[0].toUpperCase() + word.substring(1))
            // Join back together without spaces
            .join();
  }

  String findLongestMatch(List<String> classes) {
    var longestMatch = '';
    for (final key in classes) {
      if (startsWith(key) &&
          key.length > longestMatch.length &&
          key.split('.').length < split('.').length) {
        longestMatch = key;
      }
    }
    return longestMatch;
  }

  String? fileNameFromClassName(Map<String, String> nameMap) =>
      nameMap[toLowerCase()];

  String resourceTypeIfResource(String className) =>
      this == 'type' && className == 'Resource'
          ? 'resourceType'
          : this == 'source' && className == 'Resource'
              ? 'resourceSource'
              : this;
}
