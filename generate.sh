#!/bin/bash

version="r5"  # No spaces around the '=' sign

dart lib/main.dart "$version"  # Use quotes around variables to avoid issues with spaces

cd "../fhir_$version" || exit 1  # Use || exit to handle directory change errors
dart format . > /dev/null

# cd ../fhir_ant || exit 1
# dart format . > /dev/null

# cd ../fhir_generator || exit 1  # Handle errors for directory change
