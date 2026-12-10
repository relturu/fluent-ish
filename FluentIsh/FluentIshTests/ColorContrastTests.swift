//
//  ColorContrastTests.swift
//  FluentIshTests
//
//  WCAG 2.1 AA contrast for the colours the app uses for text, icons and
//  button fills (DesignSystem/Colors.swift), in light AND dark mode:
//    - text needs 4.5 : 1 against what's behind it
//    - the bright brand colours (flame, aqua, …) fail that on light surfaces,
//      so text uses the `…Text` variants and white-text buttons use the
//      `…Fill` colours.
//  If someone changes a colour and it stops being readable, a test here fails
//  and names the pair.
//

import SwiftUI
import UIKit
import Testing
@testable import FluentIsh

// MARK: - Measuring

enum ContrastMode: CaseIterable, Sendable, CustomTestStringConvertible {
    case light, dark

    var testDescription: String { self == .light ? "light mode" : "dark mode" }
    var traits: UITraitCollection {
        UITraitCollection(userInterfaceStyle: self == .dark ? .dark : .light)
    }
}

private struct RGB {
    var r: Double, g: Double, b: Double

    /// WCAG relative luminance.
    var luminance: Double {
        func channel(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
    }

    /// `self` drawn at `alpha` over `background`.
    func over(_ background: RGB, alpha: Double) -> RGB {
        RGB(r: r * alpha + background.r * (1 - alpha),
            g: g * alpha + background.g * (1 - alpha),
            b: b * alpha + background.b * (1 - alpha))
    }
}

/// The colour as the screen would show it in `mode`. Dynamic colours
/// (`Color(light:dark:)`) are resolved inside that mode's trait collection.
private func resolve(_ color: Color, _ mode: ContrastMode) -> (rgb: RGB, alpha: Double) {
    var out = (rgb: RGB(r: 0, g: 0, b: 0), alpha: 1.0)
    mode.traits.performAsCurrent {
        let ui = UIColor(color).resolvedColor(with: mode.traits)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        out = (RGB(r: r, g: g, b: b), a)
    }
    return out
}

private func rgb(_ color: Color, _ mode: ContrastMode, over background: Color? = nil) -> RGB {
    let (value, alpha) = resolve(color, mode)
    guard alpha < 1, let background else { return value }
    return value.over(resolve(background, mode).rgb, alpha: alpha)
}

private func ratio(_ a: RGB, _ b: RGB) -> Double {
    let (hi, lo) = (max(a.luminance, b.luminance), min(a.luminance, b.luminance))
    return (hi + 0.05) / (lo + 0.05)
}

/// Contrast of `text` drawn on `background` (semi-transparent text is blended first).
private func contrast(_ text: Color, on background: Color, _ mode: ContrastMode) -> Double {
    ratio(rgb(text, mode, over: background), rgb(background, mode))
}

private let aa = 4.5

/// The surfaces text sits on.
private let surfaces: [(name: String, color: Color)] = [
    ("canvas", .canvas), ("card", .card), ("segment track", .segmentTrack),
    ("raised", .raised), ("modal", .modal),
]

// MARK: - Tests

@MainActor
struct ColorContrastTests {

    /// Guards the tests themselves: if the helper always read one mode, the
    /// dark-mode checks below would silently test light colours.
    @Test func theHelperReallySeesBothColourSchemes() {
        let light = rgb(.canvas, .light), dark = rgb(.canvas, .dark)
        #expect(abs(light.r - 1.0) < 0.01 && abs(light.b - 0.925) < 0.01)    // #FFF8EC
        #expect(abs(dark.r - 0.090) < 0.01 && abs(dark.b - 0.227) < 0.01)    // #17143A
    }

    @Test(arguments: ContrastMode.allCases)
    func mainAndSecondaryTextAreReadableOnEverySurface(mode: ContrastMode) {
        for (name, surface) in surfaces {
            let main = contrast(.ink, on: surface, mode)
            let secondary = contrast(.inkMuted, on: surface, mode)
            #expect(main >= aa, "ink on \(name): \(main)")
            #expect(secondary >= aa, "inkMuted on \(name): \(secondary)")
        }
    }

    @Test(arguments: ContrastMode.allCases)
    func colouredTextVariantsAreReadableOnEverySurface(mode: ContrastMode) {
        let variants: [(String, Color)] = [
            ("flameText", .flameText), ("aquaText", .aquaText), ("successText", .successText),
            ("coralText", .coralText), ("sunnyText", .sunnyText), ("purpleText", .purpleText),
        ]
        for (colorName, color) in variants {
            for (surfaceName, surface) in surfaces {
                let value = contrast(color, on: surface, mode)
                #expect(value >= aa, "\(colorName) on \(surfaceName): \(value)")
            }
        }
    }

