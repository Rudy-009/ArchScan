import Foundation
import simd

// MARK: - Scan Phase

enum ScanPhase: String, Codable, CaseIterable, Sendable {
    case topDown = "TopDown"
    case medialSide = "MedialSide"
}

// MARK: - Foot Side

enum FootSide: String, Codable, CaseIterable, Identifiable, Sendable {
    case left = "Left"
    case right = "Right"
    
    var id: String { rawValue }
}

// MARK: - Foot Measurement

struct FootMeasurement: Codable, Equatable, Sendable {
    var side: FootSide
    var archHeight: Float      // mm (normal: ≥ 18mm)
    var archHeightIndex: Float // AHI (normal: ≥ 0.31)
    var chippauxIndex: Float   // CSI % (normal: ≤ 45%)
    var footLength: Float      // mm
    var footWidth: Float       // mm

    // Scan data (transient — 시각화용, Codable에서 제외)
    var topDownPoints: [SIMD3<Float>] = []
    var medialPoints: [SIMD3<Float>] = []
    var floorY: Float = 0.0

    enum CodingKeys: String, CodingKey {
        case side, archHeight, archHeightIndex, chippauxIndex, footLength, footWidth
    }
}

// MARK: - Foot Validation Result

enum FootValidationResult: Sendable {
    case valid
    case tooSmall
    case tooLarge
    case insufficientData

    var message: String {
        switch self {
        case .valid:            return "Valid foot scan"
        case .tooSmall:         return "Detected region is too small to be a foot"
        case .tooLarge:         return "Detected region is too large to be a foot"
        case .insufficientData: return "Not enough scan data collected"
        }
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
            footWidth: 95.0
        )
    }
    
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
    
    static var sample: FootMeasurement { sampleLeft }
    
    static let normalArchHeight: Float = 18.0
    static let normalAHI: Float = 0.31
    static let normalCSI: Float = 45.0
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
