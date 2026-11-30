#!/bin/bash
# Gate every Dart package of one FHIR version monorepo against the local
# core: pub get, format check, analyze, full test suite. One line per step is
# appended to <out>/gate_<version>.txt as it finishes; full output per step
# goes to <out>/<version>_<package>_<step>.txt.
#
# fhir_rN_validation has no checked-in override, so it would test the pub.dev
# core; this script writes a temporary pubspec_overrides.yaml (gitignored)
# pointing it at the local core and path binding, and removes it at the end.
#
# Usage: gate_family_version.sh <r4|r5|r6> <out_dir>
v=$1
out=$2
repo=/home/grey/dev/fhir/fhir_$v
log=$out/gate_$v.txt
: > "$log"
val=$repo/packages/fhir_${v}_validation
made_override=0
if [ ! -f "$val/pubspec_overrides.yaml" ]; then
  printf 'dependency_overrides:\n  fhir_%s:\n    path: %s/packages/fhir_%s\n  fhir_%s_path:\n    path: %s/packages/fhir_%s_path\n' \
    "$v" "$repo" "$v" "$v" "$repo" "$v" > "$val/pubspec_overrides.yaml"
  made_override=1
fi
for p in "$repo"/packages/*/; do
  name=$(basename "$p")
  case "$name" in *_demo) echo "$name SKIP flutter demo" >> "$log"; continue ;; esac
  cd "$p" || continue
  dart pub get > "$out/${v}_${name}_pubget.txt" 2>&1
  echo "$name pubget $?" >> "$log"
  dart format --output=none --set-exit-if-changed . > "$out/${v}_${name}_format.txt" 2>&1
  echo "$name format $?" >> "$log"
  dart analyze > "$out/${v}_${name}_analyze.txt" 2>&1
  echo "$name analyze $?" >> "$log"
  if [ -d test ]; then
    s=$(date +%s)
    # Packages that depend on the Flutter SDK test with flutter_test.
    if grep -q 'sdk: flutter' pubspec.yaml; then
      flutter test > "$out/${v}_${name}_test.txt" 2>&1
    else
      dart test > "$out/${v}_${name}_test.txt" 2>&1
    fi
    rc=$?
    last=$(tr '\r' '\n' < "$out/${v}_${name}_test.txt" | grep -E '^[0-9]+:[0-9]+ \+' | tail -n 1)
    echo "$name test $rc secs $(( $(date +%s) - s )) :: $last" >> "$log"
  else
    echo "$name test NONE" >> "$log"
  fi
done
if [ $made_override = 1 ]; then
  rm "$val/pubspec_overrides.yaml"
  (cd "$val" && dart pub get > /dev/null 2>&1)
fi
echo "DONE $v" >> "$log"
