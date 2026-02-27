# ArchScan 스캔 파이프라인 개선 계획

## 현재 문제점

1. **측정 시간이 너무 짧다** — 3초 타임아웃, 포인트 50~200개 수준
2. **발등(top-down) 측정의 한계** — 아치 아래 공간(clearance)을 측정할 수 없음
3. **스캔 결과 시각화 없음** — 실제 포인트 클라우드를 보여주지 않음

---

## 개선안

### 1. 측정 시간: 3초 → 12~15초, 품질 기반 완료

- 최소 스캔 시간: **8초**
- 목표 포인트 밀도: **2,000개 이상**
- 완료 조건: `(포인트 >= 2000 AND confidence >= 0.85 AND elapsed >= 8s) OR elapsed >= 15s`
- 신뢰도 게이지에 실시간 포인트 수 표시

### 2. 측정 방법: 발등(top-down) → 발 안쪽 측면(medial side) 스캔

- 발 안쪽(medial side)에서 30~60° 각도로 iPad를 향하게 함
- LiDAR가 바닥면 + 발 옆면 + 아치 아래 공간을 캡처
- 아치 높이(arch clearance)를 직접 측정 가능

**측면 스캔 알고리즘:**
1. 발 안쪽에서 ~30° 각도로 iPad 향하기
2. LiDAR가 바닥 + 발 하면 + 아치 공간 캡처
3. 발 길이 방향 5mm strip 슬라이싱
4. 각 strip에서 바닥~발 하면 gap = arch clearance
5. 40-60% 구간 max clearance = arch height

### 3. 스캔 결과 시각화: 실제 3D 포인트 클라우드 표시

- 스캔 완료 후 실제 포인트 클라우드를 3D로 표시
- 발 바닥면을 보여주기
- 높이가 높은 곳은 파란색 계열, 바닥에 닿는 곳일 수록 붉은색 계열로 표시
- 

---

## 변경되는 앱 흐름

```
현재:  왼발 스캔(3s) → 오른발 스캔(3s) → 분석(3s) → 결과

개선:  왼발 상단 스캔(12s) -> 사용자에게 iPad를 기울이라고 지시 -> 사용자가 start 누름 -> 왼발 측면 스캔(12s) -> 사용자에게 왼발 측정이 끝났다고 알려줌 + 오른발을 준비하라고 알려주기 -> 사용자가 start 누름
      → 오른발 스캔(12s) -> 사용자에게 iPad를 기울이라고 지시 -> 사용자가 start 누름 -> 오른발 측면 스캔(12s) → 분석(3s) → 결과
```

총 소요: ~90초 (3분 제약 충족)

---

## 구현 순서

### Step 1: FootScanData.swift — 데이터 모델 확장
- [ ] `ScanPhase` enum 추가: `.topDown`, `.medialSide`
- [ ] `FootMeasurement`에 `topDownPoints: [SIMD3<Float>]`, `medialPoints: [SIMD3<Float>]`, `floorY: Float` 추가
- [ ] `FootValidationResult` enum 추가 (valid, tooSmall, tooLarge, insufficientData)

### Step 2: LiDARScanner.swift — 2단계 스캔 오케스트레이터
- [ ] `currentPhase: ScanPhase` Published 프로퍼티 추가
- [ ] Phase별 앵커 분리 저장: `topDownAnchors`, `medialAnchors`
- [ ] 타임아웃 12s → 15s, 최소 8s로 변경
- [ ] 포인트 밀도 기반 신뢰도 (목표 2000+)
- [ ] 카메라 각도 검증: top-down(|pitch + π/2| < 20°), medial(30~60° 범위)
- [ ] `startPhase(_ phase:)` — 사용자가 start 누를 때 호출
- [ ] `completeCurrentPhase()` — phase 완료 시 데이터 저장 + 상태 전환
- [ ] Phase 1(top-down) 완료 → `.waitingForMedial` 상태로 전환 (사용자 대기)
- [ ] Phase 2(medial) 완료 → `.footCompleted` 상태로 전환

### Step 3: FootDetector.swift — Phase별 포인트 추출 + 노이즈 제거
- [ ] `extractTopDownPoints(from:floorY:)` — 기존 로직 (바닥 위 0~150mm)
- [ ] `extractMedialPoints(from:floorY:)` — 측면 스캔용 (바닥~발 하면 포인트 포함)
- [ ] PCA 기반 발 장축 방향 정렬 (`computeFootOrientation`, `alignPoints`)
- [ ] `validateFootSize(from:)` — 발 크기 검증
- [ ] **Statistical Outlier Removal (SOR)**: K-nearest neighbor 평균 거리 기반 노이즈 포인트 제거
- [ ] **DBSCAN 클러스터링**: 밀도 기반 군집화 → 가장 큰 클러스터만 발로 채택, 나머지 버림

### Step 4: MeshAnalyzer.swift — 2단계 통합 분석
- [ ] `analyzeTopDown(points:floorY:)` — 발 길이, 발 폭, CSI 계산
- [ ] `analyzeMedial(points:floorY:footBounds:)` — arch clearance 직접 측정
  - 5mm strip 슬라이싱 → 각 strip에서 바닥~발 하면 gap 측정
  - 40-60% 구간 max gap = arch height
