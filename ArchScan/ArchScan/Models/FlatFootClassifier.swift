import Foundation

enum FlatFootClassifier {

    // MARK: - 기준값 (문헌 근거)

    /// AHI 정상 하한: Butler et al. (2008) mean−1SD = 0.310
    private static let normalAHI: Double = 0.31

    /// CSI 정상 상한: Chippaux-Smirak 성인 기준 45%
    private static let normalCSI: Double = 45.0

    /// 가중치: AHI(발 크기 정규화 포함, 주 지표) 60%, CSI 40%
    /// 근거: AHI는 ICC>0.97의 높은 신뢰도 + 발 길이 정규화를 내재.
    ///       절대 아치 높이(18mm)는 방사선 뼈 측정 기준으로 LiDAR 표면 측정과 불일치하여 제외.
    private static let ahiWeight: Double = 0.60
    private static let csiWeight: Double = 0.40

    // MARK: - Public API (발 하나)

    static func classify(_ measurement: FootMeasurement) -> FlatFootLevel {
        let score = totalScore(for: measurement)
        switch score {
        case 70...:     return .normal
        case 50..<70:   return .mild
        case 30..<50:   return .moderate
        default:        return .severe
        }
    }

    /// 총점 산출 (0~100)
    /// - AHI Score: AHI가 정상 기준(0.31) 이상이면 100점, 비례 감소
    /// - CSI Score: CSI가 정상 기준(45%) 이하이면 100점, 초과 시 비례 감소
    /// - 절대 아치 높이는 보조 참고값으로만 사용 (점수 산출에 미포함)
    static func totalScore(for measurement: FootMeasurement) -> Double {
        let ahi = Double(measurement.archHeightIndex)
        let csi = Double(measurement.chippauxIndex)

        let ahiScore = min((ahi / normalAHI) * 100.0, 100.0)
        let csiScore = max(100.0 - ((csi - normalCSI) / 30.0 * 100.0), 0.0)

        return ahiScore * ahiWeight + csiScore * csiWeight
    }

    /// 절대 아치 높이 참고 점수 (UI 보조 표시용, 총점에는 미반영)
    /// 18mm 기준은 Younger et al. (2005) 방사선 medial cuneiform height에서 유래.
    /// LiDAR 발등 표면 측정과 직접 비교 시 연조직 두께 차이로 인해 부정확할 수 있음.
    static func archHeightReferenceScore(for measurement: FootMeasurement) -> Double {
        let arch = Double(measurement.archHeight)
        return min((arch / 18.0) * 100.0, 100.0)
    }

    // MARK: - Public API (양발)

    static func classifyBilateral(left: FootMeasurement, right: FootMeasurement) -> BilateralResult {
        let leftLevel  = classify(left)
        let rightLevel = classify(right)
        let leftScore  = Float(totalScore(for: left))
        let rightScore = Float(totalScore(for: right))

        let overallLevel = leftScore <= rightScore ? leftLevel : rightLevel
        let overallScore = (leftScore + rightScore) / 2.0

        let isAsymmetric = abs(leftScore - rightScore) > 15.0

        return BilateralResult(
            left: left,
            right: right,
            leftLevel: leftLevel,
            rightLevel: rightLevel,
            leftScore: leftScore,
            rightScore: rightScore,
            overallLevel: overallLevel,
            overallScore: overallScore,
            isAsymmetric: isAsymmetric
        )
    }
}
