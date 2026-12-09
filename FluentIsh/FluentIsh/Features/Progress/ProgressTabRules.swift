//
//  ProgressTabRules.swift
//  FluentIsh
//
//  The pure logic behind the Progress tab: the weekly XP chart, the summary
//  line for a day, the Word Log search, chips and word strength, and the
//  level text in Player Stats. No UI and no Firebase, so every rule is
//  unit tested (FluentIshTests/ProgressTabRulesTests.swift).
//
//  `nonisolated` for the same reason as ProgressRules: the project defaults
//  to MainActor, and tests call these from any thread.
//

import Foundation

/// One bar on the weekly XP chart: a calendar day and the XP earned on it.
nonisolated struct DayBar: Identifiable {
    let date: String          // "2026-12-01"
    let weekday: String       // "Mon" … "Sun"
    let xp: Int               // dailyLog.xpEarned, 0 when there's no log
    let isToday: Bool
    let isFuture: Bool        // later this week: drawn empty
    let log: DailyLog?

    var id: String { date }
}

/// One page of the chart: Monday to Sunday.
nonisolated struct WeekChart: Identifiable {
    let start: String         // the Monday, "2026-11-30"
    let label: String         // "Nov 30 – Dec 6"
    let bars: [DayBar]        // 7, Monday first

    var id: String { start }
    var totalXP: Int { bars.reduce(0) { $0 + $1.xp } }
}

/// One row in the Word Log: the word's content plus how well the user knows it.
nonisolated struct WordLogEntry: Identifiable {
    let id: String            // word ID, e.g. "w_sobremesa"
    let word: Word
    let status: WordStatus
    let lastReviewed: Date?
}

