# SBOM 생성과 SBOM 기반 취약점 조회

[Security - 개발 프로세스에 보안 점검 넣기](https://zz9z9.github.io/posts/security-in-sw-dev/) 의 실습 코드.

게시글 CRUD API(`app` 모듈)를 가진 Spring Boot 2.6.4 프로젝트. Spring4Shell(CVE-2022-22965) 영향 버전을 일부러 골랐다.

```
sbom-scan/
├── pom.xml          aggregator (Boot 2.6.4 parent)
├── app/             게시글 API (web, validation, data-jpa, h2)
│   └── posts.http   요청 예시
├── scripts/
│   ├── gen-sbom.sh  CycloneDX SBOM 생성 → sbom/bom.json
│   ├── scan-sbom.sh    sbom/ 만 Trivy 컨테이너에 넣고 스캔 → out/trivy.json
│   └── scan-compare.sh 스캔 대상(소스, jar, SBOM)을 바꿔 가며 스캔 비교
└── sbom/bom.json    생성된 SBOM
```

## 필요한 것

- Maven, JDK 11+
- Docker (Trivy를 컨테이너로 실행)

## 실행

```bash
# 앱 실행 (http://localhost:8080/posts)
mvn -q package -DskipTests && java -jar app/target/app-0.0.1.jar

# 1. CycloneDX SBOM 생성 → sbom/bom.json
./scripts/gen-sbom.sh

# 2. 소스 없이 sbom/bom.json 하나만 Trivy로 스캔 → out/trivy.json
./scripts/scan-sbom.sh

# 3. 스캔 대상별 비교 (jar, SBOM이 먼저 있어야 함)
./scripts/scan-compare.sh
```

## 결과 (2026-12-04, CycloneDX Maven Plugin 2.9.1, Trivy 0.58.1)

```
CycloneDX 1.6, components=63

CRITICAL  16
HIGH      54
MEDIUM    47
LOW       13
TOTAL     130

CVE-2022-22965  org.springframework:spring-beans 5.3.16 -> fixed 5.2.20.RELEASE, 5.3.18
```

스캔 대상별 비교 (패키지 수에는 자기 모듈 포함):

```
대상            패키지    취약점
source          6      0     ← Maven Central 429로 parent pom을 못 받아 버전 미확정
source-m2      74    131     ← 로컬 ~/.m2로 해석. 테스트 의존성 포함
jar            56    129     ← 스타터(spring-boot-starter-*) 빠짐
sbom           64    130
```

`source` 결과는 Maven Central 접근 상태에 따라 달라진다. 취약점 수는 조회 시점의 DB에 따라 달라진다.
