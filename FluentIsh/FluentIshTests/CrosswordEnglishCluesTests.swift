//
//  CrosswordEnglishCluesTests.swift
//  FluentIshTests
//
//  English crossword clues are optional: no puzzle in Firestore has `clue_en`
//  yet, and a puzzle without it must still load and fall back to the Spanish
//  clue (this was the "couldn't load today's content" bug).
//

import Foundation
import Testing
@testable import FluentIsh

@MainActor
struct CrosswordEnglishCluesTests {

    /// TARDE, COSTE, SUSTO across (1, 4, 5); TACOS, RISAS, ENERO down (1, 2, 3).
    private let solution = ["TARDE", "A#I#N", "COSTE", "O#A#R", "SUSTO"]

    private func puzzle(englishFor1Across: String?) -> CrosswordPuzzle {
        CrosswordPuzzle(
            size: 5, solution: solution,
            cluesAcross: [CrosswordClue(number: 1, row: 0, col: 0, clue: "Parte del día",
                                        clue_en: englishFor1Across, answer: "TARDE"),
                          CrosswordClue(number: 4, row: 2, col: 0, clue: "Precio", answer: "COSTE")],
            cluesDown: [CrosswordClue(number: 1, row: 0, col: 0, clue: "Tacos", answer: "TACOS")])
    }

    // MARK: Decoding

    @Test func aClueWithoutAnEnglishVersionStillDecodes() throws {
        let json = #"{"number":1,"row":0,"col":0,"clue":"Parte del día","answer":"TARDE"}"#
        let clue = try JSONDecoder().decode(CrosswordClue.self, from: Data(json.utf8))
        #expect(clue.clue == "Parte del día")
        #expect(clue.clue_en == nil)
    }

    @Test func aClueWithAnEnglishVersionKeepsIt() throws {
        let json = #"{"number":1,"row":0,"col":0,"clue":"Parte del día","clue_en":"Part of the day","answer":"TARDE"}"#
        let clue = try JSONDecoder().decode(CrosswordClue.self, from: Data(json.utf8))
        #expect(clue.clue_en == "Part of the day")
    }

    // MARK: The board

    @Test func aPuzzleWithoutEnglishCluesBuildsABoardWithNone() {
        let board = MiniCrosswordBoard(puzzle(englishFor1Across: nil))
        #expect(board.acrossCluesEnglish.isEmpty)
        #expect(board.downCluesEnglish.isEmpty)
        #expect(board.acrossClues[1] == "Parte del día")   // the Spanish clues are untouched
    }

    @Test func englishCluesAreKeyedByClueNumberAndOnlyWhenPresent() {
        let board = MiniCrosswordBoard(puzzle(englishFor1Across: "Part of the day"))
        #expect(board.acrossCluesEnglish == [1: "Part of the day"])   // clue 4 has none
        #expect(board.downCluesEnglish.isEmpty)
    }

    @Test func aBoardCanBeBuiltByHandWithoutEnglishClues() {
        let board = MiniCrosswordBoard(rows: solution, acrossClues: [1: "Parte del día"], downClues: [:])
        #expect(board.acrossCluesEnglish.isEmpty && board.downCluesEnglish.isEmpty)
    }

    // MARK: The game

    @Test func theGameShowsTheEnglishClueWhenThereIsOne() throws {
        let game = MiniCrosswordGame(puzzle: MiniCrosswordBoard(puzzle(englishFor1Across: "Part of the day")))
        let slot = try #require(game.activeSlot)
        #expect(game.clue(for: slot) == "Parte del día")
        #expect(game.clueEnglish(for: slot) == "Part of the day")
    }

    @Test func theGameFallsBackToTheSpanishClueWithoutAnEnglishOne() throws {
        let game = MiniCrosswordGame(puzzle: MiniCrosswordBoard(puzzle(englishFor1Across: nil)))
        let slot = try #require(game.activeSlot)
        #expect(game.clueEnglish(for: slot) == "Parte del día")
    }
}
