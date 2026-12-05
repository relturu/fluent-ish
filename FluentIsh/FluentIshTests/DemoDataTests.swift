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

    @Test func levelMatchesTheWords() {
        let bundle = demo()
        #expect(bundle.progress.level == ProgressRules.level(for: bundle.progress).name)
        #expect(bundle.progress.bestWords == bundle.progress.wordsLearned)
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
        // Fewer seeded words → fewer known words → a lower level.
        #expect(Int(demo(.italian, wordCount: 14).progress.level)! < Int(demo().progress.level)!)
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

// MARK: The whole demo, every language

struct FullDemoTests {
    private func full(active: LearningLanguage = .spanish) -> DemoData.Demo {
        DemoData.fullDemo(active: active,
                          wordsByLanguage: [.spanish: words(107), .french: words(14, language: "fr"),
                                            .italian: words(14, language: "it"), .portuguese: words(14, language: "pt")],
                          today: "2026-12-04", now: ProgressRules.date(fromKey: "2026-12-04") ?? Date())
    }

    @Test func everyLanguageGetsItsOwnProgress() {
        let demo = full()
        #expect(demo.bundles.map(\.progress.language).sorted() == ["es", "fr", "it", "pt"])
        #expect(demo.bundles.allSatisfy { !$0.wordProgress.isEmpty && !$0.dailyLogs.isEmpty })
    }

    @Test func theProfilePointsAtTheActiveLanguage() {
        #expect(full(active: .spanish).user.targetLanguage == "es")
        #expect(full(active: .italian).user.targetLanguage == "it")
    }

    @Test func documentIdsNeverClashAcrossLanguages() {
        // dailyLog ids are "{language}_{date}" and wordProgress ids are word ids.
        let demo = full()
        let logIds = demo.bundles.flatMap { bundle in bundle.dailyLogs.map { "\($0.language)_\($0.date)" } }
        #expect(Set(logIds).count == logIds.count)
        let wordIds = demo.bundles.flatMap { $0.wordProgress.map(\.wordId) }
        #expect(wordIds.count == 75 + 14 * 3)
    }

    @Test func aLanguageWithNoWordsStillGetsProgressAndLogs() {
        let demo = DemoData.fullDemo(active: .spanish, wordsByLanguage: [.spanish: words(10)], today: "2026-12-04")
        #expect(demo.bundles.count == 4)
        #expect(demo.bundles.first { $0.progress.language == "fr" }?.wordProgress.isEmpty == true)
    }

    @Test func theWholeDemoFitsInOneBatch() {
        // Firestore batches take at most 500 writes: user + progress + word log + logs + friends.
        let demo = full()
        let writes = 1 + demo.bundles.count
            + demo.bundles.reduce(0) { $0 + $1.wordProgress.count + $1.dailyLogs.count } + demo.friendIds.count
        #expect(writes < 500)
    }
}

// MARK: The empty demo

struct EmptyDemoTests {
    @Test func skipsTheQuestionsAndIsReadyToFinish() {
        #expect(DemoData.emptyChoices.canFinish)
        #expect(DemoData.emptyChoices.language == "es")
    }

    @Test func startsAtLevel1WithNothingDone() {
        let progress = DemoData.emptyChoices.makeProgress(weekId: "2026-W49")
        #expect(progress.level == "1")
        #expect(progress.xp == 0 && progress.weeklyXP == 0)
        #expect(progress.currentStreak == 0 && progress.lastActiveDate.isEmpty)
        #expect(progress.wordsLearned == 0 && progress.reviewsTotal == 0)
    }

    @Test func hasANameAndAvatar() {
        let user = DemoData.emptyChoices.makeUser(uid: "abcd1234")
        #expect(user.displayName == "Demo")
        #expect(user.avatarInitials == "D")
        #expect(user.targetLanguage == "es")
    }
}

// MARK: Fake friend XP

struct FakeFriendTests {
    private func real(_ id: String, _ weeklyXP: Int, name: String = "x", week: String = "2026-W49") -> LeaderboardEntry {
        LeaderboardEntry(userId: id, progress: LanguageProgress(
            language: "es", level: "A1", xp: 0, weeklyXP: weeklyXP, weekId: week, currentStreak: 0, longestStreak: 0,
            lastActiveDate: "", wordsLearned: 0, reviewsCorrect: 0, reviewsTotal: 0, displayName: name, avatarInitials: "X"))
    }

    @Test func threeFriendsAreMadeUpForTheWeek() {
        let entries = DemoData.fakeFriendEntries(language: .spanish, weekId: "2026-W49")
        #expect(entries.map(\.userId) == ["u_maya", "u_lucas", "u_elena"])
        #expect(entries.allSatisfy { $0.progress.weekId == "2026-W49" && $0.progress.weeklyXP > 0 })
        #expect(entries.map(\.progress.displayName) == ["Maya Lin", "Lucas Ferreira", "Elena Rossi"])
    }

    @Test func theSameWeekGivesTheSameXPAndANewWeekChangesIt() {
        let a = DemoData.fakeFriendEntries(language: .spanish, weekId: "2026-W49").map(\.progress.weeklyXP)
        let b = DemoData.fakeFriendEntries(language: .spanish, weekId: "2026-W49").map(\.progress.weeklyXP)
        let next = DemoData.fakeFriendEntries(language: .spanish, weekId: "2026-W50").map(\.progress.weeklyXP)
        #expect(a == b)
        #expect(a != next)
    }

    @Test func xpStaysNearEachFriendsBase() {
        for week in ["2026-W49", "2026-W50", "2027-W01", "2027-W02"] {
            let xp = DemoData.fakeFriendEntries(language: .spanish, weekId: week).map(\.progress.weeklyXP)
            #expect((355...415).contains(xp[0]), "Maya \(week): \(xp[0])")
            #expect((120...180).contains(xp[1]), "Lucas \(week): \(xp[1])")
            #expect((240...300).contains(xp[2]), "Elena \(week): \(xp[2])")
        }
    }

    @Test func otherLanguagesHaveLowerXP() {
        let spanish = DemoData.fakeFriendEntries(language: .spanish, weekId: "2026-W49")
        let french = DemoData.fakeFriendEntries(language: .french, weekId: "2026-W49")
        #expect(french[0].progress.xp < spanish[0].progress.xp)
        #expect(french[0].progress.language == "fr")
    }

    @Test func mergingReplacesStaleRowsAndSortsByXP() {
        let stale = [real("u_maya", 385, week: "2026-W43"), real("me", 310, name: "Me"), real("someoneElse", 500)]
        let fake = DemoData.fakeFriendEntries(language: .spanish, weekId: "2026-W49")
        let merged = DemoData.mergedLeaderboard(real: stale, fake: fake)
        #expect(merged.count == 5)                                            // Maya once, not twice
        #expect(merged.filter { $0.userId == "u_maya" }.first?.progress.weekId == "2026-W49")
        #expect(merged.map(\.progress.weeklyXP) == merged.map(\.progress.weeklyXP).sorted(by: >))
        #expect(merged.contains { $0.userId == "me" } && merged.contains { $0.userId == "someoneElse" })
    }

    @Test func theDemoUserRanksInTheMiddleOfTheFriends() {
        // Sofía has 310 weekly XP: behind Maya (~385), ahead of Lucas (~150).
        let me = real("me", 310)
        let merged = DemoData.mergedLeaderboard(real: [me], fake: DemoData.fakeFriendEntries(language: .spanish, weekId: "2026-W49"))
        let rank = merged.firstIndex { $0.userId == "me" }
        #expect(rank != nil && rank! >= 1 && rank! <= 2)
    }
}

struct DemoFlagTests {
    @Test func bothDemosMarkTheAccount() {
        #expect(DemoData.emptyChoices.makeUser(uid: "abcd1234").demo == true)
        #expect(demo().user.demo == true)
    }

    @Test func aNormalAccountHasNoFlag() {
        #expect(OnboardingChoices(name: "Rel").makeUser(uid: "abcd1234").demo == nil)
    }
}
