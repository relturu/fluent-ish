//
//  FirestoreModels.swift
//  FluentIsh
//
//  One Codable struct per Firestore document type (see docs/plan.md).
//  Field names must match the documents exactly. If you rename one, update
//  docs/plan.md, scripts/schemas.js and the seed data in the same change.
//
//  Conformances are `nonisolated Codable`: the project defaults to MainActor
//  isolation, but Firestore decodes on a background thread. Marking the whole
//  struct `nonisolated` instead trips a compiler warning on @DocumentID.
//  Use the same pattern for any new model.
//

import Foundation
import FirebaseFirestore

// MARK: - User data

struct AppUser: nonisolated Codable, Identifiable {             // users/{uid}
    @DocumentID var id: String?
    var displayName: String
    var username: String
    var avatarInitials: String
    var avatarColor: String
    var nativeLanguage: String
    var targetLanguage: String
    var settings: UserSettings
    var createdAt: Date
    var demo: Bool? = nil             // true for a demo account (Settings / onboarding "Use demo"); shows fake friend XP
}

struct UserSettings: nonisolated Codable {
    var dailyGoalMinutes: Int
}

struct LanguageProgress: nonisolated Codable, Identifiable {   // users/{uid}/progress/{lang}
    @DocumentID var id: String?
    var language: String
    var level: String
    var xp: Int
    var weeklyXP: Int
    var weekId: String
    var currentStreak: Int
    var longestStreak: Int
    var lastActiveDate: String
    var wordsLearned: Int
    var reviewsCorrect: Int
    var reviewsTotal: Int
    var displayName: String
    var avatarInitials: String
    /// Highest `wordsLearned` ever reached. The level uses it, so a level
    /// never drops when a wrong answer demotes a word. Optional so docs
    /// written before Dec 4 still decode (falls back to `wordsLearned`).
    var bestWords: Int? = nil
}

enum WordStatus: String, nonisolated Codable { case new, learning, familiar, mastered }

struct WordProgress: nonisolated Codable, Identifiable {        // users/{uid}/wordProgress/{wordId}
    @DocumentID var id: String?
    var wordId: String
    var language: String
    var status: WordStatus
    var timesSeen: Int
    var timesCorrect: Int
    var lastReviewed: Date?
    var nextReview: String
}

enum GameStatus: String, nonisolated Codable { case notStarted, inProgress, completed }

struct GameResult: nonisolated Codable {
    var status: GameStatus
    var score: Double?
    var mistakes: Int?
    var solvedGroups: [Int]?          // Connections
    var filledCells: [String]?        // Crossword
    var hintsUsed: Int?
    var personalGroup: ConnectionsGroup? = nil   // Connections: the group from the user's word bank (GameMix)
    var foundWords: [String]? = nil              // Word Cookies: normalized words found, e.g. "TAREA"
    var revealedLetters: [String]? = nil         // Word Cookies: hint cells as "WORD:index", e.g. "TAREA:0"
}

struct DailyLog: nonisolated Codable, Identifiable {            // users/{uid}/dailyLog/{lang_date}
    @DocumentID var id: String?
    var date: String
    var language: String
    var vocabCompleted: Bool
    var vocabScore: Double?
    var games: [String: GameResult]   // "connections", "crossword", "wordCookies"
    var exercisesCompleted: [String]
    var xpEarned: Int
    var minutesSpent: Int
    /// How each finished exercise went, by exercise ID, so reopening it shows
    /// the results. Optional: logs saved before Dec 8 don't have it.
    var exerciseResults: [String: ExerciseResult]? = nil

    var gamesCompleted: Int { games.values.filter { $0.status == .completed }.count }
}

/// A finished exercise, saved once with the first finish (dailyLog.exerciseResults).
struct ExerciseResult: nonisolated Codable, Equatable {
    var hintsUsed: Int
    var items: [ExerciseItemResult]

    var firstTryCount: Int { items.filter(\.firstTry).count }
}

/// One question as it was played. The question itself is saved too: built
/// exercises can change once the word bank updates.
struct ExerciseItemResult: nonisolated Codable, Equatable {
    var prompt: String                // same meaning as ExerciseItem.prompt
    var answer: String
    var promptEn: String? = nil       // fillBlank only
    var firstTry: Bool                // right on the first try, without a hint
}

struct Friend: nonisolated Codable, Identifiable {              // users/{uid}/friends/{friendId}
    @DocumentID var id: String?
    var friendId: String
    var status: String                // "pending" | "incoming" | "accepted"
    /// Optional so friend requests sent before Dec 10 (saved with
    /// `createdAt` instead) still decode instead of failing the Friends tab.
    var since: Date? = nil
}