nonisolated enum ProgressTabRules {

    // MARK: Weekly XP chart

    /// How many weeks you can swipe back through (this week included).
    static let chartWeeks = 8
    /// Days of logs to load so every chart week is complete.
    static let chartDays = chartWeeks * 7

    static let weekdayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    /// The Monday of the week `day` is in (ISO weeks start on Monday, like `weekId`).
    static func weekStart(of day: String, calendar: Calendar = .current) -> String {
        guard let date = ProgressRules.date(fromKey: day, calendar: calendar) else { return day }
        let weekday = calendar.component(.weekday, from: date)     // 1 Sun … 7 Sat
        let sinceMonday = (weekday + 5) % 7
        return ProgressRules.dayKey(adding: -sinceMonday, to: day, calendar: calendar) ?? day
    }

    /// "Nov 30 – Dec 6". English month names, so tests don't depend on the device language.
    static func weekLabel(start: String, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "MMM d"
        guard let first = ProgressRules.date(fromKey: start, calendar: calendar),
              let last = calendar.date(byAdding: .day, value: 6, to: first) else { return start }
        return "\(formatter.string(from: first)) – \(formatter.string(from: last))"
    }

    /// One week's bars. Days after today have no XP yet and are marked future.
    static func week(start: String, today: String, logs: [DailyLog], calendar: Calendar = .current) -> WeekChart {
        let byDate = Dictionary(logs.map { ($0.date, $0) }, uniquingKeysWith: { first, _ in first })
        let bars = (0..<7).map { index -> DayBar in
            let date = ProgressRules.dayKey(adding: index, to: start, calendar: calendar) ?? start
            let log = byDate[date]
            return DayBar(date: date, weekday: weekdayNames[index], xp: max(0, log?.xpEarned ?? 0),
                          isToday: date == today, isFuture: date > today, log: log)
        }
        return WeekChart(start: start, label: weekLabel(start: start, calendar: calendar), bars: bars)
    }

    /// The last `count` weeks, oldest first, so the current week is the last page.
    static func weeks(today: String, logs: [DailyLog], count: Int = chartWeeks,
                      calendar: Calendar = .current) -> [WeekChart] {
        let thisMonday = weekStart(of: today, calendar: calendar)
        return (0..<count).reversed().map { back in
            let start = ProgressRules.dayKey(adding: -7 * back, to: thisMonday, calendar: calendar) ?? thisMonday
            return week(start: start, today: today, logs: logs, calendar: calendar)
        }
    }

    /// Top of the chart's y axis: the week's best day, but at least 50 XP so
    /// an empty or quiet week doesn't stretch tiny bars to full height.
    static func chartMaxXP(_ week: WeekChart) -> Int {
        max(50, week.bars.map(\.xp).max() ?? 0)
    }

    /// Same count as `DailyLog.gamesCompleted`, written out here because that
    /// computed property is main-actor isolated and these rules aren't.
    static func gamesCompleted(_ log: DailyLog) -> Int {
        log.games.values.filter { $0.status == .completed }.count
    }

    /// "Vocab lesson · 2 games · 1 exercise · 12 min", or "No activity".
    static func activitySummary(_ log: DailyLog?) -> String {
        guard let log else { return "No activity" }
        var parts: [String] = []
        if log.vocabCompleted { parts.append("Vocab lesson") }
        let games = gamesCompleted(log)
        if games > 0 { parts.append(games == 1 ? "1 game" : "\(games) games") }
        let exercises = log.exercisesCompleted.count
        if exercises > 0 { parts.append(exercises == 1 ? "1 exercise" : "\(exercises) exercises") }
        if log.minutesSpent > 0 { parts.append("\(log.minutesSpent) min") }
        return parts.isEmpty ? "No activity" : parts.joined(separator: " · ")
    }

    // MARK: Player Stats

    /// "12 / 15 words → Level 4" (plan.md: levels count words you know).
    static func levelLabel(_ level: ProgressRules.LevelInfo) -> String {
        guard let nextFloor = level.nextFloor, let nextName = level.nextName else {
            return "\(level.words) words · Top level"
        }
        return "\(level.words) / \(nextFloor) words → Level \(nextName)"
    }

    // MARK: Word strength

    /// How many of the three Word Log dots are filled: learning 1,
    /// familiar 2, mastered 3 (a word that is only "new" shows 0).
    static func strength(_ status: WordStatus) -> Int { ProgressRules.rank(status) }

    // MARK: Word Log

    static let allCategory = "All"

    /// The categories in seed/words.json: the mockup's chip order, then the
    /// daily themes' topics in weekday order (Sun–Fri), then starter words.
    static let knownCategories = ["Connector", "Café & Dining", "Daily Verb", "Culture & Idioms",
                                  "Shopping", "Around Town", "Home", "Celebrations", "Work", "Free Time",
                                  "Basics"]

    /// "All", then only the categories the user actually has words in, so a
    /// chip never leads to an empty list. Unknown categories go at the end.
    static func categories(in entries: [WordLogEntry]) -> [String] {
        let present = Set(entries.map(\.word.category))
        let known = knownCategories.filter(present.contains)
        let extra = present.subtracting(knownCategories).sorted()
        return [allCategory] + known + extra
    }

    /// Words matching the chip and the search box. Search ignores case and
    /// accents ("ademas" finds "además") and looks at the Spanish term, its
    /// lemma and the English definition.
    static func filter(_ entries: [WordLogEntry], category: String, query: String) -> [WordLogEntry] {
        let needle = normalized(query.trimmingCharacters(in: .whitespacesAndNewlines))
        return entries.filter { entry in
            if category != allCategory && entry.word.category != category { return false }
            if needle.isEmpty { return true }
            return [entry.word.term, entry.word.lemma, entry.word.definitionEn]
                .contains { normalized($0).contains(needle) }
        }
    }

    /// Most recently reviewed first; never-reviewed words last, A–Z.
    static func sorted(_ entries: [WordLogEntry]) -> [WordLogEntry] {
        entries.sorted { a, b in
            switch (a.lastReviewed, b.lastReviewed) {
            case let (x?, y?) where x != y: return x > y
            case (.some, nil): return true
            case (nil, .some): return false
            default: return normalized(a.word.lemma) < normalized(b.word.lemma)
            }
        }
    }

    /// Words shown on one Word Log page.
    static let wordsPerPage = 10

    /// How many pages `count` words need (always at least 1, so an empty list still has a page 0).
    static func pageCount(_ count: Int, perPage: Int = wordsPerPage) -> Int {
        max(1, (count + perPage - 1) / perPage)
    }

    /// The words on `page` (0-based). A page past the end is clamped to the last one.
    static func page<T>(_ items: [T], page: Int, perPage: Int = wordsPerPage) -> [T] {
        let index = min(max(0, page), pageCount(items.count, perPage: perPage) - 1)
        let start = index * perPage
        return Array(items[start..<min(items.count, start + perPage)])
    }

    static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "es"))
    }
}
