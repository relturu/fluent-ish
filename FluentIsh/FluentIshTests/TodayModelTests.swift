//
//  TodayModelTests.swift
//  FluentIshTests
//
//  What the Today tab picks from the content it loaded (word bank
//  restructure, Phases 3-4): which exercise a row opens (built from the
//  user's words, else seeded), which Connections puzzle a user gets (today's
//  personal group, or the one a saved game started with), the x/3 games
//  counter, and Churro's daily greeting. `load` itself needs Firestore, so
//  each test fills the model by hand.
//

import Foundation
import Testing
@testable import FluentIsh

// MARK: Helpers

private func word(_ id: String, _ term: String, lemma: String? = nil) -> Word {
    var w = Word(language: "es", term: term, lemma: lemma ?? term, gender: nil, partOfSpeech: "noun",
                 definitionEn: "meaning of \(term)", category: "Basics", level: "A2",
                 example: nil, exampleEn: nil, azure: nil)
    w.id = id
    return w
}

private func exercise(_ id: String, type: String, difficulty: String) -> Exercise {
    Exercise(id: id, language: "es", type: type, title: id, subtitle: "", difficulty: difficulty,
             items: [ExerciseItem(prompt: "p", answer: "a", choices: nil, promptEn: nil)])
}

/// Today's seeded Connections: group 1 (difficulty 1, yellow) is the one a
/// personal group replaces.
private let seeded = ConnectionsPuzzle(groups: [
    ConnectionsGroup(category: "Tener ___", words: ["prisa", "éxito", "suerte", "razón"], difficulty: 4),
    ConnectionsGroup(category: "En la oficina", words: ["impresora", "escritorio", "carpeta", "bolígrafo"], difficulty: 1),
    ConnectionsGroup(category: "En tu contrato", words: ["sueldo", "horario", "jornada", "vacaciones"], difficulty: 2),
    ConnectionsGroup(category: "Verbos", words: ["contratar", "despedir", "entregar", "renunciar"], difficulty: 3),
])

private let casa = ConnectionsGroup(category: "En casa", words: ["llave", "ruido", "timbre", "ascensor"], difficulty: 1)
private let otraCasa = ConnectionsGroup(category: "De compras", words: ["tienda", "precio", "bolsa", "oferta"], difficulty: 1)

private func dailyPuzzle(_ connections: ConnectionsPuzzle) -> DailyPuzzle {
    DailyPuzzle(language: "es", date: "2026-11-24", connections: connections,
                crossword: CrosswordPuzzle(size: 5, solution: [], cluesAcross: [], cluesDown: []))
}

private func game(_ status: GameStatus, personal: ConnectionsGroup? = nil) -> GameResult {
    GameResult(status: status, score: nil, mistakes: nil, solvedGroups: nil, guesses: nil,
               filledCells: nil, hintsUsed: nil, personalGroup: personal)
}

// MARK: Choosing an exercise

@MainActor
struct TodayExerciseChoiceTests {
    let builtEasy = BuiltExercise(exercise: exercise("gen_fillBlank_easy", type: "fillBlank", difficulty: "easy"),
                                  wordIds: ["w_a", "w_b", "w_c"])
    let seededMedium = exercise("ex_fill_medium", type: "fillBlank", difficulty: "medium")
    let seededHard = exercise("ex_fill_hard", type: "fillBlank", difficulty: "hard")

    @Test func aBuiltExerciseBeatsTheSeededOne() {
        let model = TodayModel()
        model.built = [builtEasy.exercise.id!: builtEasy]
        model.exercises = [exercise("ex_fill_easy", type: "fillBlank", difficulty: "easy")]
        #expect(model.exercise(type: "fillBlank", difficulty: "easy")?.id == "gen_fillBlank_easy")
    }

    @Test func fallsBackToTheSeededExerciseOfThatDifficulty() {
        let model = TodayModel()
        model.exercises = [seededHard, seededMedium]
        #expect(model.exercise(type: "fillBlank", difficulty: "medium")?.id == "ex_fill_medium")
    }

    @Test func fallsBackToAnySeededExerciseOfThatType() {
        let model = TodayModel()
        model.exercises = [seededHard]
        // No easy one anywhere: the row still opens something of that type.
        #expect(model.exercise(type: "fillBlank", difficulty: "easy")?.id == "ex_fill_hard")
    }

    @Test func nothingBuiltOrSeededGivesNil() {
        let model = TodayModel()
        model.exercises = [seededHard]
        #expect(model.exercise(type: "definitionMatch", difficulty: "easy") == nil)
    }

    @Test func aTypeThatCouldntBeBuiltFallsBackWhileOthersStayBuilt() {
        let model = TodayModel()
        model.built = [builtEasy.exercise.id!: builtEasy]              // only fillBlank was built
        model.exercises = [exercise("ex_match_easy", type: "definitionMatch", difficulty: "easy")]
        #expect(model.exercise(type: "fillBlank", difficulty: "easy")?.id == "gen_fillBlank_easy")
        #expect(model.exercise(type: "definitionMatch", difficulty: "easy")?.id == "ex_match_easy")
    }

    @Test func wordIdsExistOnlyForBuiltExercises() {
        let model = TodayModel()
        model.built = [builtEasy.exercise.id!: builtEasy]
        model.exercises = [seededMedium]
        #expect(model.wordIds(forExercise: "gen_fillBlank_easy") == ["w_a", "w_b", "w_c"])
        #expect(model.wordIds(forExercise: "ex_fill_medium").isEmpty)     // seeded: sends nothing
        #expect(model.wordIds(forExercise: "nope").isEmpty)
    }

