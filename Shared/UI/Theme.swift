import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

extension ModeKind {
    var colors: [Color] { [Color(hex: colorHex.0), Color(hex: colorHex.1)] }
    var gradient: LinearGradient {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    var textColor: Color { darkText ? Color.black.opacity(0.8) : .white }
}
