import Foundation

enum FlatFootClassifier {
    
    // MARK: - Public API (Single Foot)
    
    static func classify(_ measurement: FootMeasurement) -> FlatFootLevel {
        let score = totalScore(for: measurement)
        switch score {
        case 70...:     return .normal
        case 50..<70:   return .mild
        case 30..<50:   return .moderate
        default:        return .severe
        }
    }
    
    static func totalScore(for measurement: FootMeasurement) -> Double {
        let arch = Double(measurement.archHeight)
        let ahi  = Double(measurement.archHeightIndex)
        let csi  = Double(measurement.chippauxIndex)
        
        let archScore = min((arch / 18.0) * 100.0, 100.0)
        let ahiScore  = min((ahi / 0.31) * 100.0, 100.0)
        let csiScore  = min(max(100.0 - ((csi - 45.0) / 30.0 * 100.0), 0.0), 100.0)

        return archScore * 0.4 + ahiScore * 0.4 + csiScore * 0.2
    }
    
    // MARK: - Public API (Bilateral)
    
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
