import Foundation

struct FootMeasurement: Codable, Equatable {
    var archHeight: Float      // mm (정상 기준: 18mm 이상)
    var archHeightIndex: Float // AHI (정상 기준: 0.31 이상)
    var chippauxIndex: Float   // CSI % (정상 기준: 45% 이하)
    var footLength: Float      // mm
    var footWidth: Float       // mm
}

extension FootMeasurement {
    /// 기본 샘플 측정값 (테스트 및 미리보기용)
    static var sample: FootMeasurement {
        FootMeasurement(
            archHeight: 14.2,
            archHeightIndex: 0.28,
            chippauxIndex: 52.0,
            footLength: 260.0,
            footWidth: 95.0
        )
    }

    /// 정상 범위 기준값
    static let normalArchHeight: Float = 18.0       // mm 이상
    static let normalAHI: Float = 0.31              // 이상
    static let normalCSI: Float = 45.0              // % 이하
}
