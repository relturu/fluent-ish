//
//  ReviewScheduleTests.swift
//  FluentIshTests
//
//  The small word-bank rules behind the review schedule (word bank
//  restructure): how long until a word comes back, which status a number of
//  right answers earns, demotion, accuracy and day arithmetic.
//

import Foundation
import Testing
@testable import FluentIsh

struct ReviewScheduleTests {
    @Test(arguments: [(WordStatus.new, 1), (.learning, 1), (.familiar, 3), (.mastered, 7)])
    func wordsComeBackAfterTheirIntervalInDays(status: WordStatus, days: Int) {
        #expect(ProgressRules.reviewInterval(for: status) == days)
    }

    @Test(arguments: [(0, WordStatus.learning), (2, .learning), (3, .familiar), (5, .familiar), (6, .mastered), (40, .mastered)])
    func correctAnswersEarnAStatus(correct: Int, status: WordStatus) {
        #expect(ProgressRules.status(forCorrect: correct) == status)
    }

    @Test func demotionIsOneStepAndStopsAtLearning() {
        #expect(ProgressRules.demoted(.mastered) == .familiar)
        #expect(ProgressRules.demoted(.familiar) == .learning)
        #expect(ProgressRules.demoted(.learning) == .learning)
        #expect(ProgressRules.demoted(.new) == .learning)
    }

    @Test func onlyFamiliarAndMasteredCountAsLearned() {
        #expect(ProgressRules.isLearned(.familiar) && ProgressRules.isLearned(.mastered))
        #expect(!ProgressRules.isLearned(.new) && !ProgressRules.isLearned(.learning))
    }

    @Test func aWrongAnswerSchedulesTheNextReviewByTheDemotedStatus() {
        let mastered = WordProgress(wordId: "w_x", language: "es", status: .mastered, timesSeen: 8, timesCorrect: 7,
                                    lastReviewed: nil, nextReview: "2026-11-30")
        let missed = ProgressRules.reviewed(mastered, wordId: "w_x", language: "es", correct: false, today: "2026-11-22")
        #expect(missed.status == .familiar)
        #expect(missed.nextReview == "2026-11-25")           // familiar: 3 days from today
    }
}

struct WordAccuracyTests {
    private func progress(seen: Int, correct: Int) -> WordProgress {
        WordProgress(wordId: "w_x", language: "es", status: .learning, timesSeen: seen, timesCorrect: correct,
                     lastReviewed: nil, nextReview: "2026-11-22")
    }

    @Test func neverAnsweredIsZeroNotADivisionByZero() {
        #expect(ProgressRules.accuracy(progress(seen: 0, correct: 0)) == 0)
    }

    @Test func isTheShareOfRightAnswers() {
        #expect(ProgressRules.accuracy(progress(seen: 4, correct: 3)) == 0.75)
        #expect(ProgressRules.accuracy(progress(seen: 5, correct: 5)) == 1)
    }
}

struct DayArithmeticTests {
    @Test func addsDaysAcrossAMonthAndYear() {
        #expect(ProgressRules.dayKey(adding: 1, to: "2026-11-30") == "2026-12-01")
        #expect(ProgressRules.dayKey(adding: 7, to: "2026-12-28") == "2027-01-04")
    }

    @Test func zeroAndNegativeDays() {
        #expect(ProgressRules.dayKey(adding: 0, to: "2026-11-22") == "2026-11-22")
        #expect(ProgressRules.dayKey(adding: -1, to: "2026-03-01") == "2026-02-28")
    }

    @Test func knowsLeapDays() {
        #expect(ProgressRules.dayKey(adding: 1, to: "2028-02-28") == "2028-02-29")
    }

    @Test func garbageIsNil() {
        #expect(ProgressRules.dayKey(adding: 1, to: "not-a-date") == nil)
    }
}
