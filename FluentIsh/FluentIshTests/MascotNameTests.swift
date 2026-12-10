//
//  MascotNameTests.swift
//  FluentIshTests
//
//  The mascot is called Toto (it used to be Churro). Words shown to the player
//  must never use the old name.
//

import Foundation
import Testing
@testable import FluentIsh

@MainActor
struct MascotNameTests {

    @Test func noDailyGreetingMentionsTheOldName() {
        let days = (1...28).map { String(format: "2026-11-%02d", $0) }
        for language in LearningLanguage.allCases {
            for day in days {
                let greeting = TotoGreetings.forDay(day, language: language)
                #expect(!greeting.localizedCaseInsensitiveContains("churro"),
                        "\(language) on \(day): \(greeting)")
            }
        }
    }
}
