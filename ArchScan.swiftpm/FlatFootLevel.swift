import SwiftUI

enum FlatFootLevel: String, CaseIterable, Identifiable, Equatable, Sendable, Codable {
    case normal = "Normal"
    case mild = "Mild Flat Foot"
    case moderate = "Moderate Flat Foot"
    case severe = "Severe Flat Foot"

    var id: String { rawValue }
    
    var color: Color {
        switch self {
        case .normal:   return AppColor.normal
        case .mild:     return AppColor.mild
        case .moderate: return AppColor.moderate
        case .severe:   return AppColor.severe
        }
    }
    
    var description: String {
        switch self {
        case .normal:
            return "Your arch is within the normal range. Keep up the good work."
        case .mild:
            return "Slight arch flattening detected. Plantar fascia stretches are recommended."
        case .moderate:
            return "Moderate flat foot observed. Consider consulting an orthopedic specialist."
        case .severe:
            return "Severe flat foot detected. Professional diagnosis and treatment are strongly recommended."
        }
    }
    
    var scoreRange: String {
        switch self {
        case .normal:   return "70+"
        case .mild:     return "50–69"
        case .moderate: return "30–49"
        case .severe:   return "Below 30"
        }
    }
}

