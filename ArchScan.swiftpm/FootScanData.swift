import Foundation
import simd

// MARK: - Foot Side

enum FootSide: String, Codable, CaseIterable, Identifiable, Sendable {
    case left = "Left"
    case right = "Right"

    var id: String { rawValue }
}

// MARK: - Foot Measurement

struct FootMeasurement: Codable, Sendable {
    var side: FootSide
    var archHeight: Float      // mm (normal: >= 18mm)
    var archHeightIndex: Float // AHI (normal: >= 0.31)
    var chippauxIndex: Float   // CSI % (normal: <= 45%)
    var footLength: Float      // mm
    var footWidth: Float       // mm
    var scanPoints: [SIMD3<Float>]  // 3D point cloud from scan
    var floorY: Float               // floor Y position in world coords

    // Custom Codable for SIMD3<Float>
    enum CodingKeys: String, CodingKey {
        case side, archHeight, archHeightIndex, chippauxIndex, footLength, footWidth, floorY
        case scanPointsX, scanPointsY, scanPointsZ
    }

    init(side: FootSide, archHeight: Float, archHeightIndex: Float,
         chippauxIndex: Float, footLength: Float, footWidth: Float,
         scanPoints: [SIMD3<Float>] = [], floorY: Float = 0) {
        self.side = side
        self.archHeight = archHeight
        self.archHeightIndex = archHeightIndex
        self.chippauxIndex = chippauxIndex
        self.footLength = footLength
        self.footWidth = footWidth
        self.scanPoints = scanPoints
        self.floorY = floorY
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(side, forKey: .side)
        try container.encode(archHeight, forKey: .archHeight)
        try container.encode(archHeightIndex, forKey: .archHeightIndex)
        try container.encode(chippauxIndex, forKey: .chippauxIndex)
        try container.encode(footLength, forKey: .footLength)
        try container.encode(footWidth, forKey: .footWidth)
        try container.encode(floorY, forKey: .floorY)
        try container.encode(scanPoints.map { $0.x }, forKey: .scanPointsX)
        try container.encode(scanPoints.map { $0.y }, forKey: .scanPointsY)
        try container.encode(scanPoints.map { $0.z }, forKey: .scanPointsZ)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        side = try container.decode(FootSide.self, forKey: .side)
        archHeight = try container.decode(Float.self, forKey: .archHeight)
        archHeightIndex = try container.decode(Float.self, forKey: .archHeightIndex)
        chippauxIndex = try container.decode(Float.self, forKey: .chippauxIndex)
        footLength = try container.decode(Float.self, forKey: .footLength)
        footWidth = try container.decode(Float.self, forKey: .footWidth)
        floorY = try container.decode(Float.self, forKey: .floorY)
        let xs = try container.decodeIfPresent([Float].self, forKey: .scanPointsX) ?? []
        let ys = try container.decodeIfPresent([Float].self, forKey: .scanPointsY) ?? []
        let zs = try container.decodeIfPresent([Float].self, forKey: .scanPointsZ) ?? []
        scanPoints = zip(xs, zip(ys, zs)).map { SIMD3<Float>($0.0, $0.1.0, $0.1.1) }
    }
}

// Manual Equatable: ignore scanPoints for comparison
extension FootMeasurement: Equatable {
    static func == (lhs: FootMeasurement, rhs: FootMeasurement) -> Bool {
        lhs.side == rhs.side &&
        lhs.archHeight == rhs.archHeight &&
        lhs.archHeightIndex == rhs.archHeightIndex &&
        lhs.chippauxIndex == rhs.chippauxIndex &&
        lhs.footLength == rhs.footLength &&
        lhs.footWidth == rhs.footWidth &&
        lhs.floorY == rhs.floorY
    }
}

extension FootMeasurement {
    static var sampleLeft: FootMeasurement {
        FootMeasurement(
            side: .left,
            archHeight: 14.2,
            archHeightIndex: 0.28,
            chippauxIndex: 52.0,
            footLength: 260.0,
            footWidth: 95.0,
            scanPoints: Self.generateSamplePoints(side: .left),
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
            scanPoints: Self.generateSamplePoints(side: .right),
            floorY: 0.0
        )
    }

    static var sample: FootMeasurement { sampleLeft }

    static let normalArchHeight: Float = 18.0
    static let normalAHI: Float = 0.31
    static let normalCSI: Float = 45.0

    /// Generate synthetic foot-shaped point cloud for previews/simulator
    static func generateSamplePoints(side: FootSide) -> [SIMD3<Float>] {
        var points: [SIMD3<Float>] = []
        let footLen: Float = 0.260  // 260mm in meters
        let footW: Float = 0.095    // 95mm
        let archH: Float = side == .left ? 0.0142 : 0.0168

        // Generate a simplified foot-shaped point cloud
        for i in 0..<200 {
            let t = Float(i) / 200.0
            let x = t * footLen

            // Foot width varies along length (wider at ball, narrower at heel and midfoot)
            let widthFactor: Float
            if t < 0.3 {
                widthFactor = 0.7 + t * 1.0   // heel to midfoot
            } else if t < 0.6 {
                widthFactor = 0.5 + (t - 0.3) * 0.3  // midfoot (narrow arch area)
            } else {
                widthFactor = 0.6 + (t - 0.6) * 1.0  // ball to toes
            }

            for j in 0..<10 {
                let zt = Float(j) / 10.0
                let z = (zt - 0.5) * footW * widthFactor

                // Height: arch shape - higher in middle 40-60%
                let archFactor: Float
                if t >= 0.4 && t <= 0.6 {
                    let archT = (t - 0.4) / 0.2
                    archFactor = sin(archT * .pi) * archH
                } else {
                    archFactor = 0.002
                }

                let y = archFactor
                points.append(SIMD3<Float>(x, y, z))
            }
        }
        return points
    }
}

// MARK: - Bilateral Result

struct BilateralResult: Equatable, Sendable {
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

extension BilateralResult {
    static var sample: BilateralResult {
        FlatFootClassifier.classifyBilateral(
            left: .sampleLeft,
            right: .sampleRight
        )
    }
}
