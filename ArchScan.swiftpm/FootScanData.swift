import Foundation

// MARK: - Foot Side

enum FootSide: String, Codable, CaseIterable, Identifiable, Sendable {
    case left = "Left"
    case right = "Right"

    var id: String { rawValue }
}

// MARK: - Foot Measurement

struct FootMeasurement: Sendable {
    var side: FootSide
    var archHeight: Float      // mm (normal: ≥ 18mm)
    var archHeightIndex: Float // AHI (normal: ≥ 0.31)
    var chippauxIndex: Float   // CSI % (normal: ≤ 45%)
    var footLength: Float      // mm
    var footWidth: Float       // mm
    var scanPoints: [SIMD3<Float>] // visualization point cloud
    var floorY: Float          // floor Y for heatmap reference
}

// MARK: - Manual Equatable (measurement values only)

extension FootMeasurement: Equatable {
    static func == (lhs: FootMeasurement, rhs: FootMeasurement) -> Bool {
        lhs.side == rhs.side &&
        lhs.archHeight == rhs.archHeight &&
        lhs.archHeightIndex == rhs.archHeightIndex &&
        lhs.chippauxIndex == rhs.chippauxIndex &&
        lhs.footLength == rhs.footLength &&
        lhs.footWidth == rhs.footWidth
    }
}

// MARK: - Manual Codable (exclude scanPoints for serialization size)

extension FootMeasurement: Codable {
    enum CodingKeys: String, CodingKey {
        case side, archHeight, archHeightIndex, chippauxIndex, footLength, footWidth, floorY
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        side = try c.decode(FootSide.self, forKey: .side)
        archHeight = try c.decode(Float.self, forKey: .archHeight)
        archHeightIndex = try c.decode(Float.self, forKey: .archHeightIndex)
        chippauxIndex = try c.decode(Float.self, forKey: .chippauxIndex)
        footLength = try c.decode(Float.self, forKey: .footLength)
        footWidth = try c.decode(Float.self, forKey: .footWidth)
        floorY = try c.decodeIfPresent(Float.self, forKey: .floorY) ?? 0
        scanPoints = []
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(side, forKey: .side)
        try c.encode(archHeight, forKey: .archHeight)
        try c.encode(archHeightIndex, forKey: .archHeightIndex)
        try c.encode(chippauxIndex, forKey: .chippauxIndex)
        try c.encode(footLength, forKey: .footLength)
        try c.encode(footWidth, forKey: .footWidth)
        try c.encode(floorY, forKey: .floorY)
    }
}

// MARK: - Sample Data

extension FootMeasurement {
    static var sampleLeft: FootMeasurement {
        FootMeasurement(
            side: .left,
            archHeight: 14.2,
            archHeightIndex: 0.28,
            chippauxIndex: 52.0,
            footLength: 260.0,
            footWidth: 95.0,
            scanPoints: generateSamplePoints(side: .left),
            floorY: 0.0
        )
    }

    static var sampleRight: FootMeasurement {
        FootMeasurement(
            side: .right,
            archHeight: 16.8,
            archHeightIndex: 0.32,
            chippauxIndex: 41.0,
            footLength: 258.0,
            footWidth: 93.0,
            scanPoints: generateSamplePoints(side: .right),
            floorY: 0.0
        )
    }

    static var sample: FootMeasurement { sampleLeft }

    static let normalArchHeight: Float = 18.0
    static let normalAHI: Float = 0.31
    static let normalCSI: Float = 45.0

    /// Generate sample foot-shaped point cloud for preview/testing
    private static func generateSamplePoints(side: FootSide) -> [SIMD3<Float>] {
        var points: [SIMD3<Float>] = []
        let footLen: Float = side == .left ? 0.260 : 0.258
        let footWid: Float = side == .left ? 0.095 : 0.093
        let archH: Float = side == .left ? 0.0142 : 0.0168

        var rng: UInt64 = side == .left ? 12345 : 67890
        func nextRand() -> Float {
            rng = rng &* 6364136223846793005 &+ 1442695040888963407
            return Float(rng >> 33) / Float(1 << 31)
        }

        for _ in 0..<300 {
            let t = nextRand() // 0..1 along foot length
            let x = t * footLen

            // Foot width varies along length (wider at ball, narrow at heel/arch)
            let widthFactor: Float
            if t < 0.3 {
                widthFactor = 0.6 + t * 1.0 // heel
            } else if t < 0.6 {
                widthFactor = 0.5 + 0.3 * (1.0 - abs(t - 0.5) * 4.0) // arch (narrower)
            } else {
                widthFactor = 0.8 + 0.2 * sin((t - 0.6) / 0.4 * .pi) // ball
            }

            let z = (nextRand() - 0.5) * footWid * widthFactor

            // Height: arch profile
            let archFactor: Float
            if t >= 0.35 && t <= 0.65 {
                let normalized = (t - 0.35) / 0.3
                archFactor = sin(normalized * .pi) * archH
            } else {
                archFactor = nextRand() * 0.003 // slight variation on non-arch areas
            }

            let y = archFactor + nextRand() * 0.002
            points.append(SIMD3<Float>(x, y, z))
        }
        return points
    }
}

// MARK: - Bilateral Result

struct BilateralResult: Equatable, Sendable, Codable {
    var left: FootMeasurement
    var right: FootMeasurement
    var leftLevel: FlatFootLevel
    var rightLevel: FlatFootLevel
    var leftScore: Float
    var rightScore: Float
    var overallLevel: FlatFootLevel
    var overallScore: Float
    var isAsymmetric: Bool
}

// MARK: - Saved Scan Result

struct SavedScanResult: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let result: BilateralResult
}

extension BilateralResult {
    static var sample: BilateralResult {
        FlatFootClassifier.classifyBilateral(
            left: .sampleLeft,
            right: .sampleRight
        )
    }
}
