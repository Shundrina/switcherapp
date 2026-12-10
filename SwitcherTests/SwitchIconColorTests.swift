import SwiftUI
import Testing
import UIKit
@testable import Switcher

// Кольори значка у варіанті Б (рішення 2026-12-09, `design/icons-variants.html`: `TONES`, `DEEP`, `PASTEL`,
// функції `bubble`, `symColor`, `cell`). Значок забарвлено в колір свого перемикача:
// - кружечок (`IconBubble`: рядок списку, картка екрана перемикача, картка-підсумок у вікні правила):
//   вимкнений — у світлій темі темний відтінок на блідому кружечку того ж кольору, у темній — сам колір
//   на приглушеному кружечку; увімкнений — темний відтінок на білому напівпрозорому кружечку (`bubbleOnTone`)
//   поверх кольорової картки, однаково в обох темах;
// - комірка сітки вибору (основна сітка й «Усі значки»): невибрана — значок того ж кольору, що на
//   вимкненому кружечку, на тлі `surface`; вибрана — `onTone` на самому кольорі перемикача.

/// Колір з прозорістю: компоненти 0…255 і непрозорість 0…1.
private struct RGBA: Equatable, CustomStringConvertible {
    let rgb: RGB
    let alpha: Double

    init(hex: UInt32, alpha: Double = 1) {
        rgb = RGB(hex: hex)
        self.alpha = alpha
    }

    init(_ color: Color, _ style: UIUserInterfaceStyle) {
        let resolved = UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        rgb = RGB(resolved)
        alpha = (Double(a) * 100).rounded() / 100
    }

    var description: String { alpha == 1 ? rgb.description : "\(rgb) α\(alpha)" }
}

/// Значення з макета для кожного кольору: сам колір, темний відтінок, блідий (світла) і приглушений (темна) кружечок.
private struct TonePalette: Sendable {
    let tone: UInt32
    let deep: UInt32
    let pastelLight: UInt32
    let pastelDark: UInt32
}

private let palette: [SwitchTone: TonePalette] = [
    .amber: TonePalette(tone: 0xFFC83D, deep: 0x8A5B00, pastelLight: 0xFFF1C9, pastelDark: 0x49402A),
    .coral: TonePalette(tone: 0xFF8F70, deep: 0xA8381A, pastelLight: 0xFFE3DA, pastelDark: 0x493533),
    .mint: TonePalette(tone: 0x5FD9A0, deep: 0x1E7A50, pastelLight: 0xD7F6E7, pastelDark: 0x29433D),
    .sky: TonePalette(tone: 0x6FB6FF, deep: 0x1D5FA8, pastelLight: 0xDCEDFF, pastelDark: 0x2C3C50),
    .lilac: TonePalette(tone: 0xB9A2FF, deep: 0x5B3FB8, pastelLight: 0xEEE8FF, pastelDark: 0x3B3850),
    .pink: TonePalette(tone: 0xFF9AD0, deep: 0xA8306E, pastelLight: 0xFFE4F2, pastelDark: 0x493746)
]

private let surfaceLight: UInt32 = 0xFFFFFF
private let surfaceDark: UInt32 = 0x1B1E24
private let onTone: UInt32 = 0x16181D
/// `Theme.bubbleOnTone` — білий з непрозорістю 0,55.
private let bubbleOnTone = RGBA(hex: 0xFFFFFF, alpha: 0.55)

@MainActor
struct SwitchIconColorTests {
    @Test func paletteCoversEveryTone() {
        #expect(Set(palette.keys) == Set(SwitchTone.allCases))
    }

    // Вимкнений перемикач (рядок списку, картка): світла — темний відтінок на блідому кружечку,
    // темна — сам колір на приглушеному кружечку.
    @Test(arguments: SwitchTone.allCases)
    func offBubbleColors(tone: SwitchTone) throws {
        let expected = try #require(palette[tone])
        let colors = tone.iconColors(isOn: false)

        #expect(RGBA(colors.symbol, .light) == RGBA(hex: expected.deep), "\(tone): значок, світла")
        #expect(RGBA(colors.background, .light) == RGBA(hex: expected.pastelLight), "\(tone): кружечок, світла")
        #expect(RGBA(colors.symbol, .dark) == RGBA(hex: expected.tone), "\(tone): значок, темна")
        #expect(RGBA(colors.background, .dark) == RGBA(hex: expected.pastelDark), "\(tone): кружечок, темна")
    }

    // Увімкнений перемикач (і картка-підсумок у вікні правила): темний відтінок на білому напівпрозорому
    // кружечку поверх кольорової картки — однаково в обох темах.
    @Test(arguments: SwitchTone.allCases)
    func onBubbleColors(tone: SwitchTone) throws {
        let expected = try #require(palette[tone])
        let colors = tone.iconColors(isOn: true)

        for style in [UIUserInterfaceStyle.light, .dark] {
            #expect(RGBA(colors.symbol, style) == RGBA(hex: expected.deep), "\(tone): значок, \(style == .dark ? "темна" : "світла")")
            #expect(RGBA(colors.background, style) == bubbleOnTone, "\(tone): кружечок, \(style == .dark ? "темна" : "світла")")
        }
    }

