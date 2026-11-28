import SwiftUI

/// Dark-mode palette matching the host app's actual design tokens (same hex values), so this
/// demo reads as a real screen from that app rather than a generic mockup. Original code — no
/// file from that app's (closed-source) design system is reused here, only the published colors.
enum Theme {
    private static func hex(_ value: UInt32) -> Color {
        Color(red: Double((value >> 16) & 255) / 255,
              green: Double((value >> 8) & 255) / 255,
              blue: Double(value & 255) / 255)
    }

    static let background = hex(0x11140E)
    static let surface = hex(0x1C2118)
    static let raised = hex(0x272E1F)
    static let cardSurface = hex(0x323B26)
    static let line = hex(0x3A4431)
    static let ink = hex(0xF2F5E9)
    static let muted = hex(0xB4BEA7)
    static let accent = hex(0xC7FF45)
    static let accentInk = hex(0xD8FF82)
    static let accentDim = hex(0xC7FF45).opacity(0.16)

    // Matches BrandTypography: size/weight/design per role.
    static func title(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
    static func text(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}
