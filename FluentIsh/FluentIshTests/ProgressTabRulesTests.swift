//
//  ProgressTabRulesTests.swift
//  FluentIshTests
//
//  The Progress tab's pure rules: the weekly XP chart, day summaries, Player
//  Stats labels, and the Word Log search, chips, order and word strength.
//

import Foundation
import Testing
@testable import FluentIsh

// MARK: Helpers

private let today = "2026-11-09"   // a Monday

private func log(_ date: String = today, vocab: Bool = false, games: [String: GameStatus] = [:],
                 exercises: [String] = [], minutes: Int = 0, xp: Int = 0) -> DailyLog {
    var log = ProgressRules.emptyLog(date: date, language: "es")
    log.vocabCompleted = vocab
    log.games = games.mapValues {
        GameResult(status: $0, score: nil, mistakes: nil, solvedGroups: nil, guesses: nil,
                   filledCells: nil, hintsUsed: nil)
    }
    log.exercisesCompleted = exercises
    log.minutesSpent = minutes
    log.xpEarned = xp
    return log
}

private func entry(_ id: String, term: String, lemma: String, definition: String, category: String,
                   status: WordStatus = .learning, reviewed: Date? = nil) -> WordLogEntry {
    let word = Word(language: "es", term: term, lemma: lemma, gender: nil, partOfSpeech: "noun",
                    definitionEn: definition, category: category, level: "B1",
                    example: nil, exampleEn: nil, azure: nil)
    return WordLogEntry(id: id, word: word, status: status, lastReviewed: reviewed)
}

private var sobremesa: WordLogEntry { entry("w_sobremesa", term: "la sobremesa", lemma: "sobremesa",
                              definition: "relaxed conversation at the table after a meal",
                              category: "Culture & Idioms") }
private var ademas: WordLogEntry { entry("w_ademas", term: "además", lemma: "además",
                           definition: "furthermore, besides", category: "Connector") }
private var cortado: WordLogEntry { entry("w_cortado", term: "el cortado", lemma: "cortado",
                            definition: "espresso cut with warm milk", category: "Café & Dining") }

// MARK: Weekly XP chart

struct WeeklyChartTests {
    @Test func weeksStartOnMonday() {
        #expect(ProgressTabRules.weekStart(of: "2026-11-09") == "2026-11-09")   // Monday
        #expect(ProgressTabRules.weekStart(of: "2026-11-12") == "2026-11-09")   // Thursday
        #expect(ProgressTabRules.weekStart(of: "2026-11-15") == "2026-11-09")   // Sunday
        #expect(ProgressTabRules.weekStart(of: "2026-12-04") == "2026-11-30")   // across a month
        #expect(ProgressTabRules.weekStart(of: "2027-01-01") == "2026-12-28")   // across a year
    }

    @Test func labelSpansMondayToSunday() {
        #expect(ProgressTabRules.weekLabel(start: "2026-11-30") == "Nov 30 – Dec 6")
    }

    @Test func barsAreMondayToSundayWithXP() {
        let logs = [log("2026-12-01", xp: 45), log("2026-12-04", vocab: true, xp: 30)]
        let week = ProgressTabRules.week(start: "2026-11-30", today: "2026-12-04", logs: logs)
        #expect(week.bars.map(\.weekday) == ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"])
        #expect(week.bars.map(\.xp) == [0, 45, 0, 0, 30, 0, 0])
        #expect(week.totalXP == 75)
        #expect(week.bars.filter(\.isToday).map(\.weekday) == ["Fri"])
        #expect(week.bars.filter(\.isFuture).map(\.weekday) == ["Sat", "Sun"])
    }

    @Test func eightWeeksOldestFirstEndingThisWeek() {
        let weeks = ProgressTabRules.weeks(today: "2026-12-04", logs: [])
        #expect(weeks.count == ProgressTabRules.chartWeeks)
        #expect(weeks.last?.start == "2026-11-30")
        #expect(weeks.first?.start == "2026-10-12")          // 7 weeks earlier
        #expect(weeks.allSatisfy { $0.bars.count == 7 && $0.totalXP == 0 })
    }

    @Test func loadingEnoughDaysCoversEveryWeek() {
        // The oldest Monday must be within the logs ProgressModel loads.
        let oldest = ProgressTabRules.weeks(today: "2026-11-15", logs: []).first!.start   // today is a Sunday
        let reach = ProgressRules.dayKey(adding: -(ProgressTabRules.chartDays - 1), to: "2026-11-15")!
        #expect(reach <= oldest)
    }

