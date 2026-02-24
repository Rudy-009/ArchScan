# ArchScan — CLAUDE.md

## 프로젝트 개요

**앱 이름:** ArchScan  
**서브타이틀:** Scan. Understand. Walk Better.  
**플랫폼:** iPadOS (Swift Playgrounds 4.6 / Xcode 26)  
**목적:** Swift Student Challenge 2026 제출용 앱 플레이그라운드  
**핵심 기능:** iPad Pro LiDAR 센서로 발을 3D 스캔하여 평발 여부를 정밀 자가진단

---

## 기술 제약 (Swift Student Challenge 필수 요건)

- 형식: `.swiftpm` 단일 파일 (ZIP 압축 제출)
- 최대 용량: **25MB 이하**
- 네트워크: **오프라인 완전 작동** (인터넷 연결 불가)
- 체험 시간: **3분 이내 완료 가능**
- 실행 환경: Swift Playgrounds 4.6 또는 Xcode 26 이상
- LiDAR 필수 기기: iPad Pro 2020 이상 (심사위원 기기 기준)

---

## 앱 흐름 (5개 Scene, 총 3분)

```
[00:00] Scene 1 — 온보딩
[00:20] Scene 2 — LiDAR 발 스캔
[01:10] Scene 3 — 분석 중 (전환 애니메이션)
[01:20] Scene 4 — 진단 결과
[02:10] Scene 5 — 결과 상세 리포트
```

---

## 프로젝트 구조

```
ArchScan/
├── App/
│   └── ArchScanApp.swift             # @main 진입점, AppScene 상태 관리
├── Views/
│   ├── ContentView.swift             # Scene 라우터
│   ├── OnboardingView.swift          # Scene 1
│   ├── ScanView.swift                # Scene 2 (ARView 포함)
│   ├── AnalyzingView.swift           # Scene 3
│   ├── ResultView.swift              # Scene 4
│   └── ReportView.swift              # Scene 5
├── ARKit/
│   ├── LiDARScanner.swift            # ARKit 세션 관리
│   ├── MeshAnalyzer.swift            # 포인트 클라우드 분석
│   └── FootDetector.swift            # 발 영역 추출
├── Models/
│   ├── FootScanData.swift            # 측정 데이터 구조체
│   ├── FlatFootLevel.swift           # 평발 단계 열거형
│   └── FlatFootClassifier.swift      # Core ML + 규칙 기반 분류
├── ML/
│   └── ArchScanClassifier.mlmodel    # Create ML로 학습한 분류 모델
└── Utils/
    └── MeasurementCalculator.swift   # 수치 정규화 유틸리티
```

---

## Scene별 상세 명세

### Scene 1 — 온보딩 (`OnboardingView`)

**레이아웃:**
- 중앙 상단: 발 아치 라인이 그려지는 드로잉 애니메이션 (`TrimmedPath`, duration 1.5초)
- 앱 이름: "ArchScan" (SF Pro Rounded Bold, 36pt)
- 서브타이틀: "Scan. Understand. Walk Better."
- 통계 문구: "전 세계 인구의 20~30%는 평발이지만, 대부분 자신이 평발인지 모릅니다."
- CTA 버튼: "내 발 검사하기 →" (Primary `#4A90D9`)

---

### Scene 2 — LiDAR 발 스캔 (`ScanView`)

**레이아웃:**
- 전체 화면 `ARView` (카메라 라이브 뷰)
- AR 오버레이:
  - 발 모양 흰색 점선 가이드라인
  - 포인트 클라우드 파티클 효과 (파란 점들이 발 위로 퍼지는 시각 효과)
  - 실시간 신뢰도 게이지 바
- 안내 문구: "아이패드를 발 30cm 위에서 수평으로 향해주세요"
- **자동 스캔 시작:** 발이 가이드라인 안에 들어오면 버튼 없이 자동 시작
- **스캔 완료 조건:** 신뢰도 90% 이상 또는 3초 경과 시 자동 완료

