//
//  HowToPlayTests.swift
//  FluentIshTests
//

import Foundation
import Testing
@testable import FluentIsh

@MainActor
struct HowToPlayTests {
    /// A throwaway store, so the test never touches the app's real settings.
    private func makeDefaults() -> UserDefaults {
        let name = "HowToPlayTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func forgetSeenClearsEveryPopupFlag() {
        let defaults = makeDefaults()
        defaults.set(true, forKey: "seenHowToPlay.wordCookies")
        defaults.set(true, forKey: "seenHowToPlay.fillBlank")

        HowToPlaySheet.forgetSeen(in: defaults)

        #expect(defaults.object(forKey: "seenHowToPlay.wordCookies") == nil)
        #expect(defaults.object(forKey: "seenHowToPlay.fillBlank") == nil)
    }

    @Test func forgetSeenLeavesOtherSettingsAlone() {
        let defaults = makeDefaults()
        defaults.set(true, forKey: "seenHowToPlay.sentenceBuilder")
        defaults.set("travel", forKey: "motivation")
        defaults.set(15, forKey: "dailyGoalMinutes")

        HowToPlaySheet.forgetSeen(in: defaults)

        #expect(defaults.string(forKey: "motivation") == "travel")
        #expect(defaults.integer(forKey: "dailyGoalMinutes") == 15)
    }
}
