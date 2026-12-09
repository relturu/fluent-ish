//
//  MiniCrosswordBoard+Puzzle.swift
//  FluentIsh
//
//  Builds the game's board from the app's own CrosswordPuzzle (the `crossword`
//  map of the daily puzzle document).
//
//  Grid: black squares come from GameRules.blackSquares, the same rule the
//  Today card's CrosswordPreview uses, so the game and the preview always
//  agree. Every black square becomes "#" in the board's rows.
//
//  Clues: from `cluesAcross` and `cluesDown` (each has a `number` and a
//  `clue`), keyed by clue number. The game works out its own numbering from
//  the grid (standard crossword numbering), which matches the seeded numbers.
//  The seeded `row`, `col`, `answer` and `size` aren't needed.
//
//  ASSUMPTION: CrosswordPuzzle's Swift properties are named like the
//  Firestore fields (`solution`, `cluesAcross`, `cluesDown`, `number`,
//  `clue`). If Xcode says one doesn't exist, rename it below.
//

import Foundation

extension MiniCrosswordBoard {
    @MainActor
    init(_ puzzle: CrosswordPuzzle) {
        let black = GameRules.blackSquares(puzzle.solution)
        let rows = puzzle.solution.enumerated().map { r, line in
            String(line.enumerated().map { c, letter -> Character in
                let isBlack = r < black.count && c < black[r].count && black[r][c]
                return isBlack ? "#" : letter
            })
        }
        self.init(
            rows: rows,
            acrossClues: Dictionary(puzzle.cluesAcross.map { ($0.number, $0.clue) },
                                    uniquingKeysWith: { first, _ in first }),
            downClues: Dictionary(puzzle.cluesDown.map { ($0.number, $0.clue) },
                                  uniquingKeysWith: { first, _ in first }),
            acrossCluesEnglish: Dictionary(puzzle.cluesAcross.compactMap { clue in clue.clue_en.map { (clue.number, $0) } },
                                           uniquingKeysWith: { first, _ in first }),
            downCluesEnglish: Dictionary(puzzle.cluesDown.compactMap { clue in clue.clue_en.map { (clue.number, $0) } },
                                         uniquingKeysWith: { first, _ in first }))
    }
}
