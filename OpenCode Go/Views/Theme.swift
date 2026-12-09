//
//  Theme.swift
//  OpenCode Go
//
//  The opencode console palette: near black, hairline panels, monospace type.
//

import SwiftUI

enum Theme {
    /// #0a0a0a
    static let background = Color(hex: 0x0A0A0A)
    /// #121212
    static let panel = Color(hex: 0x121212)
    /// #232323
    static let hairline = Color(hex: 0x232323)
    /// #ededed
    static let text = Color(hex: 0xEDEDED)
    /// #7d7d7d
    static let muted = Color(hex: 0x7D7D7D)
    /// #7ee787
    static let green = Color(hex: 0x7EE787)
    /// #f0b429
    static let amber = Color(hex: 0xF0B429)
    /// #ff6b6b
    static let red = Color(hex: 0xFF6B6B)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

extension Font {
    /// Monospace, everywhere, like the console.
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

/// Tint for a used percentage: green, amber from the amber threshold, red from the
/// red threshold or when rate limited. Both thresholds come from the settings.
enum UsageTint {
    static func color(percent: Double, isRateLimited: Bool) -> Color {
        let settings = AppSettings.shared
        if isRateLimited || percent >= Double(settings.redThreshold) { return Theme.red }
        if percent >= Double(settings.amberThreshold) { return Theme.amber }
        return Theme.green
    }
}
