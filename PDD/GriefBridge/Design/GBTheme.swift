import SwiftUI

enum GBTheme {
    static let primary = Color(hex: 0x7C5CBF)
    static let accentPink = Color(hex: 0xE8A0BF)
    static let warmGrayBubble = Color(.secondarySystemBackground)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

