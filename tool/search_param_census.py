#!/usr/bin/env python3
"""Which declared search parameters the generated extractor does not index.

For one FHIR version: every (base, code) pair declared in the published
search-parameters.json (inside fhir_<v>/definitions.json.zip) that has an
expression, against the `searchName: '<code>'` rows inside that base's
`case fhir.<Base> _:` block of the generated
fhir_<v>_db/lib/src/search/search_parameters.dart. A warning printed at
regen is a proxy; this reads the artefact the store actually runs.

    python3 tool/search_param_census.py r5

Writes tool/search_param_census_<v>.tsv (the missing pairs, and the
counts in its first line) as it goes, and prints the missing pairs. Bases Resource
and DomainResource are reported separately: _id, _lastUpdated and the
other common parameters are columns and query-time handling, not index
rows (fhirant-search-indexing-gap memory, 2026-08-27).
"""
import io
import json
import re
import sys
import zipfile
from pathlib import Path

here = Path(__file__).resolve().parent.parent
v = sys.argv[1]
zip_path = here / f"fhir_{v}" / "definitions.json.zip"
generated = (
    here.parent / f"fhir_{v}" / "packages" / f"fhir_{v}_db" / "lib" / "src"
    / "search" / "search_parameters.dart"
)
out_path = here / "tool" / f"search_param_census_{v}.tsv"

with zipfile.ZipFile(zip_path) as z:
    # R4's zip nests the files under definitions.json/, R5 and R6 do not.
    member = next(n for n in z.namelist() if n.endswith("search-parameters.json"))
    bundle = json.load(io.TextIOWrapper(z.open(member), "utf-8"))

text = generated.read_text()
# case-sensitive on purpose: Dart source, `case fhir.Patient _:`
blocks = re.split(r"\n    case fhir\.(\w+) _:", text)
emitted = {}
for i in range(1, len(blocks), 2):
    base, body = blocks[i], blocks[i + 1]
    emitted.setdefault(base, set()).update(
        re.findall(r"searchName: '([^']+)'", body)
    )

# Dart reserves these three names; the generated blocks use the prefixed
# class (`case fhir.FhirList _:`), the definitions the FHIR name.
renamed = {"Group", "Endpoint", "List"}


def emitted_for(base):
    return emitted.get("Fhir" + base if base in renamed else base, set())


common = {"Resource", "DomainResource"}


def bases_of(sp):
    # R6 ballot resources (ClinicalAssessment, DeviceAlert, ...) declare
    # base Resource with expressions written `ClinicalAssessment.x`; the
    # generator indexes them under the expression's own head. Walk the
    # union's heads and keep a genuinely common parameter as Resource.
    out = []
    for base in sp.get("base", []):
        if base not in common:
            out.append(base)
            continue
        heads = {
            re.sub(r"^\(+", "", frag.strip()).split(".")[0]
            for frag in sp["expression"].split("|")
        }
        heads = {h for h in heads if re.fullmatch(r"[A-Z]\w+", h)}
        out.extend(sorted(heads - common) or [base])
    return out


missing, common_missing = [], []
declared = 0
with open(out_path, "w") as fh:
    fh.write("base\tcode\ttype\tstatus\texpression\n")
    for entry in bundle["entry"]:
        sp = entry["resource"]
        expr = sp.get("expression")
        if not expr:
            continue
        for base in bases_of(sp):
            declared += 1
            if sp["code"] in emitted_for(base):
                continue
            status = "common" if base in common else "missing"
            fh.write(f"{base}\t{sp['code']}\t{sp['type']}\t{status}\t{expr}\n")
            fh.flush()
            (common_missing if base in common else missing).append(
                (base, sp["code"], sp["type"], expr)
            )
    summary = (f"[{v}] declared pairs {declared}, missing {len(missing)} "
               f"(+{len(common_missing)} on Resource/DomainResource), "
               f"emitted rows {sum(len(s) for s in emitted.values())}")
    fh.write(f"# {summary}\n")
print(summary, flush=True)
for base, code, typ, expr in missing:
    print(f"  {base}.{code} ({typ}): {expr}", flush=True)
for base, code, typ, expr in common_missing:
    print(f"  common {base}.{code} ({typ}): {expr}", flush=True)