    @Test func logsLandInTheirOwnWeek() {
        let logs = [log("2026-11-24", xp: 20), log("2026-12-02", xp: 10)]
        let weeks = ProgressTabRules.weeks(today: "2026-12-04", logs: logs)
        #expect(weeks[weeks.count - 2].totalXP == 20)
        #expect(weeks[weeks.count - 1].totalXP == 10)
    }

    @Test func quietWeeksKeepAFloorOn50XP() {
        let quiet = ProgressTabRules.week(start: "2026-11-30", today: "2026-12-04", logs: [log("2026-12-01", xp: 10)])
        #expect(ProgressTabRules.chartMaxXP(quiet) == 50)
        let busy = ProgressTabRules.week(start: "2026-11-30", today: "2026-12-04", logs: [log("2026-12-01", xp: 120)])
        #expect(ProgressTabRules.chartMaxXP(busy) == 120)
    }

    @Test func summaryListsWhatWasDone() {
        #expect(ProgressTabRules.activitySummary(nil) == "No activity")
        #expect(ProgressTabRules.activitySummary(log()) == "No activity")
        #expect(ProgressTabRules.activitySummary(log(vocab: true, games: ["connections": .completed],
                                                     exercises: ["e1"], minutes: 12))
                == "Vocab lesson · 1 game · 1 exercise · 12 min")
        #expect(ProgressTabRules.activitySummary(log(games: ["connections": .completed, "wordCookies": .completed]))
                == "2 games")
    }
}

// MARK: Player Stats

struct PlayerStatsTests {
    @Test func wordStrengthDots() {
        #expect(ProgressTabRules.strength(.new) == 0)
        #expect(ProgressTabRules.strength(.learning) == 1)
        #expect(ProgressTabRules.strength(.familiar) == 2)
        #expect(ProgressTabRules.strength(.mastered) == 3)
    }

    @Test func levelLabelShowsWordsAndNextLevel() {
        #expect(ProgressTabRules.levelLabel(ProgressRules.level(forWords: 12)) == "12 / 15 words → Level 3")
        #expect(ProgressTabRules.levelLabel(ProgressRules.level(forWords: 0)) == "0 / 5 words → Level 2")
    }

    @Test func levelLabelAtTopLevel() {
        #expect(ProgressTabRules.levelLabel(ProgressRules.level(forWords: 80)) == "80 words · Top level")
    }
}

// MARK: Word Log

struct WordLogTests {
    let all = [sobremesa, ademas, cortado]

    @Test func chipsOnlyShowCategoriesTheUserHas() {
        #expect(ProgressTabRules.categories(in: all) == ["All", "Connector", "Café & Dining", "Culture & Idioms"])
        #expect(ProgressTabRules.categories(in: []) == ["All"])
    }

    @Test func unknownCategoriesGoLast() {
        let odd = entry("w_x", term: "x", lemma: "x", definition: "x", category: "Travel")
        #expect(ProgressTabRules.categories(in: [odd, ademas]) == ["All", "Connector", "Travel"])
    }

    @Test func categoryChipFilters() {
        let shown = ProgressTabRules.filter(all, category: "Connector", query: "")
        #expect(shown.map(\.id) == ["w_ademas"])
        #expect(ProgressTabRules.filter(all, category: "All", query: "").count == 3)
    }

    @Test func searchIgnoresCaseAndAccents() {
        #expect(ProgressTabRules.filter(all, category: "All", query: "ADEMAS").map(\.id) == ["w_ademas"])
        #expect(ProgressTabRules.filter(all, category: "All", query: "  sobremesa ").map(\.id) == ["w_sobremesa"])
    }

    @Test func searchLooksAtTheEnglishDefinition() {
        #expect(ProgressTabRules.filter(all, category: "All", query: "espresso").map(\.id) == ["w_cortado"])
    }

    @Test func searchAndChipCombine() {
        #expect(ProgressTabRules.filter(all, category: "Connector", query: "espresso").isEmpty)
    }

    @Test func newestReviewsFirstThenAlphabetical() {
        let older = entry("w_a", term: "a", lemma: "a", definition: "", category: "Connector",
                          reviewed: Date(timeIntervalSince1970: 1_000))
        let newer = entry("w_b", term: "b", lemma: "b", definition: "", category: "Connector",
                          reviewed: Date(timeIntervalSince1970: 2_000))
        let never1 = entry("w_z", term: "zz", lemma: "zz", definition: "", category: "Connector")
        let never2 = entry("w_c", term: "cc", lemma: "cc", definition: "", category: "Connector")
        let order = ProgressTabRules.sorted([never1, older, never2, newer]).map(\.id)
        #expect(order == ["w_b", "w_a", "w_c", "w_z"])
    }
}
