//
//  Fonts.swift
//  FluentIsh
//
//  The design uses two Google Fonts (both SIL Open Font License, licence files
//  are next to the .ttf files in Resources/Fonts):
//    - Plus Jakarta Sans: everything (UI, body, headings)
//    - Fraunces: the friendly serif in "¡Hola, Sofía!", "Daily Vocab", modal titles
//
//  Both are *variable* fonts: one file holds every weight, and we ask for an
//  exact weight (e.g. 800) through the font's "wght" axis. That's why we build
//  fonts through UIFontDescriptor instead of Font.custom(name:size:).
//
//  The fonts are registered at launch (FontRegistry.registerAll) instead of
//  listed under UIAppFonts in Info.plist, because this project generates its
//  Info.plist from build settings and that key can't be set there.
//

import SwiftUI
import UIKit
import CoreText

enum FontRegistry {
    private static let files = ["PlusJakartaSans", "Fraunces"]

    /// Call once, before any view is drawn (FluentIshApp.init).
    static func registerAll() {
        for name in files {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else {
                assertionFailure("Missing font file \(name).ttf in the app bundle")
                continue
            }
            var error: Unmanaged<CFError>?
            if !CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) {
                // Error 105 = already registered (e.g. SwiftUI previews); harmless.
                let cfError = error?.takeRetainedValue()
                if let cfError, CFErrorGetCode(cfError) != 105 {
                    print("⚠️ Font \(name) failed to register: \(cfError)")
                }
            }
        }
    }
}

enum FontFamily: String {
    case jakarta = "Plus Jakarta Sans"
    case fraunces = "Fraunces"
}

extension UIFont {
    /// Builds a variable-font instance at an exact CSS-style weight (400…800).
    /// Results are cached: views ask for the same few (family, size, weight)
    /// combinations on every redraw, and building one goes through a font
    /// descriptor each time. `NSCache` is thread-safe.
    static func brand(_ family: FontFamily, size: CGFloat, weight: Int) -> UIFont {
        let key = "\(family.rawValue)|\(size)|\(weight)" as NSString
        if let cached = brandCache.object(forKey: key) { return cached }
        let font = makeBrand(family, size: size, weight: weight)
        brandCache.setObject(font, forKey: key)
        return font
    }

    private static let brandCache = NSCache<NSString, UIFont>()

    private static func makeBrand(_ family: FontFamily, size: CGFloat, weight: Int) -> UIFont {
        // OpenType axis tags as 4-byte integers: 'wght' and 'opsz'.
        let wghtAxis = 0x7767_6874
        let opszAxis = 0x6F70_737A
        var variations: [Int: CGFloat] = [wghtAxis: CGFloat(weight)]
        if family == .fraunces {
            // Fraunces changes shape with size ("optical size"). Browsers set it
            // to the font size automatically; we do the same so headings match.
            variations[opszAxis] = min(max(size, 9), 144)
        }
        let descriptor = UIFontDescriptor(fontAttributes: [
            .family: family.rawValue,
            UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): variations,
        ])
        return UIFont(descriptor: descriptor, size: size)
    }
}

/// A brand font that grows with the user's text size (Settings → Display &
/// Brightness → Text Size, or Accessibility → Larger Text).
///
/// Use it exactly like a SwiftUI font: `.font(.jakarta(15, 700))`. The size you
/// write is the size at the default setting. A view modifier (below) reads the
/// user's Dynamic Type setting and scales it the way Apple's own text styles
/// scale: small text grows by a bigger share than large headings, so a 34pt
/// title doesn't become huge.
///
/// (A plain `Font` built from a `UIFont` has a fixed size, which is why this
/// type exists.)
struct AppFont: Equatable {
    var family: FontFamily
    var size: CGFloat
    var weight: Int
    var isItalic = false

    /// Plus Jakarta Sans at an exact weight: `.jakarta(15, 700)`.
    static func jakarta(_ size: CGFloat, _ weight: Int = 500) -> AppFont {
        AppFont(family: .jakarta, size: size, weight: weight)
    }

    /// Fraunces serif at an exact weight: `.fraunces(32, 800)`.
    static func fraunces(_ size: CGFloat, _ weight: Int = 700) -> AppFont {
        AppFont(family: .fraunces, size: size, weight: weight)
    }

    func italic() -> AppFont {
        var copy = self
        copy.isItalic = true
        return copy
    }

    /// Which of Apple's text styles this size scales like.
    var scalesLike: Font.TextStyle {
        switch size {
        case ..<11.5: .caption2
        case ..<12.5: .caption
        case ..<14: .footnote
        case ..<15.5: .subheadline
        case ..<16.5: .callout
        case ..<19.5: .body
        case ..<21.5: .title3
        case ..<27.5: .title2
        case ..<33.5: .title
        default: .largeTitle
        }
    }

    /// The font at a given point size.
    func font(at pointSize: CGFloat) -> Font {
        let base = Font(UIFont.brand(family, size: pointSize, weight: weight))
        return isItalic ? base.italic() : base
    }

    /// At its design size, never scaled. Only for the rare place that needs a
    /// real `Font` and can't use the modifier (e.g. styled `Text` that's
    /// glued into another `Text`).
    var fixed: Font { font(at: size) }
}

/// Applies an `AppFont`, scaled by the current Dynamic Type setting.
/// `@ScaledMetric` re-reads the environment, so the text updates live when
/// the user changes the setting.
private struct ScaledAppFont: ViewModifier {
    let appFont: AppFont
    @ScaledMetric private var size: CGFloat

    init(_ appFont: AppFont) {
        self.appFont = appFont
        _size = ScaledMetric(wrappedValue: appFont.size, relativeTo: appFont.scalesLike)
    }

    func body(content: Content) -> some View {
        content.font(appFont.font(at: size))
    }
}

extension View {
    /// `.font(.jakarta(13, 600))`: a brand font that scales with Dynamic Type.
    func font(_ appFont: AppFont) -> some View {
        modifier(ScaledAppFont(appFont))
    }
}
