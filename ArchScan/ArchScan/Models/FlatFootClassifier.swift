import Foundation
import CoreML

/// 평발 분류기: Core ML 우선, 규칙 기반 Fallback
enum FlatFootClassifier {

    // MARK: - Public API

    /// FootMeasurement를 분석하여 FlatFootLevel 반환
    static func classify(_ measurement: FootMeasurement) -> FlatFootLevel {
        // 1순위: Core ML 모델
        if let level = classifyWithCoreML(measurement) {
            return level
        }
        // 2순위: 규칙 기반 점수
        return classifyWithRules(measurement)
    }

    /// 종합 점수 계산 (0~100)
    static func totalScore(for measurement: FootMeasurement) -> Double {
        let arch = Double(measurement.archHeight)
        let ahi  = Double(measurement.archHeightIndex)
        let csi  = Double(measurement.chippauxIndex)

        let archScore = min((arch / 18.0) * 100.0, 100.0)
        let ahiScore  = min((ahi / 0.31) * 100.0, 100.0)
        let csiScore  = max(100.0 - ((csi - 45.0) / 30.0 * 100.0), 0.0)

        return archScore * 0.4 + ahiScore * 0.4 + csiScore * 0.2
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