---

### Scene 3 — 분석 중 (`AnalyzingView`)

**레이아웃:**
- 3D 발 메시 모델 회전 애니메이션 (RealityKit)
- 포인트 클라우드 → 메시로 변환되는 시각 효과
- 측정값 카운팅 애니메이션 (0에서 실측값으로 올라가는 효과):
  - `arch_height:  0.0 → 14.2 mm`
  - `AHI:          0.00 → 0.28`
  - `CSI:          0% → 52%`
- "Core ML 분석 중..." 텍스트
- 분석 완료 시 자동으로 Scene 4 전환

---

### Scene 4 — 진단 결과 (`ResultView`)

**레이아웃:**
- 상단: "측정 완료 ✓"
- 내 발 3D 메시 vs 정상 발 3D 모델 나란히 비교 (RealityKit)
- 단계 표시 인디케이터: `정상 ●──────────○ 심각` (현재 위치 강조)
- 평발 단계명 + 단계 색상 뱃지 (크게 표시)
- 핵심 수치 3개 (측정값 + 정상 기준값 나란히 표시):
  - 아치 높이: `14.2mm` vs 기준 `18mm↑`
  - AHI: `0.28` vs 기준 `0.31↑`
  - CSI: `52%` vs 기준 `45%↓`
- "상세 리포트 보기 →" 버튼

**평발 단계 기준 및 색상:**
| 단계 | 종합 점수 | 색상 |
|------|-----------|------|
| 정상 | 70점 이상 | `#5EC98A` |
| 경도 평발 | 50~69점 | `#F5A623` |
| 중등도 평발 | 30~49점 | `#E07B23` |
| 심각 평발 | 30점 미만 | `#E05C5C` |

---

### Scene 5 — 결과 상세 리포트 (`ReportView`)

**레이아웃:**

**섹션 1 — 지표별 상세 분석 (Swift Charts)**
- 아치 높이 / AHI / CSI 각각을 개별 카드로 표시
- 각 카드 구성:
  - 지표 이름 + 한 줄 설명 ("발의 굴곡 높이를 직접 측정한 값")
  - 가로 막대 그래프: 정상 범위를 회색 배경으로 표시, 내 수치를 단계 색상으로 표시
  - 수치 텍스트: `내 값 14.2mm / 정상 18mm 이상`

**섹션 2 — 인터랙티브 발 단면도**
- SwiftUI `Canvas` + `Path`로 발 단면도 렌더링
- 정상 아치 곡선(회색 점선)과 내 아치 곡선(단계 색상 실선)을 겹쳐서 비교
- 발뒤꿈치 / 아치 / 발볼 / 발가락 부위 탭 시 팝오버로 설명 표시

**섹션 3 — 진단 요약 카드**
- 발 유형 + 단계 색상 뱃지
- 아치 높이 / AHI / CSI 수치 최종 정리
- ⚠️ 면책 문구: "이 결과는 참고용이며, 정확한 진단은 전문의와 상담하세요."
- "다시 검사하기" 버튼

---

## 핵심 데이터 모델

### `FootScanData.swift`
```swift
struct FootMeasurement {
    var archHeight: Float      // mm (정상 기준: 18mm 이상)
    var archHeightIndex: Float // AHI (정상 기준: 0.31 이상)
    var chippauxIndex: Float   // CSI % (정상 기준: 45% 이하)
    var footLength: Float      // mm
    var footWidth: Float       // mm
}
```

### `FlatFootLevel.swift`
```swift
enum FlatFootLevel: String, CaseIterable {
    case normal   = "정상"
    case mild     = "경도 평발"
    case moderate = "중등도 평발"
    case severe   = "심각 평발"
}
// color, description 프로퍼티 포함
```

### `AppScene` (ContentView 내부)
```swift
enum AppScene {
    case onboarding
    case scanning
    case analyzing
    case result
    case report
}
```

