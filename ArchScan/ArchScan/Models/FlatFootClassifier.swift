import Foundation
import CoreML

enum FlatFootClassifier {
    
    // MARK: - Public API (발 하나)
    
    static func classify(_ measurement: FootMeasurement) -> FlatFootLevel {
        if let level = classifyWithCoreML(measurement) {
            return level
        }
        return classifyWithRules(measurement)
    }
    
    static func totalScore(for measurement: FootMeasurement) -> Double {
        let arch = Double(measurement.archHeight)
        let ahi  = Double(measurement.archHeightIndex)
        let csi  = Double(measurement.chippauxIndex)
        
        let archScore = min((arch / 18.0) * 100.0, 100.0)
        let ahiScore  = min((ahi / 0.31) * 100.0, 100.0)
        let csiScore  = max(100.0 - ((csi - 45.0) / 30.0 * 100.0), 0.0)

        return archScore * 0.4 + ahiScore * 0.4 + csiScore * 0.2
    }

    // MARK: - Public API (양발)
    
    /// 양발 측정값을 종합 분석하여 BilateralResult 반환
    static func classifyBilateral(left: FootMeasurement, right: FootMeasurement) -> BilateralResult {
        let leftLevel  = classify(left)
        let rightLevel = classify(right)
        let leftScore  = Float(totalScore(for: left))
        let rightScore = Float(totalScore(for: right))
        
        // 양발 중 더 심한 단계 (점수가 낮은 쪽)
        let overallLevel = leftScore <= rightScore ? leftLevel : rightLevel
        let overallScore = (leftScore + rightScore) / 2.0
        
        // 좌우 비대칭: 점수 차이 > 15점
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
    
    // MARK: - Rule-based Classification
    
    static func classifyWithRules(_ measurement: FootMeasurement) -> FlatFootLevel {
        let score = totalScore(for: measurement)
        switch score {
        case 70...:     return .normal
        case 50..<70:   return .mild
        case 30..<50:   return .moderate
        default:        return .severe
        }
    }
    
    // MARK: - Core ML Classification
    
    static func classifyWithCoreML(_ measurement: FootMeasurement) -> FlatFootLevel? {
        guard let model = loadModel() else { return nil }
        
        do {
            let input = try MLDictionaryFeatureProvider(dictionary: [
                "arch_height": NSNumber(value: measurement.archHeight),
                "AHI":         NSNumber(value: measurement.archHeightIndex),
                "CSI":         NSNumber(value: measurement.chippauxIndex)
            ])
            let output = try model.prediction(from: input)
            guard let labelValue = output.featureValue(for: "label"),
                  let labelString = labelValue.stringValue.isEmpty ? nil : labelValue.stringValue
            else { return nil }
            
            return mapCoreMLLabel(labelString)
        } catch {
            return nil
        }
    }
    
    // MARK: - Helpers
    
    private static func loadModel() -> MLModel? {
        guard let url = Bundle.main.url(forResource: "ArchScanClassifier", withExtension: "mlmodelc") else {
            return nil
        }
        return try? MLModel(contentsOf: url)
    }
    
    private static func mapCoreMLLabel(_ label: String) -> FlatFootLevel? {
        switch label.lowercased() {
        case "normal":   return .normal
        case "mild":     return .mild
        case "moderate": return .moderate
        case "severe":   return .severe
        default:         return nil
        }
    }
}
