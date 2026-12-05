import Foundation

/// An sRGB colour, 0…1 per channel.
public struct RGB: Hashable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    /// This colour at `opacity` over `base`, as a wash or tint is drawn.
    public func over(_ base: RGB, opacity: Double) -> RGB {
        RGB(
            red: red * opacity + base.red * (1 - opacity),
            green: green * opacity + base.green * (1 - opacity),
            blue: blue * opacity + base.blue * (1 - opacity)
        )
    }

    /// WCAG 2.x relative luminance.
    public var luminance: Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}

/// WCAG 2.x contrast ratio, 1…21.
public func contrastRatio(_ a: RGB, _ b: RGB) -> Double {
    let lighter = max(a.luminance, b.luminance)
    let darker = min(a.luminance, b.luminance)
    return (lighter + 0.05) / (darker + 0.05)
}

/// Soft, light, dimmed: warm off-white surfaces in the light look, blue-grey in the dim one, never
/// pure white or black, and a low-saturation slate-teal accent.
public struct Palette: Sendable {
    public let background: RGB
    public let card: RGB
    public let text: RGB
    public let secondaryText: RGB
    public let accent: RGB
    /// The accent, dark (or light) enough to be read as text on the surfaces.
    public let accentText: RGB
    /// Labels on an accent fill.
    public let onAccent: RGB
    public let separator: RGB
    public let shadow: RGB

    public static let light = Palette(
        background: RGB(hex: 0xF3F1EC),
        card: RGB(hex: 0xFAF9F6),
        text: RGB(hex: 0x2F2D2A),
        secondaryText: RGB(hex: 0x65615A),
        accent: RGB(hex: 0x4E7586),
        accentText: RGB(hex: 0x436878),
        onAccent: RGB(hex: 0xFAF9F6),
        separator: RGB(hex: 0x2F2D2A),
        shadow: RGB(hex: 0x5A4E3C)
    )

    public static let dim = Palette(
        background: RGB(hex: 0x1E232B),
        card: RGB(hex: 0x272D37),
        text: RGB(hex: 0xDDE1E7),
        secondaryText: RGB(hex: 0xA0A8B3),
        accent: RGB(hex: 0x8DB0BF),
        accentText: RGB(hex: 0x96B8C7),
        onAccent: RGB(hex: 0x1E232B),
        separator: RGB(hex: 0xDDE1E7),
        shadow: RGB(hex: 0x0B0E12)
    )

    /// Opacities the app draws its washes with (pills, code boxes, the soft buttons).
    public static let accentWashOpacity = 0.12
    public static let neutralWashOpacity = 0.06

    public var accentWash: RGB { accent.over(card, opacity: Self.accentWashOpacity) }
    public var neutralWash: RGB { text.over(card, opacity: Self.neutralWashOpacity) }

    /// Every (foreground, background) pair the UI draws text with.
    public var textPairs: [(name: String, foreground: RGB, background: RGB)] {
        [
            ("accentText on accentWash", accentText, accentWash),
            ("secondaryText on neutralWash", secondaryText, neutralWash),
            ("text on neutralWash", text, neutralWash),
            ("text on background", text, background),
            ("text on card", text, card),
            ("secondaryText on background", secondaryText, background),
            ("secondaryText on card", secondaryText, card),
            ("accentText on background", accentText, background),
            ("accentText on card", accentText, card),
            ("onAccent on accent", onAccent, accent),
        ]
    }

    public var surfaces: [RGB] { [background, card] }
}