---

## LiDAR 구현 명세

### ARKit 세션 설정 (`LiDARScanner.swift`)
```swift
let config = ARWorldTrackingConfiguration()
config.sceneReconstruction = .meshWithClassification  // LiDAR 메시 재구성
config.planeDetection = [.horizontal]                 // 바닥면 기준점 감지
config.frameSemantics = [.sceneDepth, .smoothedSceneDepth]
```

### 발 메시 추출 흐름
1. `ARSessionDelegate.session(_:didUpdate:)` 에서 `ARMeshAnchor` 수집
2. 각 앵커의 버텍스를 월드 좌표로 변환 (`anchor.transform * localVertex`)
3. `ARPlaneAnchor`로 감지한 바닥면 Y값 기준으로 발 영역 포인트 필터링
4. 바닥면 위 `0~150mm` 범위 포인트만 추출

### 아치 높이 계산 알고리즘 (`MeshAnalyzer.swift`)
```
1. 전체 포인트에서 Y 최솟값 = 바닥면 (floorY)
2. 발 길이 방향(X축) 40%~60% 구간 포인트 추출 (발 중간부 = 아치 위치)
3. 해당 구간 최대 Y값 = archY
4. archHeight = (archY - floorY) × 1000  // m → mm 변환
```

### AHI 계산
```
AHI = archHeight(m) / footLength(m)
정상 기준: 0.31 이상
```

### CSI 계산
```
CSI = (midFootWidth / maxFootWidth) × 100
midFootWidth: 발 Z축 중간 지점 ±5mm 슬라이스의 폭
maxFootWidth: 발 전체 최대 폭
정상 기준: 45% 이하
```

---

## 분류 알고리즘 (`FlatFootClassifier.swift`)

### Core ML 우선, 규칙 기반 Fallback
```
1순위: ArchScanClassifier.mlmodel (Core ML)
2순위: 규칙 기반 가중 점수 계산 (아래)
```

### 규칙 기반 점수 계산
```
archScore = min((archHeight / 18.0) × 100, 100)      // 가중치 40%
ahiScore  = min((AHI / 0.31) × 100, 100)             // 가중치 40%
csiScore  = max(100 - ((CSI - 45) / 30 × 100), 0)   // 가중치 20%

totalScore = archScore×0.4 + ahiScore×0.4 + csiScore×0.2

70 이상   → 정상
50 ~ 69  → 경도 평발
30 ~ 49  → 중등도 평발
30 미만  → 심각 평발
```

### Core ML 모델 학습 방법
- 도구: **Apple Create ML** → Tabular Classification
- 입력 피처: `arch_height`, `AHI`, `CSI`
- 라벨: `normal` / `mild` / `moderate` / `severe`
- 학습 데이터: 의학 논문 기반 수치 + 직접 수집 데이터 CSV
- 출력: `ArchScanClassifier.mlmodel` → Xcode 드래그앤드롭 탑재

---

## 디자인 시스템

### 색상
```
Primary:    #4A90D9  (블루 — 신뢰, 의료)
Accent:     #5EC98A  (민트 그린 — 정상)
Warning:    #F5A623  (웜 오렌지 — 경도)
Caution:    #E07B23  (딥 오렌지 — 중등도)
Danger:     #E05C5C  (소프트 레드 — 심각)
Background: #F8F9FB  (오프화이트)
Text:       #1C2B3A  (다크 네이비)
```

### 타이포그래피
```
제목:  SF Pro Rounded Bold
본문:  SF Pro Text Regular
수치:  SF Mono  (측정값 신뢰감 강조)
```

### 공통 컴포넌트
- `PrimaryButton`: 둥근 모서리(12pt), Primary 색상, 그림자
- `MetricCard`: 수치 + 라벨 카드, 배경 흰색, 그림자
- `StageIndicator`: 정상~심각 단계 슬라이더형 인디케이터
- `NormalRangeBar`: Swift Charts 기반, 정상 범위 대비 내 수치 막대 시각화