- [ ] `combineMeasurement(topDown:medial:)` — 두 Phase 결과 합산하여 최종 FootMeasurement 생성
- [ ] Phase별 신뢰도 추정: `estimateConfidence(points:phase:)`

### Step 5: ScanView.swift — 2단계 스캔 UI
- [ ] Phase별 안내 화면 분리:
  - top-down: "발 위 30cm에서 아래로 향해주세요" + 발 윤곽 가이드
  - medial: "발 안쪽에서 30~60° 각도로 기울여주세요" + 각도 가이드 그래픽
- [ ] Phase 전환 안내 화면: "iPad를 기울여주세요" + start 버튼
- [ ] 발 전환 안내 화면: "왼발 측정 완료! 오른발을 준비하세요" + start 버튼
- [ ] 실시간 포인트 수 + 신뢰도 게이지
- [ ] 카메라 각도 유효성 표시 (유효: 초록, 무효: 빨강 + 안내)

### Step 6: ScanResultView.swift — 3D 높이맵 시각화 (새 파일)
- [ ] 2단계 스캔 데이터(topDown + medial)를 합쳐서 발 바닥면 재구성
- [ ] 높이 기반 컬러맵: 높은 곳(아치) = 파란색, 바닥 접촉 = 붉은색
- [ ] SceneKit/RealityKit으로 3D 렌더링, 드래그 회전 가능
- [ ] 스캔 품질 표시 (포인트 수, 커버리지)
- [ ] "다시 스캔" / "계속" 버튼

### Step 7: ContentView.swift — 전체 흐름 업데이트
- [ ] `AppScene` 확장:
  ```
  .scanLeftTop → .scanLeftMedial → .previewLeft
  → .scanRightTop → .scanRightMedial → .previewRight
  → .analyzing → .result
  ```
- [ ] 각 전환 사이에 사용자 start 버튼 대기 상태 포함
- [ ] 양발 데이터 합산 → `FlatFootClassifier.classifyBilateral()` 호출

---

## 나중에 할 일 (정확도 개선 — 지시 시 구현)

- [ ] **바닥 RANSAC 평면 피팅**: 바닥 포인트로 최소자승 평면 방정식 산출. 기울어진 바닥/카펫에서도 정확한 기준면 확보
- [ ] **Percentile 기반 측정**: arch height에 max/min 대신 95th/5th percentile 사용. 이상치 1개에 측정값 왜곡 방지
- [ ] **다중 strip CSI**: 중앙 1개 strip → 3개 strip(중앙, ±10mm) 평균. strip 폭도 ±5mm → ±10mm 확대

---

## UI 개선 (Step 8~10)

### Step 8: ResultView.swift — 3D 발 스캔 결과 추가 + 메트릭 카드 삭제

**추가:**
- `BilateralComparisonSection` 위치에 양발 3D 포인트 클라우드 뷰어 삽입
  - 왼발 / 오른발 나란히 배치 (HStack)
  - 기존 `ScanResultView`의 `PointCloudSceneView` 재활용 (private → internal로 변경)
  - 높이 기반 컬러맵: 바닥 접촉 = 빨강, 아치(높은 곳) = 파랑
  - 드래그 회전 가능 (`allowsCameraControl = true`)

**삭제:**
- `BilateralComparisonSection` 전체 제거 (Arch Height, AHI, CSI 카드 3개)
- `BilateralMetricCard`, `ComparisonDirection` struct 제거

**결과 화면 레이아웃 (위→아래):**
```
ResultHeaderView
OverallLevelSection (단계 뱃지 + 점수 + 양발 레벨 뱃지)
StageIndicatorView (그라데이션 프로그레스바)
[AsymmetryWarningView — 비대칭일 때만]
양발 3D 포인트 클라우드 (왼발 | 오른발) ← NEW
DisclaimerView
Scan Again 버튼
```

### Step 9: AnalyzingView.swift — 스피너만 남기기

**삭제:**
- `BilateralFootRotationView` (발 회전 애니메이션)
- `SingleFootRotation`, `FootMeshShape`, `Particle`, `ParticleDot`, `ParticleCloud` 등 모든 발 그래픽
- `MetricCounterRow` (수치 카운팅 애니메이션)
- `FootSideBadge`
- 모든 anim 상태 변수 (`animLeftArchHeight`, `animLeftAHI` 등)

**유지/변경:**
- 화면 중앙에 `ProgressView()` (시스템 스피너) + "Analyzing..." 텍스트
- 3.2초 후 자동 전환 (`onComplete()`) 유지
- 점 애니메이션("Analyzing...") 유지

### Step 10: ScanResultView.swift — PointCloudSceneView 공개

- `PointCloudSceneView`를 `private` → `internal`로 변경
- ResultView에서 재사용 가능하도록 접근제한자 수정

---

## 메모 / 추가 아이디어

(여기에 자유롭게 메모를 추가하세요)

