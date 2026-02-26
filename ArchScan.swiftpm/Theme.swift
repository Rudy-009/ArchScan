import SwiftUI

// MARK: - App Design Tokens

enum AppColor {
    // Brand
    static let primary    = Color(hex: "#4A90D9")
    static let background = Color(hex: "#F8F9FB")
    static let text       = Color(hex: "#1C2B3A")
    
    // Flat Foot Levels
    static let normal   = Color(hex: "#5EC98A")
    static let mild     = Color(hex: "#F5A623")
    static let moderate = Color(hex: "#E07B23")
    static let severe   = Color(hex: "#E05C5C")
    
    // Level gradient
    static let levelGradient: [Color] = [normal, mild, moderate, severe]
    
    // Surface
    static let warningBackground    = Color(hex: "#FFF0E0")
    static let disclaimerBackground = Color(hex: "#FFF8EC")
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