---

## Apple 기술 스택

| 기술 | 용도 |
|------|------|
| **ARKit** | LiDAR 세션, `ARMeshAnchor`, `ARPlaneAnchor` |
| **RealityKit** | 발 3D 메시 렌더링, 정상 발과 나란히 비교 |
| **Core ML** | 평발 분류 모델 추론 |
| **Create ML** | 모델 학습 (개발 시) |
| **SwiftUI** | 전체 UI 및 애니메이션 |
| **Swift Charts** | 3가지 지표 정상 범위 대비 시각화 |

---

## 구현 시 주의사항

1. **LiDAR 미지원 기기 처리:** `ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)` 체크 후 미지원 시 안내 메시지 표시
2. **25MB 제한:** 3D 에셋 최소화, 애니메이션은 SwiftUI 네이티브 우선
3. **오프라인 작동:** 모든 리소스(mlmodel, 텍스트) 로컬 번들 포함
4. **카메라 권한:** `NSCameraUsageDescription` Info.plist 설정 필수
5. **의료 면책 조항:** Scene 4와 Scene 5 양쪽에 전문의 상담 권장 문구 필수

---

## 개발 우선순위

```
Priority 1 (Must Have)
├── LiDAR 스캔 + 아치 높이 / AHI / CSI 측정
├── 규칙 기반 평발 4단계 분류
└── 5개 Scene 전체 UI

Priority 2 (Should Have)
├── Core ML 모델 탑재
├── 발 3D 메시 시각화 (RealityKit)
└── Swift Charts 정상 범위 비교 그래프

Priority 3 (Nice to Have)
├── 내 발 3D vs 정상 발 나란히 비교
├── 인터랙티브 발 단면도
└── 다크 모드 지원
```

---

## 파일 생성 순서

아래 순서대로 파일 생성 (의존성 순서 준수):

1. `FlatFootLevel.swift`
2. `FootScanData.swift`
3. `MeasurementCalculator.swift`
4. `FlatFootClassifier.swift`
5. `FootDetector.swift`
6. `MeshAnalyzer.swift`
7. `LiDARScanner.swift`
8. `ArchScanApp.swift`
9. `ContentView.swift`
10. `OnboardingView.swift`
11. `ScanView.swift`
12. `AnalyzingView.swift`
13. `ResultView.swift`
14. `ReportView.swift`

🌐 외부 검색 및 URL 분석 지침 (Gemini CLI 활용)

Claude의 기본 검색 도구 대신 이미 설치된 Gemini CLI를 사용하여 토큰 소모를 최소화하고 최신 정보를 가져옵니다.

검색 수행 방식: * 웹 검색, 특정 URL 내용 분석, 혹은 최신 라이브러리 정보가 필요할 때 Claude Code의 기본 Search 도구를 사용하지 마십시오.

대신 터미널에서 gemini "[질문 및 URL]" 명령어를 직접 실행하여 결과를 얻으십시오.

명령어 실행 예시:

일반 검색: gemini "SwiftUI의 최신 NavigationStack 모범 사례에 대해 검색하고 요약해줘"

URL 분석: gemini "이 페이지의 내용을 분석해서 핵심 API 사양만 알려줘: [URL]"

데이터 최적화:

Gemini CLI의 출력 결과 중 현재 작업에 꼭 필요한 정보만 추출하여 컨텍스트에 반영하십시오.

가져온 데이터가 너무 길어 컨텍스트가 비대해졌다고 판단되면 즉시 /compact 명령어를 실행하여 대화를 요약하십시오.

우선순위:

공식 문서 확인 > Gemini CLI 검색 > Claude 내부 지식 순으로 신뢰하되, 외부 데이터 유입 시 반드시 Gemini CLI를 거치도록 합니다.