#!/usr/bin/env bash
# 소스 없이 sbom/bom.json 하나만 컨테이너에 넣어 Trivy로 취약점 조회 → out/trivy.json
set -euo pipefail
cd "$(dirname "$0")/.."
TRIVY_VERSION="${TRIVY_VERSION:-0.58.1}"

mkdir -p out
docker run --rm \
  -v "$PWD/sbom:/sbom:ro" \
  -v "$PWD/.trivycache:/root/.cache" \
  "aquasec/trivy:${TRIVY_VERSION}" \
  sbom --scanners vuln -q --format json /sbom/bom.json > out/trivy.json

python3 - <<'PY'
import json, collections
r = json.load(open("out/trivy.json"))
vs = [v for res in r.get("Results", []) for v in (res.get("Vulnerabilities") or [])]
cnt = collections.Counter(v["Severity"] for v in vs)
for s in ["CRITICAL", "HIGH", "MEDIUM", "LOW", "UNKNOWN"]:
    if cnt[s]:
        print(f"{s:9} {cnt[s]}")
print(f"{'TOTAL':9} {len(vs)}")
print()
for v in vs:
    if v["VulnerabilityID"] == "CVE-2022-22965":
        print(f"CVE-2022-22965  {v['PkgName']} {v['InstalledVersion']} -> fixed {v['FixedVersion']}")
PY
