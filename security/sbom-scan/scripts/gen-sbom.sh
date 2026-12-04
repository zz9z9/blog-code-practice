#!/usr/bin/env bash
# 런타임 의존성으로 CycloneDX SBOM 생성 → sbom/bom.json
set -euo pipefail
cd "$(dirname "$0")/.."

mvn -q org.cyclonedx:cyclonedx-maven-plugin:2.9.1:makeAggregateBom \
  -DoutputFormat=json -DincludeTestScope=false

mkdir -p sbom
cp target/bom.json sbom/bom.json

python3 - <<'PY'
import json
b = json.load(open("sbom/bom.json"))
print(f"{b['bomFormat']} {b['specVersion']}, components={len(b['components'])}")
for c in b["components"][:5]:
    print("  " + c["purl"])
print("  ...")
PY
