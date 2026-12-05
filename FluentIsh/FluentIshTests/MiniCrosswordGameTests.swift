//
//  MiniCrosswordGameTests.swift
//  FluentIshTests
//
//  The celebration rules of Features/Games/MiniCrossword/MiniCrosswordGame:
//  which across/down words just became right, and which used a hint
//  (docs/plan.md "Celebrations", step 11).
//

import Testing
@testable import FluentIsh

struct MiniCrosswordGameTests {

    /// TARDE, COSTE, SUSTO across (1, 4, 5); TACOS, RISAS, ENERO down (1, 2, 3).
    private let puzzle = MiniCrosswordBoard(
        rows: ["TARDE", "A#I#N", "COSTE", "O#A#R", "SUSTO"],
        acrossClues: [:], downClues: [:])

    private typealias Cell = MiniCrosswordGame.Cell

    /// Taps each square and types one letter in it.
    private func fill(_ game: inout MiniCrosswordGame, _ letters: [(Int, Int, String)]) {
        for (row, col, letter) in letters {
            game.select(Cell(row: row, col: col))
            game.type(letter)
        }
    }

    private func word(_ game: MiniCrosswordGame, _ number: Int,
                      _ direction: MiniCrosswordGame.Direction) -> MiniCrosswordGame.Slot? {
        game.slots.first { $0.number == number && $0.direction == direction }
    }

    @Test func typingTheLastLetterOfAWordSolvesIt() {
        var game = MiniCrosswordGame(puzzle: puzzle)
        fill(&game, [(0, 0, "T"), (0, 1, "A"), (0, 2, "R"), (0, 3, "D")])
        let before = game.solvedSlots
        #expect(before.isEmpty)

        fill(&game, [(0, 4, "E")])
        #expect(game.newlySolvedSlots(excluding: before) == [word(game, 1, .across)])
    }

    @Test func oneLetterCanSolveAnAcrossAndADownWord() {
        var game = MiniCrosswordGame(puzzle: puzzle)
        fill(&game, [(0, 0, "T"), (1, 0, "A"), (2, 0, "C"), (3, 0, "O"),
                     (4, 1, "U"), (4, 2, "S"), (4, 3, "T"), (4, 4, "O")])
        let before = game.solvedSlots

        fill(&game, [(4, 0, "S")])
        // Across first, then Down.
        #expect(game.newlySolvedSlots(excluding: before) == [word(game, 5, .across), word(game, 1, .down)])
    }

    @Test func aWrongLetterDoesNotSolveAWord() {
        var game = MiniCrosswordGame(puzzle: puzzle)
        fill(&game, [(0, 0, "T"), (0, 1, "A"), (0, 2, "R"), (0, 3, "D"), (0, 4, "O")])
        #expect(game.newlySolvedSlots(excluding: []).isEmpty)
    }

    @Test func retypingASeenWordDoesNotCountAgain() {
        var game = MiniCrosswordGame(puzzle: puzzle)
        fill(&game, [(0, 0, "T"), (0, 1, "A"), (0, 2, "R"), (0, 3, "D"), (0, 4, "E")])
        let seen = game.solvedSlots

        game.select(Cell(row: 0, col: 4))
        game.deleteLast()
        game.type("E")
        #expect(game.newlySolvedSlots(excluding: seen).isEmpty)
    }

    @Test func aHintMarksEveryWordThroughThatSquare() throws {
        var game = MiniCrosswordGame(puzzle: puzzle)
        // The selected square at the start is 1 Across's first, (0, 0).
        let used = game.useHint()
        #expect(used)
        #expect(game.hintedCells == [Cell(row: 0, col: 0)])

        fill(&game, [(0, 1, "A"), (0, 2, "R"), (0, 3, "D"), (0, 4, "E")])
        let tarde = try #require(word(game, 1, .across))
        #expect(game.newlySolvedSlots(excluding: []) == [tarde])
        #expect(game.usedHint(tarde))
        #expect(game.usedHint(try #require(word(game, 1, .down))))       // TACOS
        #expect(!game.usedHint(try #require(word(game, 2, .down))))      // RISAS
    }

    @Test func aRestoredGameKnowsItsSolvedWordsButNotItsHintSquares() throws {
        let saved = GameResult(
            status: .inProgress, score: nil, mistakes: nil, solvedGroups: nil,
            guesses: nil, filledCells: ["TARDE", ".....", ".....", ".....", "....."],
            hintsUsed: 1, foundWords: nil, revealedLetters: nil)
        let game = MiniCrosswordGame(puzzle: puzzle, restoring: saved)
        #expect(game.solvedSlots == [try #require(word(game, 1, .across))])
        #expect(game.hintedCells.isEmpty)
        #expect(game.hintsUsed == 1)
    }
}
