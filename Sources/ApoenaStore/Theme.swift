import AppKit
import StoreCore
import SwiftUI

/// The D8 palette as SwiftUI colours that follow the system appearance: the light look in Light,
/// the dim one in Dark.
enum Theme {
    static let background = color(\.background)
    static let card = color(\.card)
    static let text = color(\.text)
    static let secondaryText = color(\.secondaryText)
    static let accent = color(\.accent)
    static let accentText = color(\.accentText)
    static let onAccent = color(\.onAccent)
    static let separator = color(\.separator, opacity: 0.08)
    static let shadow = color(\.shadow, opacity: 0.10)
    static let accentWash = color(\.accent, opacity: Palette.accentWashOpacity)
    static let neutralWash = color(\.text, opacity: Palette.neutralWashOpacity)

    static func color(_ token: KeyPath<Palette, RGB>, opacity: Double = 1) -> Color {
        Color(
            nsColor: NSColor(name: nil) { appearance in
                let dark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                let rgb = (dark ? Palette.dim : Palette.light)[keyPath: token]
                return NSColor(
                    srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: opacity)
            })
    }

    static let cardRadius: CGFloat = 14

    static func title(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

/// A borderless card: a step lighter than the window, lifted by a soft diffuse shadow.
struct CardStyle: ViewModifier {
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(Theme.card)
                    .shadow(color: Theme.shadow, radius: 14, x: 0, y: 4)
                    .shadow(color: Theme.shadow, radius: 2, x: 0, y: 1)
            )
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(CardStyle(padding: padding)) }
}

/// One rhythm for every animation in the app: 150–200 ms, never longer.
enum Motion {
    static let quick = 0.15
    static let standard = 0.2

    /// Enter, exit, swap in place: a fast start, so the interface answers at once.
    static func easeOut(_ duration: Double = standard) -> Animation {
        .timingCurve(0.22, 1, 0.36, 1, duration: duration)
    }

    /// Something already on screen that moves or resizes.
    static func easeInOut(_ duration: Double = standard) -> Animation {
        .timingCurve(0.65, 0, 0.35, 1, duration: duration)
    }

    /// Hover and press feedback: nothing under Reduce Motion.
    static func animation(_ duration: Double = standard, reduced: Bool) -> Animation? {
        reduced ? nil : easeOut(duration)
    }

    /// Siblings opening or closing a gap: nothing under Reduce Motion.
    static func layout(reduced: Bool) -> Animation? {
        reduced ? nil : easeInOut()
    }

    /// A crossfade that explains a change of state. Nothing travels, so Reduce Motion keeps it.
    static func fade(_ duration: Double = standard) -> Animation {
        easeOut(duration)
    }
}

/// A pushed page settles in: a fade and a short rise, so the click reads as opening the card.
/// Nothing travels under Reduce Motion; the fade stays. Going back is left instant: the list is
/// already there, scrolled where the user left it.
struct PageEntrance: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 8)
            .onAppear {
                withAnimation(Motion.easeOut()) { shown = true }
            }
    }
}

extension View {
    func pageEntrance() -> some View { modifier(PageEntrance()) }
}

/// A hairline separator at low opacity.
struct Hairline: View {
    var body: some View {
        Rectangle().fill(Theme.separator).frame(height: 1)
    }
}

/// The primary action: an accent fill with its own label colour.
struct AccentButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.title(13))
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background(Capsule().fill(Theme.accent))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.5)
    }
}

/// A quiet secondary action: a faint wash, text in the accent.
struct SoftButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.title(13, weight: .medium))
            .foregroundStyle(Theme.accentText)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Capsule().fill(Theme.accentWash))
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.5)
    }
}