    @Test(arguments: ContrastMode.allCases)
    func whiteTextOnTheButtonFillsIsReadable(mode: ContrastMode) {
        let fills: [(String, Color)] = [
            ("flameFill", .flameFill), ("aquaFill", .aquaFill),
            ("connPurpleFill", .connPurpleFill), ("coralFill", .coralFill),
        ]
        for (name, fill) in fills {
            let value = contrast(.white, on: fill, mode)
            #expect(value >= aa, "white on \(name): \(value)")
        }
    }

    /// The reason the `…Fill` and `…Text` colours exist: the bright brand
    /// colours alone are not readable with white text, on any surface.
    @Test func theBrightBrandColoursStillFailWithWhiteText() {
        for color in [Color.flame, .aqua, .success, .sunny, .coral] {
            #expect(contrast(.white, on: color, .light) < aa)
        }
    }

    @Test(arguments: ContrastMode.allCases)
    func theNewAndReviewChipsAreReadable(mode: ContrastMode) {
        let new = contrast(.chipNewText, on: .chipNewBg, mode)
        let review = contrast(.chipReviewText, on: .chipReviewBg, mode)
        #expect(new >= aa, "NEW chip: \(new)")
        #expect(review >= aa, "REVIEW chip: \(review)")
    }

    // MARK: Today's buttons

    @Test(arguments: ContrastMode.allCases)
    func thePlayPillAndTheSolvedPillAreReadable(mode: ContrastMode) {
        // Dark blue pill with light text (Today's game buttons and the finished vocab button).
        let pill = Color(light: 0x1F1B4D, dark: 0x151238)
        #expect(contrast(.offWhite, on: pill, mode) >= aa)
        #expect(contrast(.white, on: pill, mode) >= aa)
        // The light "Solved" pill with dark blue text.
        #expect(contrast(.ink, on: .segmentTrack, mode) >= aa)
        // The orange Play pill once the vocab lesson is done.
        #expect(contrast(.white, on: .flameFill, mode) >= aa)
    }

    // MARK: Pop-ups and pills

    /// The COMBO pop-up sits on yellow; orange text there failed in both modes.
    @Test(arguments: ContrastMode.allCases)
    func theComboPopupTextIsReadableOnYellow(mode: ContrastMode) {
        let indigo = Color(hex: 0x1F1B4D)   // the app's `Color.indigo` (SwiftUI has one too)
        #expect(contrast(indigo, on: .sunny, mode) >= aa)
        let sub = rgb(indigo.opacity(0.7), mode, over: .sunny)
        #expect(ratio(sub, rgb(.sunny, mode)) >= aa)
        // ...and the old orange really was unreadable there.
        #expect(contrast(.flame, on: .sunny, mode) < aa)
    }

    /// "Level 4" pills: purple text on a light purple wash (8%). The pill sits
    /// on the page background, cards and sheets (never on the beige segment track).
    @Test(arguments: ContrastMode.allCases)
    func theLevelPillTextIsReadable(mode: ContrastMode) {
        let pillSurfaces = surfaces.filter { ["canvas", "card", "modal"].contains($0.name) }
        for (name, surface) in pillSurfaces {
            let wash = rgb(Color.connPurple.opacity(0.08), mode, over: surface)
            let value = ratio(rgb(.purpleText, mode), wash)
            #expect(value >= aa, "purple pill on \(name): \(value)")
        }
    }

    /// Dark mode keeps the brand colours as text (they already pass there),
    /// so the dark look didn't change.
    @Test func darkModeTextVariantsAreTheBrandColours() {
        let pairs: [(Color, Color)] = [
            (.flameText, .flame), (.aquaText, .aqua), (.successText, .success),
            (.coralText, .coral), (.sunnyText, .sunny),
        ]
        for (variant, brand) in pairs {
            let a = rgb(variant, .dark), b = rgb(brand, .dark)
            #expect(abs(a.r - b.r) < 0.005 && abs(a.g - b.g) < 0.005 && abs(a.b - b.b) < 0.005)
        }
    }

    /// Light mode text variants are darker than the brand colours (that's the fix).
    @Test func lightModeTextVariantsAreDarkerThanTheBrandColours() {
        let pairs: [(Color, Color)] = [
            (.flameText, .flame), (.aquaText, .aqua), (.successText, .success),
            (.coralText, .coral), (.sunnyText, .sunny),
        ]
        for (variant, brand) in pairs {
            #expect(rgb(variant, .light).luminance < rgb(brand, .light).luminance)
        }
    }
}