    // Невибрана комірка сітки: значок у кольорі перемикача (як на вимкненому кружечку) на тлі `surface`.
    @Test(arguments: SwitchTone.allCases)
    func unselectedCellColors(tone: SwitchTone) throws {
        let expected = try #require(palette[tone])
        let colors = tone.iconCellColors(isSelected: false)

        #expect(RGBA(colors.symbol, .light) == RGBA(hex: expected.deep), "\(tone): значок, світла")
        #expect(RGBA(colors.background, .light) == RGBA(hex: surfaceLight), "\(tone): тло, світла")
        #expect(RGBA(colors.symbol, .dark) == RGBA(hex: expected.tone), "\(tone): значок, темна")
        #expect(RGBA(colors.background, .dark) == RGBA(hex: surfaceDark), "\(tone): тло, темна")
    }

    // Вибрана комірка: темний `onTone` на самому кольорі перемикача, однаково в обох темах.
    @Test(arguments: SwitchTone.allCases)
    func selectedCellColors(tone: SwitchTone) throws {
        let expected = try #require(palette[tone])
        let colors = tone.iconCellColors(isSelected: true)

        for style in [UIUserInterfaceStyle.light, .dark] {
            #expect(RGBA(colors.symbol, style) == RGBA(hex: onTone), "\(tone): значок")
            #expect(RGBA(colors.background, style) == RGBA(hex: expected.tone), "\(tone): тло")
        }
    }

    // Темний відтінок читається не гірше за звичайний текст (WCAG AA, 4,5:1): на блідому кружечку
    // вимкненого рядка (світла тема) і на білому (невибрана комірка сітки у світлій темі).
    @Test(arguments: SwitchTone.allCases)
    func deepShadeContrastOnPaleBubbleAndWhite(tone: SwitchTone) {
        let deep = RGBA(tone.iconColors(isOn: true).symbol, .light).rgb
        let offColors = tone.iconColors(isOn: false)
        let paleBubble = RGBA(offColors.background, .light).rgb

        let onPale = contrastRatio(deep, paleBubble)
        let onWhite = contrastRatio(deep, RGB(hex: 0xFFFFFF))
        #expect(onPale >= 4.5, "\(tone): \(deep) на \(paleBubble) — \(String(format: "%.2f", onPale)):1")
        #expect(onWhite >= 4.5, "\(tone): \(deep) на білому — \(String(format: "%.2f", onWhite)):1")
    }

    // SwiftUI під час анімацій розв'язує кольори у фоновому потоці (див. `ThemeColorTests`): нові кольори
    // не можна прив'язувати до головного актора.
    @Test func iconColorsResolveOffMainActor() async {
        let resolved = await Task.detached {
            SwitchTone.allCases.map { tone in
                let off = tone.iconColors(isOn: false)
                let on = tone.iconColors(isOn: true)
                let cell = tone.iconCellColors(isSelected: false)
                return [
                    RGB.resolve(off.symbol, .dark), RGB.resolve(off.background, .light), RGB.resolve(off.background, .dark),
                    RGB.resolve(on.symbol, .dark), RGB.resolve(cell.symbol, .light)
                ]
            }
        }.value

        for (tone, colors) in zip(SwitchTone.allCases, resolved) {
            guard let expected = palette[tone] else { continue }
            #expect(colors == [
                RGB(hex: expected.tone), RGB(hex: expected.pastelLight), RGB(hex: expected.pastelDark),
                RGB(hex: expected.deep), RGB(hex: expected.deep)
            ], "\(tone)")
        }
    }
}

/// Контраст за WCAG 2.x: (L1 + 0,05) / (L2 + 0,05), L — відносна яскравість.
private func contrastRatio(_ a: RGB, _ b: RGB) -> Double {
    func channel(_ value: Int) -> Double {
        let c = Double(value) / 255
        return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }
    func luminance(_ color: RGB) -> Double {
        0.2126 * channel(color.red) + 0.7152 * channel(color.green) + 0.0722 * channel(color.blue)
    }
    let (la, lb) = (luminance(a), luminance(b))
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
}

/// Перевірка самої формули на відомих значеннях, щоб тест контрасту не був порожнім.
@MainActor
struct ContrastRatioTests {
    @Test func knownRatios() {
        #expect(abs(contrastRatio(RGB(hex: 0x000000), RGB(hex: 0xFFFFFF)) - 21) < 0.01)
        #expect(contrastRatio(RGB(hex: 0x777777), RGB(hex: 0x777777)) == 1)
        // #767676 на білому — відома межа AA: 4,54:1.
        #expect(abs(contrastRatio(RGB(hex: 0x767676), RGB(hex: 0xFFFFFF)) - 4.54) < 0.01)
    }
}
