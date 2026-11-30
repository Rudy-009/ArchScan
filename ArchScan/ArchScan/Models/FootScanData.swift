import Foundation

// MARK: - Foot Side

enum FootSide: String, Codable, CaseIterable, Identifiable {
    case left = "왼발"
    case right = "오른발"

    var id: String { rawValue }
}

// MARK: - Foot Measurement

struct FootMeasurement: Codable, Equatable {
    var side: FootSide
    var archHeight: Float      // mm (보조 참고값 — LiDAR 표면 측정으로 방사선 기준 18mm와 직접 비교 불가)
    var archHeightIndex: Float // AHI (주 지표, 정상 기준: 0.31 이상 — Butler et al. 2008)
    var chippauxIndex: Float   // CSI % (주 지표, 정상 기준: 45% 이하 — Chippaux-Smirak 성인 기준)
    var footLength: Float      // mm
    var footWidth: Float       // mm

    // MARK: - 3D 시각화용 (옵셔널)
    var scanPoints: [SIMD3<Float>]? // 스캔 포인트 클라우드 (월드 좌표, 단위: m)
    var floorY: Float?              // 바닥면 Y값 (m)

    // Codable: SIMD3<Float>는 기본 Codable이 아니므로 수동 구현
    enum CodingKeys: String, CodingKey {
        case side, archHeight, archHeightIndex, chippauxIndex, footLength, footWidth
        case scanPoints, floorY
    }

    init(side: FootSide, archHeight: Float, archHeightIndex: Float, chippauxIndex: Float, footLength: Float, footWidth: Float, scanPoints: [SIMD3<Float>]? = nil, floorY: Float? = nil) {
        self.side = side
        self.archHeight = archHeight
        self.archHeightIndex = archHeightIndex
        self.chippauxIndex = chippauxIndex
        self.footLength = footLength
        self.footWidth = footWidth
        self.scanPoints = scanPoints
        self.floorY = floorY
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        side = try c.decode(FootSide.self, forKey: .side)
        archHeight = try c.decode(Float.self, forKey: .archHeight)
        archHeightIndex = try c.decode(Float.self, forKey: .archHeightIndex)
        chippauxIndex = try c.decode(Float.self, forKey: .chippauxIndex)
        footLength = try c.decode(Float.self, forKey: .footLength)
        footWidth = try c.decode(Float.self, forKey: .footWidth)
        floorY = try c.decodeIfPresent(Float.self, forKey: .floorY)
        if let raw = try c.decodeIfPresent([[Float]].self, forKey: .scanPoints) {
            scanPoints = raw.map { SIMD3<Float>($0[0], $0[1], $0[2]) }
        } else {
            scanPoints = nil
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(side, forKey: .side)
        try c.encode(archHeight, forKey: .archHeight)
        try c.encode(archHeightIndex, forKey: .archHeightIndex)
        try c.encode(chippauxIndex, forKey: .chippauxIndex)
        try c.encode(footLength, forKey: .footLength)
        try c.encode(footWidth, forKey: .footWidth)
        try c.encodeIfPresent(floorY, forKey: .floorY)
        if let pts = scanPoints {
            let raw = pts.map { [$0.x, $0.y, $0.z] }
            try c.encode(raw, forKey: .scanPoints)
        }
    }

    static func == (lhs: FootMeasurement, rhs: FootMeasurement) -> Bool {
        lhs.side == rhs.side &&
        lhs.archHeight == rhs.archHeight &&
        lhs.archHeightIndex == rhs.archHeightIndex &&
        lhs.chippauxIndex == rhs.chippauxIndex &&
        lhs.footLength == rhs.footLength &&
        lhs.footWidth == rhs.footWidth
    }
}

extension FootMeasurement {
    /// 기본 샘플 측정값 — 왼발 (테스트 및 미리보기용)
    static var sampleLeft: FootMeasurement {
        FootMeasurement(
            side: .left,
            archHeight: 14.2,
            archHeightIndex: 0.28,
            chippauxIndex: 52.0,
            footLength: 260.0,
            footWidth: 95.0
        )
    }

    /// 기본 샘플 측정값 — 오른발 (테스트 및 미리보기용)
    static var sampleRight: FootMeasurement {
        FootMeasurement(
            side: .right,
            archHeight: 16.8,
            archHeightIndex: 0.32,
            chippauxIndex: 41.0,
            footLength: 258.0,
            footWidth: 93.0
        )
    }

    /// 하위 호환을 위한 단일 샘플 (왼발 기본)
    static var sample: FootMeasurement { sampleLeft }

    /// 정상 범위 기준값
    static let normalArchHeight: Float = 18.0       // mm 이상 (보조 참고 — Younger 2005 방사선 기준)
    static let normalAHI: Float = 0.31              // 이상 (주 지표 — Butler 2008)
    static let normalCSI: Float = 45.0              // % 이하 (주 지표 — Chippaux-Smirak 성인 기준)
}

// MARK: - Bilateral Result

struct BilateralResult: Equatable {
    var left: FootMeasurement
    var right: FootMeasurement
    var leftLevel: FlatFootLevel
    var rightLevel: FlatFootLevel
    var leftScore: Float
    var rightScore: Float
    var overallLevel: FlatFootLevel  // 양발 중 더 심한 쪽 기준
    var overallScore: Float          // 양발 평균 점수
    var isAsymmetric: Bool           // |leftScore - rightScore| > 15이면 true
}

extension BilateralResult {
    static var sample: BilateralResult {
        FlatFootClassifier.classifyBilateral(
            left: .sampleLeft,
            right: .sampleRight
        )
    }
}
