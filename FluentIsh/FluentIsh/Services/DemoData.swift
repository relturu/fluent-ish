//
//  DemoData.swift
//  FluentIsh
//
//  The pre-filled "demo account" (docs/plan.md "Demo mode"): Sofía's profile
//  with a few weeks of activity, so Progress, the Word Log and the Quest Path
//  have something to show. Pure data, no Firebase: DemoService writes it, and
//  FluentIshTests/DemoDataTests.swift checks it.
//
//  Everything is worked out from `today`, not copied from the seed (whose
//  dates are stuck in October), so the streak always ends yesterday and the
//  logs always cover the last weeks, whenever the demo is loaded. There is no
//  randomness: the same inputs give the same demo.
//
//  Works for every language. The Word Log is built from the language's own
//  `words`, so a language with few words (French, Italian and Portuguese have
//  14 each in the seed) gets a shorter log than Spanish.
//

import Foundation

nonisolated enum DemoData {
    /// Everything the demo writes for one language.
    struct Bundle {
        let user: AppUser
        let progress: LanguageProgress
        let wordProgress: [WordProgress]
        let dailyLogs: [DailyLog]
        /// Sofía's accepted friends from the seed (users/u_*), as Friend links.
        let friendIds: [String]
    }

    /// The demo persona. The uid stays the signed-in user's own.
    static let displayName = "Sofía Martínez"
    static let username = "sofia"
    static let avatarInitials = "SM"
    static let avatarColor = "#E8743B"
    static let friendIds = ["u_maya", "u_lucas", "u_elena"]

    /// The empty demo: onboarding answered with defaults (Spanish, A1, no XP),
    /// so the app starts from zero without asking the questions.
    static var emptyChoices: OnboardingChoices {
        OnboardingChoices(name: emptyDemoName, isDemo: true)
    }
    static let emptyDemoName = "Demo"

    /// Most words put in the Word Log (Spanish has more than this seeded).
    static let maxWords = 75
    /// The Quest Path looks at the last 28 daily logs.
    static let logWindowDays = 28

    // MARK: Per-language size

    /// Spanish is the full demo (B1); the other languages start lower
    /// because they have far less content.
    struct Scale {
        let xp: Int
        let weeklyXP: Int
        let streak: Int
    }

    static func scale(for language: LearningLanguage) -> Scale {
        switch language {
        case .spanish: Scale(xp: 1245, weeklyXP: 310, streak: 14)
        case .french, .italian, .portuguese: Scale(xp: 420, weeklyXP: 180, streak: 6)
        }
    }

    // MARK: Build

    /// The whole demo: every language gets its own progress, Word Log and
    /// logs (so switching language in Settings still shows demo data), and
    /// `active` is the one the profile points at.
    struct Demo {
        let user: AppUser
        let bundles: [Bundle]
        let friendIds: [String]
    }

    static func fullDemo(active: LearningLanguage, wordsByLanguage: [LearningLanguage: [Word]], today: String,
                         now: Date = Date(), calendar: Calendar = .current) -> Demo {
        let bundles = LearningLanguage.allCases.map {
            bundle(language: $0, words: wordsByLanguage[$0] ?? [], today: today, now: now, calendar: calendar)
        }
        let user = bundles.first { $0.user.targetLanguage == active.rawValue }?.user ?? bundles[0].user
        return Demo(user: user, bundles: bundles, friendIds: friendIds)
    }

    /// `words` is every word of `language` (the Word Log is made from them).
    static func bundle(language: LearningLanguage, words: [Word], today: String,
                       now: Date = Date(), calendar: Calendar = .current) -> Bundle {
        let scale = scale(for: language)
        let wordProgress = wordProgress(language: language, words: words, today: today, now: now, calendar: calendar)
        let logs = dailyLogs(language: language, streak: scale.streak, today: today, calendar: calendar)

        let user = AppUser(displayName: displayName, username: username, avatarInitials: avatarInitials,
                           avatarColor: avatarColor, nativeLanguage: "en", targetLanguage: language.rawValue,
                           settings: UserSettings(dailyGoalMinutes: 10),
                           createdAt: calendar.date(byAdding: .day, value: -90, to: now) ?? now,
                           demo: true)

        let wordsLearned = wordProgress.filter { ProgressRules.isLearned($0.status) }.count
        let progress = LanguageProgress(
            language: language.rawValue,
            level: ProgressRules.level(forWords: wordsLearned).name,
            xp: scale.xp,
            weeklyXP: scale.weeklyXP,
            weekId: ProgressRules.weekId(forKey: today, calendar: calendar) ?? ProgressRules.weekId(),
            currentStreak: scale.streak,
            longestStreak: scale.streak,
            lastActiveDate: ProgressRules.dayKey(before: today, calendar: calendar) ?? today,
            wordsLearned: wordsLearned,
            reviewsCorrect: wordProgress.reduce(0) { $0 + $1.timesCorrect },
            reviewsTotal: wordProgress.reduce(0) { $0 + $1.timesSeen },
            displayName: displayName,
            avatarInitials: avatarInitials,
            bestWords: wordsLearned)

        return Bundle(user: user, progress: progress, wordProgress: wordProgress, dailyLogs: logs, friendIds: friendIds)
    }

    // MARK: Word log

    /// A spread of familiarity, by position in the (id-sorted) word list:
    /// 2 in 10 mastered, 3 familiar, 4 learning and 1 barely seen. Each word's
    /// counts earn exactly its status (`ProgressRules.status(forCorrect:)`),
    /// it was last reviewed 1-12 days ago, and comes back after its interval
    /// (`reviewInterval`), so some are due today or overdue.
    static func wordProgress(language: LearningLanguage, words: [Word], today: String,
                             now: Date = Date(), calendar: Calendar = .current) -> [WordProgress] {
        let chosen = words.filter { $0.id != nil }.sorted { ($0.id ?? "") < ($1.id ?? "") }.prefix(maxWords)
        return chosen.enumerated().map { index, word in
            let status: WordStatus
            let correct: Int
            switch index % 10 {
            case 0, 1:
                status = .mastered; correct = 6 + index % 4
            case 2, 3, 4:
                status = .familiar; correct = 3 + index % 3
            case 5, 6, 7, 8:
                status = .learning; correct = index % 3
            default:
                status = .learning; correct = 0
            }
            let seen = status == .learning ? correct + 1 + index % 3 : correct + index % 3
            let daysAgo = 1 + index % 12
            let lastKey = ProgressRules.dayKey(adding: -daysAgo, to: today, calendar: calendar) ?? today
            return WordProgress(
                wordId: word.id ?? "", language: language.rawValue, status: status,
                timesSeen: seen, timesCorrect: correct,
                lastReviewed: calendar.date(byAdding: .day, value: -daysAgo, to: now),
                nextReview: ProgressRules.dayKey(adding: ProgressRules.reviewInterval(for: status),
                                                 to: lastKey, calendar: calendar) ?? today)
        }
    }

    // MARK: Daily logs

    /// One log per day for the `streak` days ending yesterday (so the streak
    /// is real), then every other day further back up to 28 days. Today has
    /// no log, so the demo can play it. Activity varies by day so the Quest
    /// Path shows different shades.
    static func dailyLogs(language: LearningLanguage, streak: Int, today: String,
                          calendar: Calendar = .current) -> [DailyLog] {
        var logs: [DailyLog] = []
        for daysAgo in 1...logWindowDays {
            // Inside the streak every day counts; before it, every other day.
            let active = daysAgo <= streak || daysAgo % 2 == 0
            guard active, let day = ProgressRules.dayKey(adding: -daysAgo, to: today, calendar: calendar) else { continue }
            logs.append(log(language: language, day: day, variant: daysAgo))
        }
        return logs
    }

    private static func log(language: LearningLanguage, day: String, variant: Int) -> DailyLog {
        func done(_ score: Double, mistakes: Int? = nil, hints: Int? = nil, solved: [Int]? = nil) -> GameResult {
            GameResult(status: .completed, score: score, mistakes: mistakes, solvedGroups: solved, guesses: nil,
                       filledCells: nil, hintsUsed: hints)
        }
        var games: [String: GameResult] = [:]
        // Cycle through 1-3 finished games, so the shade varies.
        let gameCount = 1 + variant % 3
        if gameCount >= 1 { games["connections"] = done([1, 0.75, 0.5][variant % 3], mistakes: variant % 3, solved: [0, 1, 2, 3]) }
        if gameCount >= 2 { games["wordCookies"] = done(1, hints: variant % 2) }
        if gameCount >= 3 { games["crossword"] = done(1, hints: 0) }

        let exercises = variant % 2 == 0
            ? ["gen_fillBlank_easy", "gen_definitionMatch_easy"]
            : ["gen_sentenceBuilder_easy"]

        return DailyLog(date: day, language: language.rawValue, vocabCompleted: true,
                        vocabScore: 0.8 + Double(variant % 3) * 0.05, games: games,
                        exercisesCompleted: exercises, xpEarned: 40 + (variant % 4) * 15,
                        minutesSpent: 8 + variant % 5)
    }

    // MARK: Fake friend XP (Friends tab, demo accounts only)

    /// The seeded friends' progress docs are stuck in last October's week, and
    /// the app can't write another user's data, so a demo account shows these
    /// people with made-up XP for the current week instead.
    private struct FakeFriend {
        let id: String, name: String, initials: String, xp: Int, weeklyBase: Int, streak: Int, words: Int
    }
    private static let fakeFriends = [
        FakeFriend(id: "u_maya", name: "Maya Lin", initials: "ML", xp: 1820, weeklyBase: 385, streak: 21, words: 62),
        FakeFriend(id: "u_lucas", name: "Lucas Ferreira", initials: "LF", xp: 640, weeklyBase: 150, streak: 3, words: 9),
        FakeFriend(id: "u_elena", name: "Elena Rossi", initials: "ER", xp: 980, weeklyBase: 270, streak: 6, words: 22),
    ]

    /// Weekly XP varies by up to ±30 around each friend's base, from the week
    /// and friend alone: stable all week, different next week, no randomness.
    static func fakeWeeklyXP(base: Int, friendId: String, weekId: String) -> Int {
        var rng = SeededGenerator(seed: "\(weekId)|\(friendId)")
        return max(0, base + Int(rng.next() % 61) - 30)
    }

    /// Leaderboard rows for the three friends, for `weekId`. Other languages
    /// have less content, so their friends sit at a third of the XP.
    static func fakeFriendEntries(language: LearningLanguage, weekId: String) -> [LeaderboardEntry] {
        let divisor = language == .spanish ? 1 : 3
        return fakeFriends.map { friend in
            let xp = friend.xp / divisor
            let words = friend.words / divisor
            return LeaderboardEntry(userId: friend.id, progress: LanguageProgress(
                language: language.rawValue, level: ProgressRules.level(forWords: words).name, xp: xp,
                weeklyXP: fakeWeeklyXP(base: friend.weeklyBase / divisor, friendId: friend.id, weekId: weekId),
                weekId: weekId, currentStreak: friend.streak / divisor, longestStreak: friend.streak / divisor,
                lastActiveDate: "", wordsLearned: words, reviewsCorrect: 0, reviewsTotal: 0,
                displayName: friend.name, avatarInitials: friend.initials, bestWords: words))
        }
    }

    /// The real leaderboard with the fake friends in place of any real rows
    /// for the same people, best first (ties keep the real order).
    static func mergedLeaderboard(real: [LeaderboardEntry], fake: [LeaderboardEntry]) -> [LeaderboardEntry] {
        let fakeIds = Set(fake.map(\.userId))
        let combined = real.filter { !fakeIds.contains($0.userId) } + fake
        return combined.enumerated()
            .sorted { ($0.element.progress.weeklyXP, $1.offset) > ($1.element.progress.weeklyXP, $0.offset) }
            .map(\.element)
    }
}
