//
//  TodayModel.swift
//  FluentIsh
//
//  Loads what the Today tab shows: which seeded day to use, the vocab lesson
//  and its deck, the three puzzles, and the exercises. Progress on them
//  (games solved, lesson done) comes live from `appState.todayLog`, so this
//  only loads content, once per launch, plus a deck refresh after a lesson.
//

import Foundation
import Observation

/// The content properties are `internal(set)`, not `private(set)`, only so
/// FluentIshTests/TodayModelTests.swift can set up a model without Firestore;
/// the screens only read them and `load` is the one real writer.
@Observable
final class TodayModel {
    enum Phase: Equatable { case loading, loaded, failed(String) }

    struct DeckWord: Identifiable {
        let word: Word
        let isReview: Bool
        var id: String { word.id ?? word.term }
    }

    private(set) var phase: Phase = .loading
    internal(set) var lesson: VocabLesson?
    internal(set) var deck: [DeckWord] = []
    internal(set) var puzzle: DailyPuzzle?
    /// Seeded exercises from the `exercises` collection (the fallback).
    internal(set) var exercises: [Exercise] = []
    /// Exercises built from the user's least familiar words, by ID.
    internal(set) var built: [String: BuiltExercise] = [:]
    /// Today's personal Connections group, before the game is saved.
    internal(set) var personalGroup: PersonalGroup?
    /// The word bank plus starter words, to link Connections tiles to words.
    internal(set) var bankAndStarters: [Word] = []

    /// Built exercises first, then the seeded ones, for TodayDestination.
    var allExercises: [Exercise] { built.values.map(\.exercise) + exercises }

    /// The word behind each item of a built exercise (empty for seeded ones).
    func wordIds(forExercise id: String) -> [String] { built[id]?.wordIds ?? [] }

    func load(uid: String, language: String, today: String, service: FirestoreService) async {
        if phase != .loaded { phase = .loading }
        do {
            guard let day = try await service.contentDay(language: language, today: today) else {
                phase = .failed("No lessons have been published for this language yet.")
                return
            }
            async let lessonDoc = service.vocabLesson(language: language, day: day)
            async let puzzleDoc = service.dailyPuzzle(language: language, day: day)
            async let exerciseDocs = service.exercises(language: language)
            let lesson = try await lessonDoc
            let deck = try await service.lessonDeck(uid: uid, language: language, lesson: lesson)
            let words = try await service.words(ids: deck.wordIds)

            self.lesson = lesson
            self.deck = words.map { DeckWord(word: $0, isReview: deck.isReview($0.id ?? "")) }
            let puzzle = try await puzzleDoc
            self.puzzle = puzzle
            self.exercises = try await exerciseDocs

            // The word bank drives exercises and the personal Connections group.
            // If it can't load, Today still works: seeded exercises, seeded puzzle.
            let (bank, starters) = await loadWordBank(uid: uid, language: language, today: today, service: service)
            let ordered = bank + starters
            self.bankAndStarters = ordered
            self.built = Self.buildExercises(words: ordered, deckWords: words, today: today)
            self.personalGroup = GameMix.personalGroup(known: bank, starters: starters, deck: words,
                                                       puzzle: puzzle.connections, seed: "\(today)_connections",
                                                       language: LearningLanguage.supported(language) ?? .spanish)
            phase = .loaded
        } catch {
            phase = .failed("Couldn't load today's content: \(error.localizedDescription)")
        }
    }

    /// The user's words, least familiar first, plus the starter words they
    /// don't have yet (a new user's bank is empty). Empty on failure.
    private func loadWordBank(uid: String, language: String, today: String,
                              service: FirestoreService) async -> (bank: [Word], starters: [Word]) {
        do {
            async let bankDocs = service.allWordProgress(uid: uid, language: language)
            async let starterDocs = service.starterWords(language: language)
            let progress = ProgressRules.leastFamiliarFirst(try await bankDocs, today: today)
            let ranked = Self.dayOrder(progress.map(\.wordId), key: "\(uid)|\(language)|\(today)")
            #if DEBUG
            if UserDefaults.standard.bool(forKey: "printWordRanking") { Self.printRanking(ranked, progress: progress) }
            #endif
            let bankWords = try await service.words(ids: ranked)
            let starters = try await starterDocs.filter { !ranked.contains($0.id ?? "") }
            return (bankWords, starters)
        } catch {
            return ([], [])
        }
    }

    /// The ranked word IDs in the order of the day's first load
    /// (`ProgressRules.keepingEarlierOrder`), saved on this device so a
    /// relaunch doesn't move words between difficulties. Only today's order
    /// is kept.
    private static func dayOrder(_ ranked: [String], key: String) -> [String] {
        let defaults = UserDefaults.standard
        let earlier = defaults.string(forKey: "exerciseOrderDay") == key
            ? defaults.stringArray(forKey: "exerciseOrderIds") : nil
        let ordered = ProgressRules.keepingEarlierOrder(ranked, earlier: earlier)
        defaults.set(key, forKey: "exerciseOrderDay")
        defaults.set(ordered, forKey: "exerciseOrderIds")
        return ordered
    }

