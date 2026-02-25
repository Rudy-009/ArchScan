import SwiftUI

enum FlatFootLevel: String, CaseIterable, Identifiable, Equatable {
    case normal = "정상"
    case mild = "경도 평발"
    case moderate = "중등도 평발"
    case severe = "심각 평발"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .normal:   return Color(hex: "#5EC98A")
        case .mild:     return Color(hex: "#F5A623")
        case .moderate: return Color(hex: "#E07B23")
        case .severe:   return Color(hex: "#E05C5C")
        }
    }

    var description: String {
        switch self {
        case .normal:
            return "발 아치가 정상 범위에 있습니다. 현재 상태를 유지하세요."
        case .mild:
            return "약간의 아치 저하가 있습니다. 족저근막 스트레칭을 권장합니다."
        case .moderate:
            return "중등도의 평발이 관찰됩니다. 정형외과 상담을 고려해 보세요."
        case .severe:
            return "심각한 평발입니다. 전문의 진단과 치료를 강력히 권장합니다."
        }
    }

    var scoreRange: String {
        switch self {
        case .normal:   return "70점 이상"
        case .mild:     return "50~69점"
        case .moderate: return "30~49점"
        case .severe:   return "30점 미만"
        }
    }
}

// MARK: - Color Hex Extension
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