// MARK: - Content

struct AzureCache: nonisolated Codable {
    var translations: [String]
    var fetchedAt: Date
}

struct Word: nonisolated Codable, Identifiable {                // words/{wordId}
    @DocumentID var id: String?
    var language: String
    var term: String
    var lemma: String
    var phonetic: String? = nil
    var gender: String?               // "m" | "f" | nil
    var partOfSpeech: String
    var definitionEn: String
    var category: String
    var level: String
    var example: String?
    var exampleEn: String?
    var azure: AzureCache?
    var starter: Bool? = nil          // true = a word almost everyone knows (hola, gracias), for new users
    var symbol: String? = nil         // SF Symbol name for the vocab card's picture hint (concrete words only)
}

struct VocabLesson: nonisolated Codable, Identifiable {         // vocabLessons/{lang_date}
    @DocumentID var id: String?
    var language: String
    var date: String
    var title: String
    var wordCount: Int
    var newWordIds: [String]             // The day's 10 themed words; each word is in one deck only
}

struct ConnectionsGroup: nonisolated Codable {
    var category: String
    var words: [String]
    var difficulty: Int
}

struct ConnectionsPuzzle: nonisolated Codable { var groups: [ConnectionsGroup] }

struct CrosswordClue: nonisolated Codable {
    var number: Int
    var row: Int
    var col: Int
    var clue: String
    var clue_en: String? = nil        // English translation of the clue; not in the seed yet, the board falls back to `clue`
    var answer: String
}

struct CrosswordPuzzle: nonisolated Codable {
    var size: Int
    var solution: [String]            // one string per row, "#" = black square
    var cluesAcross: [CrosswordClue]
    var cluesDown: [CrosswordClue]
}

struct WordCookiesWord: nonisolated Codable {
    var word: String                  // as written, with accents: "área"
    var en: String                    // English shown when found: "area"
    var wordId: String? = nil         // words/{id}, if the word has a doc (updates the word bank)
}

struct WordCookiesPuzzle: nonisolated Codable {
    var baseWordId: String            // the day's deck word: one word, 6–9 letters
    var letters: String               // its tiles, normalized (no accents, Ñ kept): "REGATEAR"
    var words: [WordCookiesWord]      // every answer, including the base word
}

struct DailyPuzzle: nonisolated Codable, Identifiable {         // dailyPuzzles/{lang_date}
    @DocumentID var id: String?
    var language: String
    var date: String
    var connections: ConnectionsPuzzle
    var crossword: CrosswordPuzzle
    var wordCookies: WordCookiesPuzzle? = nil   // optional so days seeded before Word Cookies still load
}

struct ExerciseItem: nonisolated Codable {
    var prompt: String                // fillBlank: sentence with one ___ · sentenceBuilder: English · definitionMatch: Spanish
    var answer: String
    var choices: [String]?            // fillBlank options · sentenceBuilder tiles (may include decoys)
    var promptEn: String?             // fillBlank: English line under the sentence
}

struct Exercise: nonisolated Codable, Identifiable {            // exercises/{id}
    @DocumentID var id: String?
    var language: String
    var type: String                  // fillBlank | sentenceBuilder | definitionMatch
    var title: String
    var subtitle: String
    var difficulty: String            // easy | medium | hard
    var items: [ExerciseItem]
}

struct QuestDay: nonisolated Codable {
    var day: Int
    var title: String
    var tier: String                  // L1 | L2 | L3
    var rewardXp: Int
    var mascotMessage: String
}

struct Quest: nonisolated Codable, Identifiable {               // quests/{lang_28day}
    @DocumentID var id: String?
    var language: String
    var lengthDays: Int
    var days: [QuestDay]
}

struct DailyPrompt: nonisolated Codable, Identifiable {         // dailyPrompts/{lang_date}
    @DocumentID var id: String?
    var language: String
    var date: String
    var theme: String
    var text: String
    var textEn: String?               // filled by Azure /translate at seed time
}

// MARK: - Social

struct Post: nonisolated Codable, Identifiable {                // posts/{postId}
    @DocumentID var id: String?
    var authorId: String
    var authorName: String
    var authorHandle: String
    var language: String
    var type: String                  // promptResponse | achievement
    var promptId: String?
    var badge: String?
    var text: String
    var likesCount: Int
    var createdAt: Date
}

struct Like: nonisolated Codable, Identifiable {                // posts/{postId}/likes/{uid}
    @DocumentID var id: String?
    var likedAt: Date
}

struct LeaderboardPeriod: nonisolated Codable, Identifiable {   // leaderboardPeriods/{weekId}
    @DocumentID var id: String?
    var label: String
    var startDate: String
    var endDate: String
}
