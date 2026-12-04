#!/usr/bin/env bash
# 같은 프로젝트를 스캔 대상만 바꿔 Trivy로 스캔해 비교
#   source    : 소스 폴더 (pom.xml 선언만). parent, 전이 의존성 pom은 Trivy가 Maven Central에서 받아 온다
#   source-m2 : 위와 같되 로컬 ~/.m2를 주고 오프라인으로 해석
#   jar    : 빌드된 실행 jar
#   sbom   : sbom/bom.json
# 사전 준비: mvn -q package -DskipTests && ./scripts/gen-sbom.sh
set -euo pipefail
cd "$(dirname "$0")/.."
TRIVY_VERSION="${TRIVY_VERSION:-0.58.1}"
WORK="out/compare"
rm -rf "$WORK" && mkdir -p "$WORK/source" "$WORK/jar"

# 소스: target, sbom 등 빌드 결과물을 뺀 순수 소스만
rsync -a --exclude target --exclude sbom --exclude out --exclude .trivycache ./ "$WORK/source/"
cp app/target/app-0.0.1.jar "$WORK/jar/"

trivy() {
  docker run --rm -v "$PWD/$WORK:/w:ro" -v "$PWD/sbom:/sbom:ro" -v "$PWD/.trivycache:/root/.cache" \
    ${EXTRA_MOUNT:-} "aquasec/trivy:${TRIVY_VERSION}" "$@" --scanners vuln --list-all-pkgs -q --format json
}

trivy fs     /w/source         > "$WORK/source.json"
EXTRA_MOUNT="-v $HOME/.m2:/root/.m2:ro" trivy fs --offline-scan /w/source > "$WORK/source-m2.json"
trivy rootfs /w/jar            > "$WORK/jar.json"
trivy sbom   /sbom/bom.json    > "$WORK/sbom.json"

python3 - "$WORK" <<'PY'
import json, sys
work = sys.argv[1]
print(f"{'대상':10} {'패키지':>6} {'취약점':>6}")
for name in ["source", "source-m2", "jar", "sbom"]:
    r = json.load(open(f"{work}/{name}.json"))
    # 루트 pom과 app/pom.xml이 같은 의존성을 중복 보고하므로 이름, ID 기준으로 합친다
    pkgs = {p["Name"] for res in r.get("Results", []) for p in (res.get("Packages") or [])}
    vulns = {(v["VulnerabilityID"], v["PkgName"]) for res in r.get("Results", []) for v in (res.get("Vulnerabilities") or [])}
    print(f"{name:10} {len(pkgs):>6} {len(vulns):>6}")
PY
