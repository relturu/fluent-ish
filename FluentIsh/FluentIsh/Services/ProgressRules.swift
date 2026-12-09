//
//  ProgressRules.swift
//  FluentIsh
//
//  Pure game rules from docs/plan.md "Defaults to implement". No Firebase, no
//  UI, so every rule can be unit tested (FluentIshTests/ProgressRulesTests).
//  Step 4 added dates, levels and streak display; step 5 adds week IDs,
//  streak updates, scoring, XP, word status, the 70/30 lesson mix, the
//  content-date fallback, and what one finished activity does to
//  `progress/{lang}` and `dailyLog/{lang_date}`.
//
//  `nonisolated`: FirestoreService runs these inside a Firestore transaction,
//  which calls back on a background thread, not the main actor.
//

import Foundation

nonisolated enum ProgressRules {

    // MARK: Days

    /// "Today" is the device's local calendar date, as `yyyy-MM-dd`.
    /// The same format is used in document IDs (`es_2026-11-04`) and in
    /// `lastActiveDate`, so string comparison works for ordering.
    static func dayKey(for date: Date = Date(), calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    /// Parses a `yyyy-MM-dd` key back to midnight local time.
    static func date(fromKey key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// The day before `key` (handles month and year boundaries).
    static func dayKey(before key: String, calendar: Calendar = .current) -> String? {
        guard let date = date(fromKey: key, calendar: calendar),
              let previous = calendar.date(byAdding: .day, value: -1, to: date) else { return nil }
        return dayKey(for: previous, calendar: calendar)
    }

    // MARK: Levels (words)

    /// Words-known floors (familiar + mastered) from plan.md:
    /// Level 1 0 · 2 5 · 3 15 · 4 30 · 5 50 · 6 75. Sized for the 83 Spanish
    /// words we have; add levels when there's more content.
    static let levelFloors = [0, 5, 15, 30, 50, 75]

    struct LevelInfo: Equatable {
        let number: Int           // 3
        let floor: Int            // words where this level starts
        let nextFloor: Int?       // nil at the top level
        let words: Int            // words counted (best ever)

        /// "3": what's stored in `progress.level` and shown after "Level".
        var name: String { "\(number)" }
        /// "4", nil at the top level.
        var nextName: String? { nextFloor == nil ? nil : "\(number + 1)" }

        /// 0…1 progress from this level's floor to the next one (1 at the top).
        var fraction: Double {
            guard let nextFloor else { return 1 }
            return Double(words - floor) / Double(nextFloor - floor)
        }

        /// Words still needed for the next level (0 at the top).
        var wordsToNext: Int { max(0, (nextFloor ?? words) - words) }
    }

    static func level(forWords words: Int) -> LevelInfo {
        let words = max(0, words)
        let index = levelFloors.lastIndex { words >= $0 } ?? 0
        let next = index + 1 < levelFloors.count ? levelFloors[index + 1] : nil
        return LevelInfo(number: index + 1, floor: levelFloors[index], nextFloor: next, words: words)
    }

    /// The words a level counts: the best ever, so it never goes down.
    static func levelWords(_ progress: LanguageProgress) -> Int {
        max(progress.bestWords ?? 0, progress.wordsLearned)
    }

    static func level(for progress: LanguageProgress) -> LevelInfo {
        level(forWords: levelWords(progress))
    }

    /// After words change: remember the best count and store the level.
    static func settlingLevel(_ progress: LanguageProgress) -> LanguageProgress {
        var p = progress
        p.bestWords = levelWords(p)
        p.level = level(for: p).name
        return p
    }

    // MARK: Gains (end-of-activity line)

    /// Order of word statuses: new 0 · learning 1 · familiar 2 · mastered 3.
    /// Used for "did this word get stronger?", least-familiar ordering and
    /// the Word Log's strength dots.
    static func rank(_ status: WordStatus) -> Int {
        switch status {
        case .new: 0
        case .learning: 1
        case .familiar: 2
        case .mastered: 3
        }
    }

    /// The one line under a recap: "+30 XP · 3 new words · 2 words stronger
    /// · 🔥 15 days". Only gains, never losses (plan.md, Dec 4); a part that
    /// is zero is left out, and nil means nothing went up (e.g. a replay).
    /// `streak` is the new streak when this activity extended it, else nil.
    static func gainSummary(xp: Int, newWords: Int, strongerWords: Int, streak: Int?) -> String? {
        var parts: [String] = []
        if xp > 0 { parts.append("+\(xp) XP") }
        if newWords > 0 { parts.append(newWords == 1 ? "1 new word" : "\(newWords) new words") }
        if strongerWords > 0 { parts.append(strongerWords == 1 ? "1 word stronger" : "\(strongerWords) words stronger") }
        if let streak, streak > 0 { parts.append(streak == 1 ? "🔥 1 day" : "🔥 \(streak) days") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    // MARK: Streak (display)

    /// The streak to show right now. The stored `currentStreak` only changes
    /// when the user earns XP, so if they skipped a whole day it's stale: the
    /// streak is broken and the app shows 0 until they play again.
    static func displayedStreak(current: Int, lastActiveDate: String, today: String) -> Int {
        if lastActiveDate == today || lastActiveDate == dayKey(before: today) {
            return current
        }
        return 0
    }

    /// True once the user has earned XP today (green dot on the flame).
    static func countedToday(lastActiveDate: String, today: String) -> Bool {
        lastActiveDate == today
    }

    // MARK: Week ID

    /// ISO week, Monday start: "2026-W45". Uses the ISO *week-year*, so
    /// Jan 1 2027 (a Friday) is "2026-W53", not "2027-W53".
    static func weekId(for date: Date = Date(), timeZone: TimeZone = .current) -> String {
        var iso = Calendar(identifier: .iso8601)
        iso.timeZone = timeZone
        let c = iso.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return String(format: "%04d-W%02d", c.yearForWeekOfYear!, c.weekOfYear!)
    }

    /// Week ID for a `yyyy-MM-dd` key (dates are local midnight).
    static func weekId(forKey key: String, calendar: Calendar = .current) -> String? {
        date(fromKey: key, calendar: calendar).map { weekId(for: $0, timeZone: calendar.timeZone) }
    }

    // MARK: Streak (update)

    /// The stored streak after earning XP today. plan.md: last active
    /// yesterday → +1; already today → no change; anything else → 1.
    static func nextStreak(current: Int, lastActiveDate: String, today: String) -> Int {
        if lastActiveDate == today { return max(current, 1) }
        if lastActiveDate == dayKey(before: today) { return current + 1 }
        return 1
    }

    /// Carries the most recent streak between language-specific progress docs
    /// without changing XP, word counts, or other language-specific progress.
    static func carryingStreak(from source: LanguageProgress?, into target: LanguageProgress) -> LanguageProgress {
        guard let source else { return target }

        var merged = target
        merged.longestStreak = max(source.longestStreak, target.longestStreak)
        if source.lastActiveDate > target.lastActiveDate {
            merged.currentStreak = source.currentStreak
            merged.lastActiveDate = source.lastActiveDate
        } else if source.lastActiveDate == target.lastActiveDate {
            merged.currentStreak = max(source.currentStreak, target.currentStreak)
        }
        return merged
    }

    // MARK: Scores (0…1)

    /// Connections: every mistake costs a quarter; 4 mistakes ends the game at 0.
    static func connectionsScore(mistakes: Int) -> Double {
        max(0, 1 - Double(mistakes) / 4)
    }

    /// Crossword: each hint costs 10%.
    static func crosswordScore(hintsUsed: Int) -> Double {
        max(0, 1 - 0.1 * Double(hintsUsed))
    }

    /// Word Cookies: always 1.0, since you can't lose. Hints cost XP
    /// (gameXP), not score.
    static func wordCookiesScore() -> Double { 1 }

    /// The vocab recap's 100-point scale for a score stored from 0 to 1.
    static func vocabScorePoints(score: Double) -> Int {
        Int((min(1, max(0, score)) * 100).rounded())
    }

    // MARK: XP

    static let vocabLessonXP = 30
    static let exerciseXP = 10
    static let gameMaxXP = 30
    static let hintPenaltyXP = 5

    /// A game is worth 30 × score, minus 5 per hint, never below 0. Rounded
    /// half-up, which matches the seeded logs (0.75 → 23 XP, 0.83 → 25 XP).
    static func gameXP(score: Double, hintsUsed: Int = 0) -> Int {
        max(0, Int((Double(gameMaxXP) * score).rounded()) - hintPenaltyXP * hintsUsed)
    }

    // MARK: Word status (spaced repetition)

    /// Days until a word comes back for review.
    static func reviewInterval(for status: WordStatus) -> Int {
        switch status {
        case .new, .learning: 1
        case .familiar: 3
        case .mastered: 7
        }
    }

    /// Status earned by a number of correct answers: 3 → familiar, 6 → mastered.
    static func status(forCorrect timesCorrect: Int) -> WordStatus {
        switch timesCorrect {
        case 6...: .mastered
        case 3...: .familiar
        default: .learning
        }
    }

    /// One step down after a wrong answer (never below learning once seen).
    static func demoted(_ status: WordStatus) -> WordStatus {
        switch status {
        case .mastered: .familiar
        case .familiar, .learning, .new: .learning
        }
    }

    /// "Words learned" counts familiar + mastered.
    static func isLearned(_ status: WordStatus) -> Bool {
        status == .familiar || status == .mastered
    }

    /// A word's progress after one answer (lesson card, game or exercise). Pass `nil` for
    /// a word the user has never seen.
    static func reviewed(_ word: WordProgress?, wordId: String, language: String,
                         correct: Bool, today: String, now: Date = Date()) -> WordProgress {
        var next = word ?? WordProgress(wordId: wordId, language: language, status: .new,
                                        timesSeen: 0, timesCorrect: 0, lastReviewed: nil, nextReview: today)
        next.timesSeen += 1
        if correct {
            next.timesCorrect += 1
            // Never demote on a correct answer, even if the count is behind
            // (e.g. seeded data, or a word that was knocked down earlier).
            next.status = higher(status(forCorrect: next.timesCorrect), higher(next.status, .learning))
        } else {
            next.status = demoted(next.status)
        }
        next.lastReviewed = now
        next.nextReview = dayKey(adding: reviewInterval(for: next.status), to: today) ?? today
        return next
    }

    /// One answer per word, so a transaction never writes the same
    /// wordProgress doc twice. A word counts as correct only if every answer
    /// about it was correct (e.g. a Connections tile in a wrong guess, then
    /// in the right one, counts as a miss). Keeps first-appearance order.
    static func mergedAnswers(_ answers: [VocabAnswer]) -> [VocabAnswer] {
        var order: [String] = []
        var correct: [String: Bool] = [:]
        for answer in answers {
            if let previous = correct[answer.wordId] {
                correct[answer.wordId] = previous && answer.correct
            } else {
                order.append(answer.wordId)
                correct[answer.wordId] = answer.correct
            }
        }
        return order.map { VocabAnswer(wordId: $0, correct: correct[$0] ?? false) }
    }

    // MARK: Familiarity (word bank restructure)

    /// The all-time bank sorted least familiar first, for exercises:
    /// 1. words due for review (nextReview today or earlier),
    /// 2. lower status (learning before familiar before mastered),
    /// 3. lower accuracy (timesCorrect ÷ timesSeen),
    /// 4. seen fewer times,
    /// 5. not reviewed for longer (never reviewed comes first),
    /// then word ID, so the order is the same on every launch.
    static func leastFamiliarFirst(_ words: [WordProgress], today: String) -> [WordProgress] {
        words.sorted { a, b in
            let aDue = a.nextReview <= today, bDue = b.nextReview <= today
            if aDue != bDue { return aDue }
            if rank(a.status) != rank(b.status) { return rank(a.status) < rank(b.status) }
            let aAccuracy = accuracy(a), bAccuracy = accuracy(b)
            if aAccuracy != bAccuracy { return aAccuracy < bAccuracy }
            if a.timesSeen != b.timesSeen { return a.timesSeen < b.timesSeen }
            let aLast = a.lastReviewed ?? .distantPast, bLast = b.lastReviewed ?? .distantPast
            if aLast != bLast { return aLast < bLast }
            return a.wordId < b.wordId
        }
    }

    /// Today's exercise order stays as it was at the first load of the day:
    /// answers given today change `wordProgress`, and re-ranking after a
    /// relaunch could move a word from one difficulty to another. Words from
    /// `earlier` keep their place (if still in the bank); words new since
    /// then follow in `ranked` order. No earlier order → `ranked`.
    static func keepingEarlierOrder(_ ranked: [String], earlier: [String]?) -> [String] {
        guard let earlier else { return ranked }
        let inBank = Set(ranked)
        let kept = earlier.filter { inBank.contains($0) }
        let keptSet = Set(kept)
        return kept + ranked.filter { !keptSet.contains($0) }
    }

    /// Share of answers that were right; 0 for a word never answered.
    static func accuracy(_ word: WordProgress) -> Double {
        word.timesSeen == 0 ? 0 : Double(word.timesCorrect) / Double(word.timesSeen)
    }

    private static func higher(_ a: WordStatus, _ b: WordStatus) -> WordStatus { rank(a) >= rank(b) ? a : b }

    static func dayKey(adding days: Int, to key: String, calendar: Calendar = .current) -> String? {
        guard let date = date(fromKey: key, calendar: calendar),
              let moved = calendar.date(byAdding: .day, value: days, to: date) else { return nil }
        return dayKey(for: moved, calendar: calendar)
    }

    // MARK: The daily deck

    /// Today's deck: the day's themed words, in their seeded order, the same
    /// for everyone. Reviewing moved to Skill Exercises (word bank
    /// restructure), so no review words are mixed in. A deck word the user
    /// has seen before (e.g. the same weekday last week) is marked as review.
    static func dailyDeck(newWordIds: [String], alreadySeen: Set<String>) -> LessonDeck {
        var unique: [String] = []
        for id in newWordIds where !unique.contains(id) { unique.append(id) }
        return LessonDeck(wordIds: unique, reviewIds: alreadySeen.intersection(unique))
    }

    // MARK: Content date fallback

    /// Which seeded day's content to show. Today's own content if it exists;
    /// otherwise the seeded day with the same weekday, so a 7-day seed loops
    /// weekly (Monday Nov 23 replays Monday Oct 26). Everyone gets the same
    /// theme on the same day and it changes at midnight. If no seeded day has
    /// today's weekday, rotate through the seeded days by day number instead.
    static func contentDay(today: String, available: [String], calendar: Calendar = .current) -> String? {
        let days = available.sorted()
        if days.contains(today) { return today }
        guard !days.isEmpty, let date = date(fromKey: today, calendar: calendar) else { return days.first }
        let weekday = calendar.component(.weekday, from: date)
        if let sameWeekday = days.first(where: { key in
            self.date(fromKey: key, calendar: calendar).map { calendar.component(.weekday, from: $0) } == weekday
        }) {
            return sameWeekday
        }
        let dayNumber = Int((date.timeIntervalSince1970 + Double(calendar.timeZone.secondsFromGMT(for: date))) / 86_400)
        return days[((dayNumber % days.count) + days.count) % days.count]
    }

    // MARK: Finishing an activity

    enum Activity {
        case vocab(score: Double)
        case game(key: String, result: GameResult)      // "connections" | "crossword" | "wordCookies"
        /// `result` is saved the first time only, for the results screen.
        case exercise(id: String, result: ExerciseResult? = nil)
    }

    /// Empty log for a day with no activity yet.
    static func emptyLog(date: String, language: String) -> DailyLog {
        DailyLog(date: date, language: language, vocabCompleted: false, vocabScore: nil,
                 games: [:], exercisesCompleted: [], xpEarned: 0, minutesSpent: 0)
    }

    /// XP this activity earns today. 0 if it was already finished today,
    /// so replaying a game can't farm XP.
    static func xp(for activity: Activity, log: DailyLog) -> Int {
        switch activity {
        case .vocab:
            return log.vocabCompleted ? 0 : vocabLessonXP
        case .game(let key, let result):
            guard log.games[key]?.status != .completed, result.status == .completed else { return 0 }
            return gameXP(score: result.score ?? 0, hintsUsed: result.hintsUsed ?? 0)
        case .exercise(let id, _):
            return log.exercisesCompleted.contains(id) ? 0 : exerciseXP
        }
    }

    /// Today's log after the activity. Minutes always count (the time was
    /// really spent), XP only the first time.
    static func applying(_ activity: Activity, xp: Int, minutes: Int, to log: DailyLog) -> DailyLog {
        var log = log
        switch activity {
        case .vocab(let score):
            if !log.vocabCompleted {
                log.vocabCompleted = true
                log.vocabScore = score
            }
        case .game(let key, let result):
            // A finished game is final; later saves don't overwrite it.
            if log.games[key]?.status != .completed { log.games[key] = result }
        case .exercise(let id, let result):
            // Like a finished game, the first finish is final.
            if !log.exercisesCompleted.contains(id) {
                log.exercisesCompleted.append(id)
                if let result {
                    var results = log.exerciseResults ?? [:]
                    results[id] = result
                    log.exerciseResults = results
                }
            }
        }
        log.xpEarned += xp
        log.minutesSpent += max(0, minutes)
        return log
    }

    /// Progress after earning `xp` today: lifetime XP, weekly XP (reset when
    /// the week changed), streak and longest streak. Earning 0 XP
    /// changes nothing, so it doesn't count as an active day.
    static func applying(xp: Int, to progress: LanguageProgress, today: String, weekId: String) -> LanguageProgress {
        guard xp > 0 else { return progress }
        var p = progress
        p.xp += xp
        p.weeklyXP = (p.weekId == weekId ? p.weeklyXP : 0) + xp
        p.weekId = weekId
        p.currentStreak = nextStreak(current: p.currentStreak, lastActiveDate: p.lastActiveDate, today: today)
        p.longestStreak = max(p.longestStreak, p.currentStreak)
        p.lastActiveDate = today
        return p
    }
}
