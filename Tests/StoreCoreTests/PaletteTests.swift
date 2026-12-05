import Testing

@testable import StoreCore

struct PaletteTests {
    @Test("WCAG contrast: black on white is 21, a colour on itself is 1")
    func ratio() {
        let white = RGB(hex: 0xFFFFFF)
        let black = RGB(hex: 0x000000)
        #expect(abs(contrastRatio(black, white) - 21) < 0.001)
        #expect(abs(contrastRatio(white, white) - 1) < 0.001)
        #expect(contrastRatio(white, black) == contrastRatio(black, white))
    }

    @Test(
        "every text pair reaches 4.5:1, in the light and the dim look",
        arguments: [("light", Palette.light), ("dim", Palette.dim)])
    func readable(name: String, palette: Palette) {
        for pair in palette.textPairs {
            let ratio = contrastRatio(pair.foreground, pair.background)
            #expect(ratio >= 4.5, "\(name): \(pair.name) is \(ratio):1")
        }
    }

    @Test(
        "dimmed: no surface is pure white or pure black",
        arguments: [Palette.light, Palette.dim])
    func dimmed(palette: Palette) {
        for surface in palette.surfaces {
            #expect(surface != RGB(hex: 0xFFFFFF))
            #expect(surface != RGB(hex: 0x000000))
        }
    }
}
