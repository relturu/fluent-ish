//
//  MiniCrosswordTests.swift
//  FluentIsh
//
//  Created by Jessica Zheng on 12/4/26.
//


import XCTest
@testable import FluentIsh

final class CrosswordTests: XCTestCase {

    private var puzzle: MiniCrosswordBoard {
        MiniCrosswordBoard.sample
    }

    private func makeGame() -> MiniCrosswordGame {
        MiniCrosswordGame(puzzle: puzzle)
    }

    // MARK: - Initialization

    func testInitialGameHasCorrectDimensions() {
        let game = makeGame()

        XCTAssertEqual(game.rowCount, 5)
        XCTAssertEqual(game.columnCount, 5)
        XCTAssertFalse(game.isFilled)
        XCTAssertFalse(game.isSolved)
        XCTAssertFalse(game.isOver)
        XCTAssertFalse(game.hasProgress)
        XCTAssertEqual(game.hintsUsed, 0)
    }

    func testInitialSelection() {
        let game = makeGame()

        XCTAssertEqual(game.selected, .init(row: 0, col: 0))
        XCTAssertEqual(game.direction, .across)
    }

    func testBlackSquaresAreRecognized() {
        let game = makeGame()

        XCTAssertTrue(game.isBlock(.init(row: 1, col: 1)))
        XCTAssertTrue(game.isBlock(.init(row: 1, col: 3)))
        XCTAssertTrue(game.isBlock(.init(row: 3, col: 1)))
        XCTAssertTrue(game.isBlock(.init(row: 3, col: 3)))

        XCTAssertFalse(game.isBlock(.init(row: 0, col: 0)))
    }

    // MARK: - Layout

    func testAcrossAndDownSlotsAreGenerated() {
        let game = makeGame()

        let across = game.slots.filter { $0.direction == .across }
        let down = game.slots.filter { $0.direction == .down }

        XCTAssertEqual(across.count, 3)
        XCTAssertEqual(down.count, 3)
    }

    func testAcrossAndDownWordLengths() {
        let game = makeGame()

        for slot in game.slots {
            XCTAssertEqual(slot.cells.count, 5)
        }
    }

    func testClueReturnsCorrectText() {
        let game = makeGame()

        let slot = game.slots.first { $0.number == 1 && $0.direction == .across }

        XCTAssertEqual(game.clue(for: slot!), "Parte del día después del mediodía")
    }

    func testClueReturnsFallbackWhenMissing() {
        let board = MiniCrosswordBoard(
            rows: puzzle.rows,
            acrossClues: [:],
            downClues: [:]
        )

        let game = MiniCrosswordGame(puzzle: board)

        XCTAssertEqual(game.clue(for: game.activeSlot!), "5 letters")
    }

    // MARK: - Typing

    func testTypingStoresUppercaseLetter() {
        var game = makeGame()

        XCTAssertTrue(game.type("t"))
        XCTAssertEqual(game.letter(at: .init(row: 0, col: 0)), "T")
    }

    func testTypingMovesToNextCell() {
        var game = makeGame()

        game.type("T")

        XCTAssertEqual(game.selected, .init(row: 0, col: 1))
    }

    func testTypingAtLastCellDoesNotMoveOutsideWord() {
        var game = makeGame()

        game.select(.init(row: 0, col: 4))
        game.type("E")

        XCTAssertEqual(game.selected, .init(row: 0, col: 4))
    }

    func testTypingNormalizesAccents() {
        var game = makeGame()

        XCTAssertTrue(game.type("á"))
        XCTAssertEqual(game.letter(at: .init(row: 0, col: 0)), "A")
    }

    func testTypingAcceptsEnye() {
        var game = makeGame()

        XCTAssertTrue(game.type("ñ"))
        XCTAssertEqual(game.letter(at: .init(row: 0, col: 0)), "Ñ")
    }

    func testTypingRejectsInvalidInput() {
        var game = makeGame()

        XCTAssertFalse(game.type("1"))
        XCTAssertFalse(game.type("!"))
        XCTAssertFalse(game.type("AB"))
        XCTAssertFalse(game.type(""))

        XCTAssertNil(game.letter(at: .init(row: 0, col: 0)))
    }

    func testTypingCreatesProgress() {
        var game = makeGame()

        game.type("T")

        XCTAssertTrue(game.hasProgress)
    }

    // MARK: - Selection

    func testSelectingAnotherCellChangesSelection() {
        var game = makeGame()

        let cell = MiniCrosswordGame.Cell(row: 0, col: 2)
        game.select(cell)

        XCTAssertEqual(game.selected, cell)
    }

    func testSelectingBlackSquareDoesNothing() {
        var game = makeGame()

        let originalSelection = game.selected
        let originalDirection = game.direction

        game.select(.init(row: 1, col: 1))

        XCTAssertEqual(game.selected, originalSelection)
        XCTAssertEqual(game.direction, originalDirection)
    }

    func testMoveToNextClue() {
        var game = makeGame()

        game.moveToClue(offset: 1)

        XCTAssertEqual(game.activeSlot?.number, 4)
        XCTAssertEqual(game.direction, .across)
    }

    func testMoveToPreviousClueWrapsAround() {
        var game = makeGame()

        game.moveToClue(offset: -1)

        XCTAssertEqual(game.activeSlot?.number, 3)
        XCTAssertEqual(game.direction, .down)
    }

    // MARK: - Deleting Letters

    func testDeleteClearsSelectedCell() {
        var game = makeGame()

        game.type("T")
        game.deleteLast()

        XCTAssertNil(game.letter(at: .init(row: 0, col: 1)))
    }