    #if DEBUG
    /// `-printWordRanking YES`: the exercise order in the Xcode console.
    private static func printRanking(_ ordered: [String], progress: [WordProgress]) {
        let byId = Dictionary(progress.map { ($0.wordId, $0) }, uniquingKeysWith: { first, _ in first })
        print("Exercise word order (least familiar first):")
        for (index, id) in ordered.enumerated() {
            guard let word = byId[id] else { continue }
            let accuracy = Int((ProgressRules.accuracy(word) * 100).rounded())
            print("\(index + 1). \(id): \(word.status.rawValue), \(word.timesCorrect)/\(word.timesSeen) right "
                  + "(\(accuracy)%), next review \(word.nextReview)")
        }
    }
    #endif

    /// The 9 exercises (3 types × 3 difficulties) from the word bank. Easy,
    /// medium and hard of a type use different words (`buildLevels`). Today's
    /// deck words only supply wrong choices. Types that can't be built fall
    /// back to the seeded exercises.
    private static func buildExercises(words: [Word], deckWords: [Word], today: String) -> [String: BuiltExercise] {
        var result: [String: BuiltExercise] = [:]
        for type in ExerciseBuilder.types {
            result.merge(ExerciseBuilder.buildLevels(type: type, words: words, pool: words + deckWords, day: today)) { $1 }
        }
        return result
    }

    /// Today's Connections for this user (GameMix). A game already started
    /// keeps the group it started with: the saved personal group, or the
    /// plain seeded puzzle for a game saved before personal groups existed.
    func connections(saved: GameResult?) -> ConnectionsSetup? {
        guard let puzzle else { return nil }
        let personal: ConnectionsGroup?
        if let saved, saved.status != .notStarted {
            personal = saved.personalGroup
        } else {
            personal = personalGroup?.group
        }
        let mixed = GameMix.mixedPuzzle(puzzle.connections, personal: personal)
        let tiles = GameMix.tileWordIds(puzzle: mixed, words: deck.map(\.word) + bankAndStarters)
        return ConnectionsSetup(puzzle: mixed, personalGroup: personal, tileWordIds: tiles)
    }

    /// The exercise of `type` at the chosen difficulty: built from the word
    /// bank if possible, otherwise the seeded one (or any seeded one of
    /// that type).
    func exercise(type: String, difficulty: String) -> Exercise? {
        built[ExerciseBuilder.id(type: type, difficulty: difficulty)]?.exercise
            ?? exercises.first { $0.type == type && $0.difficulty == difficulty }
            ?? exercises.first { $0.type == type }
    }
}

/// What ConnectionsView needs for this user's game today.
struct ConnectionsSetup {
    let puzzle: ConnectionsPuzzle
    /// Saved with the game so it can't change mid-game (nil = seeded puzzle).
    let personalGroup: ConnectionsGroup?
    /// Tile → word ID for the tiles that update the word bank.
    let tileWordIds: [String: String]
}

/// Where the Today tab can navigate. Each case is a filler screen until its
/// owner builds it (see TodayDestination). The Mini Crossword is V2.
enum TodayRoute: Hashable {
    case vocab
    case connections
    case wordCookies
    case crossword
    case exercise(id: String)
}

/// The games that count toward "x/3" on Today. Word Cookies replaced Word
/// Guess (docs/plan.md "Word Cookies"); old logs may still have "wordGuess".
enum V1Games {
    static let keys = ["connections", "crossword", "wordCookies"]

    static func completed(in log: DailyLog?) -> Int {
        keys.filter { log?.games[$0]?.status == .completed }.count
    }
}

/// Churro's greeting above "¡Hola!", one per day.
enum ChurroGreetings {
    static func forDay(_ day: String, language: LearningLanguage = .spanish) -> String {
        let number = day.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        let greetings: [String]
        switch language {
        case .spanish:
            greetings = ["¡Un cafecito y a jugar!", "¡Qué bueno verte!", "¡Poco a poco se llega lejos!",
                         "¡Hoy toca aprender algo nuevo!", "¡A darle con todo!"]
        case .french:
            greetings = ["Un petit pas chaque jour !", "Ravi de te revoir !", "À toi de jouer !",
                         "Prêt à apprendre quelque chose ?", "On continue !"]
        case .italian:
            greetings = ["Un piccolo passo ogni giorno!", "Che bello rivederti!", "Si comincia!",
                         "Pronto a imparare qualcosa?", "Continuiamo così!"]
        case .portuguese:
            greetings = ["Um passo de cada vez!", "Que bom ver você!", "Vamos praticar!",
                         "Pronto para aprender algo novo?", "Vamos nessa!"]
        }
        return greetings[number % greetings.count]
    }
}
