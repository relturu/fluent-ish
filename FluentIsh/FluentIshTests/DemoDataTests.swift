//
//  DemoDataTests.swift
//  FluentIshTests
//
//  The demo account's data (docs/plan.md "Demo mode"): dates follow `today`,
//  the streak is real, the Word Log has a spread of familiarity that matches
//  the review rules, and every language gets a demo.
//

import Foundation
import Testing
@testable import FluentIsh

// MARK: Helpers

private func words(_ count: Int, language: String = "es") -> [Word] {
    (0..<count).map { n in
        var w = Word(language: language, term: "palabra\(n)", lemma: "palabra\(n)", gender: nil, partOfSpeech: "noun",
                     definitionEn: "meaning \(n)", category: "Basics", level: "A2",
                     example: nil, exampleEn: nil, azure: nil)
        w.id = String(format: "w_%03d", n)
        return w
    }
}

private func demo(_ language: LearningLanguage = .spanish, wordCount: Int = 107,
                  today: String = "2026-12-04") -> DemoData.Bundle {
    DemoData.bundle(language: language, words: words(wordCount, language: language.rawValue), today: today,
                    now: ProgressRules.date(fromKey: today) ?? Date())
}

// MARK: Profile and progress

struct DemoProfileTests {
    @Test func theStreakEndsYesterdayAndMatchesTheLogs() {
        let bundle = demo()
        #expect(bundle.progress.lastActiveDate == "2026-12-03")
        #expect(bundle.progress.currentStreak == 14)
        // One log for each streak day, back to back, ending yesterday.
        let streakDays = (1...14).compactMap { ProgressRules.dayKey(adding: -$0, to: "2026-12-04") }
        let logDays = Set(bundle.dailyLogs.map(\.date))
        #expect(streakDays.allSatisfy(logDays.contains))
    }

    @Test func levelMatchesTheXP() {
        let bundle = demo()
        #expect(bundle.progress.level == ProgressRules.level(forXP: bundle.progress.xp).name)
        #expect(bundle.progress.level == "B1")
    }

    @Test func theWeekIsTheCurrentWeek() {
        #expect(demo(today: "2026-12-04").progress.weekId == ProgressRules.weekId(forKey: "2026-12-04"))
        #expect(demo(today: "2027-01-05").progress.weekId == ProgressRules.weekId(forKey: "2027-01-05"))
    }

    @Test func theProfileIsSofiaInTheChosenLanguage() {
        let bundle = demo(.french, wordCount: 14)
        #expect(bundle.user.displayName == "Sofía Martínez")
        #expect(bundle.user.targetLanguage == "fr")
        #expect(bundle.progress.language == "fr")
        #expect(bundle.progress.displayName == bundle.user.displayName)
        #expect(bundle.friendIds == ["u_maya", "u_lucas", "u_elena"])
    }

    @Test func otherLanguagesStartLowerThanSpanish() {
        #expect(demo(.italian, wordCount: 14).progress.xp < demo().progress.xp)
        #expect(demo(.italian, wordCount: 14).progress.level == "A2")
    }
}

// MARK: Daily logs

struct DemoLogTests {
    @Test func datesFollowToday() {
        #expect(demo(today: "2026-12-04").dailyLogs.map(\.date).max() == "2026-12-03")
        // In January the logs reach back into December.
        let january = demo(today: "2027-01-05")
        #expect(january.dailyLogs.map(\.date).max() == "2027-01-04")
        #expect(january.dailyLogs.contains { $0.date.hasPrefix("2026-12") })
    }

    @Test func todayIsLeftFreeToPlay() {
        #expect(!demo().dailyLogs.contains { $0.date == "2026-12-04" })
    }

    @Test func logsStayInTheQuestPathWindow() {
        let bundle = demo()
        let oldest = ProgressRules.dayKey(adding: -DemoData.logWindowDays, to: "2026-12-04") ?? ""
        #expect(bundle.dailyLogs.allSatisfy { $0.date >= oldest && $0.date < "2026-12-04" })
        #expect(Set(bundle.dailyLogs.map(\.date)).count == bundle.dailyLogs.count)      // one per day
    }

    @Test func daysDifferSoTheQuestPathHasShades() {
        let counts = Set(demo().dailyLogs.map { $0.gamesCompleted })
        #expect(counts.count > 1)
        #expect(demo().dailyLogs.allSatisfy { $0.vocabCompleted && $0.xpEarned > 0 && $0.minutesSpent > 0 })
    }

    @Test func aShorterStreakMeansFewerLogs() {
        #expect(demo(.portuguese, wordCount: 14).dailyLogs.count < demo().dailyLogs.count)
        #expect(demo(.portuguese, wordCount: 14).progress.currentStreak == 6)
    }
}

// MARK: Word log

struct DemoWordLogTests {
    @Test func spanishFillsALongLogUpToTheCap() {
        #expect(demo(wordCount: 107).wordProgress.count == DemoData.maxWords)
    }

    @Test func aSmallLanguageUsesEveryWordItHas() {
        #expect(demo(.french, wordCount: 14).wordProgress.count == 14)
    }

    @Test func wordsWithoutAnIdAreSkipped() {
        var list = words(5)
        list[2].id = nil
        let log = DemoData.wordProgress(language: .spanish, words: list, today: "2026-12-04")
        #expect(log.count == 4)
    }

    @Test func everyStatusAppears() {
        let statuses = Set(demo().wordProgress.map(\.status))
        #expect(statuses == [.mastered, .familiar, .learning])
    }

    @Test func eachWordsCountsEarnItsStatus() {
        for entry in demo().wordProgress {
            #expect(ProgressRules.status(forCorrect: entry.timesCorrect) == entry.status, "\(entry.wordId)")
            #expect(entry.timesSeen >= max(1, entry.timesCorrect))
        }
    }

    @Test func someWordsAreDueAndSomeAreNot() {
        let log = demo().wordProgress
        #expect(log.contains { $0.nextReview <= "2026-12-04" })
        #expect(log.contains { $0.nextReview > "2026-12-04" })
    }

    @Test func reviewDatesFollowTheInterval() throws {
        // The first word is mastered, last reviewed 1 day ago: next review 7 days after that.
        let first = try #require(demo().wordProgress.first)
        #expect(first.status == .mastered)
        #expect(first.nextReview == "2026-12-10")
    }

    @Test func wordsLearnedCountsFamiliarAndMastered() {
        let bundle = demo()
        let learned = bundle.wordProgress.filter { ProgressRules.isLearned($0.status) }.count
        #expect(bundle.progress.wordsLearned == learned)
        #expect(bundle.progress.reviewsCorrect <= bundle.progress.reviewsTotal)
    }

    @Test func theLogIsInWordIdOrderAndTheSameEveryTime() {
        let a = demo().wordProgress.map { "\($0.wordId):\($0.status):\($0.timesCorrect)" }
        let b = demo().wordProgress.map { "\($0.wordId):\($0.status):\($0.timesCorrect)" }
        #expect(a == b)
        #expect(a == a.sorted())
    }
}