    func testDeleteMovesBackAndClearsPreviousCell() {
        var game = makeGame()

        game.type("T")
        game.type("A")
        game.deleteLast()
        game.deleteLast()

        XCTAssertEqual(game.selected, .init(row: 0, col: 0))
        XCTAssertNil(game.letter(at: .init(row: 0, col: 0)))
    }

    // MARK: - Checking Answers

    func testCannotCheckIncompleteBoard() {
        var game = makeGame()

        XCTAssertFalse(game.canCheck)
        XCTAssertEqual(game.check(), .incomplete)
    }

    func testIncorrectAnswersReturnWrongOutcome() {
        var game = makeGame()

        fillBoard(&game, with: "X")

        XCTAssertTrue(game.isFilled)
        XCTAssertFalse(game.isSolved)
        XCTAssertEqual(game.check(), .wrong)
        XCTAssertFalse(game.isOver)
    }

    func testCorrectAnswersSolveGame() {
        var game = makeGame()

        fillBoard(&game)

        XCTAssertTrue(game.isFilled)
        XCTAssertTrue(game.isSolved)
        XCTAssertEqual(game.check(), .solved)
        XCTAssertTrue(game.isOver)
    }

    func testCorrectAnswersDoNotFinishUntilChecked() {
        var game = makeGame()

        fillBoard(&game)

        XCTAssertTrue(game.isSolved)
        XCTAssertFalse(game.isOver)

        game.check()

        XCTAssertTrue(game.isOver)
    }

    func testSolvedGameHasScoreOfOne() {
        var game = makeGame()

        fillBoard(&game)
        game.check()

        XCTAssertEqual(game.score, 1.0)
    }

    func testIncorrectCellsAreIdentified() {
        var game = makeGame()

        game.type("X")

        XCTAssertTrue(
            game.incorrectCells.contains(.init(row: 0, col: 0))
        )
    }

    // MARK: - Hints

    func testHintRevealsCorrectLetter() {
        var game = makeGame()

        XCTAssertTrue(game.useHint())

        XCTAssertEqual(game.letter(at: .init(row: 0, col: 0)), "T")
        XCTAssertEqual(game.hintsUsed, 1)
    }

    func testHintIncreasesProgress() {
        var game = makeGame()

        XCTAssertFalse(game.hasProgress)

        game.useHint()

        XCTAssertTrue(game.hasProgress)
    }

    func testHintDoesNotFinishGame() {
        var game = makeGame()

        game.useHint()

        XCTAssertFalse(game.isOver)
    }

    func testHintCannotFinishLastUnsolvedLetter() {
        var game = makeGame()

        fillBoard(&game)

        game.select(.init(row: 0, col: 0))
        game.type("X")

        XCTAssertFalse(game.canUseHint)
        XCTAssertFalse(game.useHint())
    }

    func testHintTargetUsesSelectedIncorrectCell() {
        var game = makeGame()

        game.type("X")

        XCTAssertEqual(game.hintTarget, .init(row: 0, col: 1))
    }

    // MARK: - Saving

    func testEncodedRowsRepresentEmptyCells() {
        let game = makeGame()

        XCTAssertEqual(
            game.encodedRows,
            [
                ".....",
                ".....",
                ".....",
                ".....",
                "....."
            ]
        )
    }

    func testResultSavesInProgressStatus() {
        var game = makeGame()

        game.type("T")

        let result = game.result()

        XCTAssertEqual(result.status, .inProgress)
        XCTAssertNil(result.score)
        XCTAssertEqual(result.hintsUsed, 0)
    }

    func testResultSavesCompletedStatus() {
        var game = makeGame()

        fillBoard(&game)
        game.check()

        let result = game.result()

        XCTAssertEqual(result.status, .completed)
        XCTAssertEqual(result.score, 1.0)
    }

    // MARK: - Restoring Games

    func testRestoringGamePreservesLettersAndHints() {
        let saved = GameResult(
            status: .inProgress,
            score: nil,
            mistakes: nil,
            solvedGroups: nil,
            guesses: nil,
            filledCells: [
                "TARDE",
                "A.I.N",
                "CO...",
                "O...R",
                "S...."
            ],
            hintsUsed: 1,
            foundWords: nil,
            revealedLetters: nil
        )

        let game = MiniCrosswordGame(
            puzzle: puzzle,
            restoring: saved
        )

        XCTAssertEqual(game.letter(at: .init(row: 0, col: 0)), "T")
        XCTAssertEqual(game.letter(at: .init(row: 2, col: 1)), "O")
        XCTAssertEqual(game.hintsUsed, 1)
        XCTAssertTrue(game.hasProgress)
    }

    func testRestoringCompletedGameLocksBoard() {
        let saved = GameResult(
            status: .completed,
            score: 1.0,
            mistakes: nil,
            solvedGroups: nil,
            guesses: nil,
            filledCells: [
                "TARDE",
                "A.I.N",
                "COSTE",
                "O.A.R",
                "SUSTO"
            ],
            hintsUsed: 0,
            foundWords: nil,
            revealedLetters: nil
        )

        var game = MiniCrosswordGame(
            puzzle: puzzle,
            restoring: saved
        )

        XCTAssertTrue(game.isOver)
        XCTAssertFalse(game.type("X"))
        XCTAssertFalse(game.useHint())
        XCTAssertEqual(game.score, 1.0)
    }

    // MARK: - Helpers

    private func fillBoard(
        _ game: inout MiniCrosswordGame,
        with letter: String? = nil
    ) {
        for row in 0..<game.rowCount {
            for col in 0..<game.columnCount {
                let cell = MiniCrosswordGame.Cell(
                    row: row,
                    col: col
                )

                if game.isOpen(cell) {
                    game.select(cell)

                    let answer = letter ?? String(
                        game.solution[row][col]!
                    )

                    game.type(answer)
                }
            }
        }
    }
}
