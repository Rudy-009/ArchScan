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
    var archHeight: Float      // mm (정상 기준: 18mm 이상)
    var archHeightIndex: Float // AHI (정상 기준: 0.31 이상)
    var chippauxIndex: Float   // CSI % (정상 기준: 45% 이하)
    var footLength: Float      // mm
    var footWidth: Float       // mm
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
    static let normalArchHeight: Float = 18.0       // mm 이상
    static let normalAHI: Float = 0.31              // 이상
    static let normalCSI: Float = 45.0              // % 이하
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
