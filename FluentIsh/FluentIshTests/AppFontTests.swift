//
//  AppFontTests.swift
//  FluentIshTests
//
//  Dynamic Type support (AppFont in DesignSystem/Fonts.swift): which Apple text
//  style each size scales like, that the type scale and its fonts agree, and
//  that brand fonts are cached.
//

import SwiftUI
import UIKit
import Testing
@testable import FluentIsh

@MainActor
struct AppFontTests {

    // MARK: Which text style a size follows

    @Test(arguments: [
        (11.0, Font.TextStyle.caption2), (12.0, .caption), (13.0, .footnote), (13.9, .footnote), (14.0, .subheadline),
        (15.0, .subheadline), (16.0, .callout), (17.0, .body), (19.0, .body),
        (20.0, .title3), (22.0, .title2), (27.0, .title2), (28.0, .title),
        (32.0, .title), (34.0, .largeTitle), (60.0, .largeTitle),
    ])
    func sizeFollowsTheNearestTextStyle(size: Double, style: Font.TextStyle) {
        #expect(AppFont.jakarta(CGFloat(size), 500).scalesLike == style)
    }

    /// A bigger design size never follows a *smaller* text style, so headings
    /// never grow by a bigger share than the small text under them.
    @Test func biggerSizesFollowBiggerOrEqualStyles() {
        let order: [Font.TextStyle] = [.caption2, .caption, .footnote, .subheadline, .callout,
                                       .body, .title3, .title2, .title, .largeTitle]
        var lastRank = 0
        for size in stride(from: 9.0, through: 40.0, by: 0.5) {
            let rank = order.firstIndex(of: AppFont.jakarta(CGFloat(size), 500).scalesLike) ?? -1
            #expect(rank >= lastRank, "size \(size) went back to a smaller text style")
            lastRank = rank
        }
    }

    // MARK: The type scale

    @Test func everyTextStyleHasAFontOfItsOwnSize() {
        for style in TextStyle.allCases {
            #expect(style.font.size == style.size, "\(style) declares size \(style.size) but its font is \(style.font.size)")
        }
    }

    @Test func serifStylesUseFrauncesAndTheRestUseJakarta() {
        for style in TextStyle.allCases {
            let serif: Set<TextStyle> = [.serifHero, .serifTitle, .serifCard]
            #expect(style.font.family == (serif.contains(style) ? .fraunces : .jakarta))
        }
    }

    // MARK: AppFont

    @Test func italicKeepsSizeAndWeight() {
        let plain = AppFont.jakarta(15, 600)
        let slanted = plain.italic()
        #expect(slanted.isItalic)
        #expect(!plain.isItalic)
        #expect(slanted.size == 15 && slanted.weight == 600 && slanted.family == .jakarta)
    }

    @Test func defaultWeightIsMediumForJakartaAndBoldForFraunces() {
        #expect(AppFont.jakarta(13).weight == 500)
        #expect(AppFont.fraunces(22).weight == 700)
    }

    // MARK: The font cache

    @Test func theSameFontIsBuiltOnlyOnce() {
        FontRegistry.registerAll()
        let first = UIFont.brand(.jakarta, size: 13, weight: 600)
        let second = UIFont.brand(.jakarta, size: 13, weight: 600)
        #expect(first === second)
    }

    @Test func differentSizesWeightsAndFamiliesAreDifferentFonts() {
        FontRegistry.registerAll()
        let base = UIFont.brand(.jakarta, size: 13, weight: 600)
        #expect(base !== UIFont.brand(.jakarta, size: 14, weight: 600))
        #expect(base !== UIFont.brand(.jakarta, size: 13, weight: 800))
        #expect(base !== UIFont.brand(.fraunces, size: 13, weight: 600))
    }

    @Test func brandFontsComeBackAtTheRequestedSize() {
        FontRegistry.registerAll()
        #expect(UIFont.brand(.jakarta, size: 19, weight: 700).pointSize == 19)
        #expect(UIFont.brand(.fraunces, size: 32, weight: 800).pointSize == 32)
    }
}