    @Test func allExercisesListsBuiltBeforeSeeded() {
        let model = TodayModel()
        model.built = [builtEasy.exercise.id!: builtEasy]
        model.exercises = [seededMedium]
        #expect(model.allExercises.compactMap(\.id) == ["gen_fillBlank_easy", "ex_fill_medium"])
    }
}

// MARK: Choosing today's Connections

@MainActor
struct TodayConnectionsChoiceTests {
    /// A model with today's puzzle, deck and word bank, and `casa` as today's personal group.
    func model(personal: ConnectionsGroup? = casa) -> TodayModel {
        let model = TodayModel()
        model.puzzle = dailyPuzzle(seeded)
        model.deck = [TodayModel.DeckWord(word: word("w_sueldo", "el sueldo", lemma: "sueldo"), isReview: false)]
        model.bankAndStarters = [word("w_llave", "la llave", lemma: "llave")]
        model.personalGroup = personal.map { PersonalGroup(group: $0, wordIds: ["w_llave"]) }
        return model
    }

    @Test func noPuzzleYetGivesNil() {
        #expect(TodayModel().connections(saved: nil) == nil)
    }

    @Test func aNewGameGetsTodaysPersonalGroupInTheYellowSlot() throws {
        let setup = try #require(model().connections(saved: nil))
        #expect(setup.personalGroup?.category == "En casa")
        #expect(setup.puzzle.groups[1].category == "En casa")             // yellow was at position 1
        #expect(setup.puzzle.groups.count == 4)
    }

    @Test func aNotStartedSaveCountsAsANewGame() throws {
        let setup = try #require(model().connections(saved: game(.notStarted)))
        #expect(setup.personalGroup?.category == "En casa")
    }

    @Test func aGameInProgressKeepsTheGroupItStartedWith() throws {
        // Today's group would now be "En casa", but this game began with "De compras".
        let setup = try #require(model().connections(saved: game(.inProgress, personal: otraCasa)))
        #expect(setup.personalGroup?.category == "De compras")
        #expect(setup.puzzle.groups[1].category == "De compras")
    }

    @Test func aFinishedGameKeepsItsGroupToo() throws {
        let setup = try #require(model().connections(saved: game(.completed, personal: otraCasa)))
        #expect(setup.puzzle.groups[1].category == "De compras")
    }

    @Test func aGameSavedBeforePersonalGroupsKeepsTheSeededPuzzle() throws {
        let setup = try #require(model().connections(saved: game(.inProgress)))
        #expect(setup.personalGroup == nil)
        #expect(setup.puzzle.groups[1].category == "En la oficina")
    }

    @Test func noPersonalGroupTodayKeepsTheSeededPuzzle() throws {
        let setup = try #require(model(personal: nil).connections(saved: nil))
        #expect(setup.puzzle.groups.map(\.category) == seeded.groups.map(\.category))
    }

    @Test func tilesLinkToDeckAndBankWords() throws {
        let setup = try #require(model().connections(saved: nil))
        #expect(setup.tileWordIds["sueldo"] == "w_sueldo")                // deck word, seeded group
        #expect(setup.tileWordIds["llave"] == "w_llave")                  // bank word, personal group
        #expect(setup.tileWordIds["prisa"] == nil)                        // no word doc
    }
}

// MARK: Games counter and greeting

@MainActor
struct TodayCounterTests {
    private func log(_ games: [String: GameResult]) -> DailyLog {
        DailyLog(date: "2026-11-24", language: "es", vocabCompleted: false, vocabScore: nil, games: games,
                 exercisesCompleted: [], xpEarned: 0, minutesSpent: 0)
    }

    @Test func noLogIsZeroOfTwo() {
        #expect(V1Games.completed(in: nil) == 0)
        #expect(V1Games.keys.count == 3)
    }

    @Test func countsOnlyFinishedConnectionsCrosswordAndWordCookies() {
        #expect(V1Games.completed(in: log(["connections": game(.completed)])) == 1)
        #expect(V1Games.completed(in: log(["connections": game(.completed), "wordCookies": game(.completed)])) == 2)
        #expect(V1Games.completed(in: log(["connections": game(.completed), "crossword": game(.completed),
                                           "wordCookies": game(.completed)])) == 3)
    }

    @Test func unfinishedGamesDontCount() {
        #expect(V1Games.completed(in: log(["connections": game(.inProgress), "wordCookies": game(.notStarted)])) == 0)
    }

    @Test func oldWordGuessLogsDontCount() {
        let games = ["wordGuess": game(.completed)]
        #expect(V1Games.completed(in: log(games)) == 0)
    }
}

struct ChurroGreetingTests {
    @Test func sameDaySameGreeting() {
        #expect(ChurroGreetings.forDay("2026-11-24") == ChurroGreetings.forDay("2026-11-24"))
    }

    @Test func greetingsChangeAcrossDays() {
        let days = (1...28).map { "2026-11-\(String(format: "%02d", $0))" }
        #expect(Set(days.map { ChurroGreetings.forDay($0) }).count > 1)
    }

    @Test func everyLanguageHasAGreeting() {
        for language in LearningLanguage.allCases {
            #expect(!ChurroGreetings.forDay("2026-11-24", language: language).isEmpty)
        }
    }

    @Test func languagesGreetInTheirOwnWords() {
        #expect(ChurroGreetings.forDay("2026-11-24", language: .spanish)
                != ChurroGreetings.forDay("2026-11-24", language: .french))
    }
}
