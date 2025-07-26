#!/bin/bash

version="r5"  # No spaces around the '=' sign

# Clean up any existing extracted files but keep zip files
cd "fhir_$version" || exit 1
find . -type f ! -name "*.zip" -delete
find . -type d ! -name "." -exec rm -rf {} + 2>/dev/null || true

# Extract definitions with flattening
echo "Extracting definitions..."
unzip -q definitions.json.zip -d temp_definitions/
if [ -d "temp_definitions/definitions.json" ]; then
    mv temp_definitions/definitions.json ./
    rm -rf temp_definitions
else
    mv temp_definitions definitions.json
fi
chmod -R 755 definitions.json/

# Extract examples with flattening
echo "Extracting examples..."
unzip -q examples-json.zip -d temp_examples/
if [ -d "temp_examples/examples-json" ]; then
    mv temp_examples/examples-json ./
    rm -rf temp_examples
else
    mv temp_examples examples-json
fi
chmod -R 755 examples-json/

# Extract ndjson examples with flattening
echo "Extracting ndjson examples..."
unzip -q examples-ndjson.zip -d temp_ndjson/
if [ -d "temp_ndjson/examples-ndjson" ]; then
    mv temp_ndjson/examples-ndjson ./
    rm -rf temp_ndjson
else
    mv temp_ndjson examples-ndjson
fi
chmod -R 755 examples-ndjson/

# Extract schema if it exists in definitions
if [ -f "definitions.json/fhir.schema.json.zip" ]; then
    echo "Extracting schema..."
    unzip -q definitions.json/fhir.schema.json.zip -d definitions.json/
    chmod -R 755 definitions.json/
fi

cd ..

echo "Running Dart generator..."
dart lib/main.dart "$version"

cd "../fhir_$version" || exit 1
dart format . > /dev/null 2>&1
dart fix --apply
dart format . > /dev/null 2>&1
