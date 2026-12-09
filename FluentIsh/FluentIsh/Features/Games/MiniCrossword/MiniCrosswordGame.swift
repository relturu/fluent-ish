//
//  MiniCrosswordGame.swift
//  FluentIsh
//
//  The rules of one Mini Crossword game, with no UI and no Firebase, so every
//  rule can be unit tested (FluentIshTests/MiniCrosswordGameTests).
//
//  Ported from design/ai-studio/src/pages/GamesAndExercises.tsx (the
//  `game-crossword` branch), with these changes:
//  - Clue numbers and Across/Down words are worked out from the grid, so the
//    puzzle data can't disagree with itself. The puzzle only supplies the
//    solution rows and the clue text, keyed by clue number.
//  - Tapping the selected square switches Across/Down, and typing moves to
//    the next square of the word (the prototype only moved left to right).
//  - "Check & Solve" is enabled once every square has a letter. If they're
//    all right the game ends; if not, nothing changes and the view shows a
//    "keep trying" popup. It never reveals answers: "!" reveals one letter
//    for ProgressRules.hintPenaltyXP instead, like Word Cookies.
//  - The prototype's keyboard only had the 12 letters in the puzzle. This one
//    takes any letter (Ñ included, accents ignored via normalize below).
//  - The solution grid in the prototype had two non-words (RIOSO, FLORI).
//    The sample puzzle in the previews is a valid one.
//
//  Score: a crossword can't be lost, so a finished game scores 1.0 and hints
//  cost XP through ProgressRules.gameXP(score:hintsUsed:). If you have a
//  dedicated crossword score in ProgressRules, swap it into `score`.
//
//  It's a struct (a value type): the view keeps one in @State, and every
//  `mutating` call below produces a new state that SwiftUI redraws.
//

import Foundation

/// The data for one puzzle. `rows` has one string per row: "#" is a black
/// square and anything else is the solution letter. Clues are keyed by clue
/// number (the number printed in the square where the word starts).
nonisolated struct MiniCrosswordBoard: Equatable {
    let rows: [String]
    let acrossClues: [Int: String]
    let downClues: [Int: String]
    /// English translations of the clues; empty when a puzzle has none (the
    /// game then shows the Spanish clue). `var` so the memberwise init can skip them.
    var acrossCluesEnglish: [Int: String] = [:]
    var downCluesEnglish: [Int: String] = [:]
}

nonisolated struct MiniCrosswordGame: Equatable {

    // MARK: Types

    nonisolated struct Cell: Hashable {
        let row: Int
        let col: Int
    }

    nonisolated enum Direction: Hashable {
        case across, down
        var other: Direction { self == .across ? .down : .across }
        var title: String { self == .across ? "Across" : "Down" }
    }

    /// One word of the puzzle: its clue number, direction and squares.
    nonisolated struct Slot: Hashable {
        let number: Int
        let direction: Direction
        let cells: [Cell]
        var start: Cell { cells[0] }
    }

    // MARK: State

    let puzzle: MiniCrosswordBoard
    /// Normalized solution letters (uppercase, no accents). nil = black square.
    let solution: [[Character?]]
    /// Every word of at least 2 squares: all Across first, then all Down,
    /// each in clue-number order.
    let slots: [Slot]
    /// Clue number printed in the top-left of a square, where a word starts.
    let numbers: [Cell: Int]

    /// What the player has typed. nil = empty (or a black square).
    private(set) var letters: [[Character?]]
    private(set) var selected: Cell
    private(set) var direction: Direction = .across
    /// Hints taken (each costs ProgressRules.hintPenaltyXP through gameXP).
    private(set) var hintsUsed: Int = 0
    /// True once the player has tapped Check & Solve on a correct grid. A
    /// grid that is correct from typing isn't finished until then.
    private(set) var checked = false
    /// True when the saved result says "completed". Firestore's status decides
    /// whether today's game is done, so it stays locked once completed.
    private(set) var finishedEarlier = false
    private var savedScore: Double?
    /// Squares a hint filled during this visit. A word using one gets no
    /// praise (docs/plan.md "Celebrations": hints are neutral). Not saved, so
    /// after reopening the game, earlier hints aren't known square by square.
    private(set) var hintedCells: Set<Cell> = []

    /// Starts a new game, or rebuilds one saved earlier today from
    /// `dailyLog.games["crossword"]`.
    ///
    /// ASSUMPTION: `GameResult.filledCells` is `[String]?`, one string per
    /// row, with "." for an empty square or a black square (see
    /// `encodedRows`). If your type is different, change `encodedRows`, the
    /// decoding below, and the one place `result()` uses it.
    init(puzzle: MiniCrosswordBoard, restoring saved: GameResult? = nil) {
        let solution: [[Character?]] = puzzle.rows.map { row in
            row.map { ch in ch == "#" ? nil : MiniCrosswordGame.normalize(String(ch)).first }
        }
        let layout = Self.layout(of: solution)
        var grid: [[Character?]] = solution.map { row in row.map { _ -> Character? in nil } }
        var hints = 0
        var finished = false
        var score: Double?

        if let saved {
            for (r, line) in (saved.filledCells ?? []).prefix(solution.count).enumerated() {
                for (c, ch) in line.prefix(solution[r].count).enumerated()
                where solution[r][c] != nil && ch.isLetter {
                    grid[r][c] = MiniCrosswordGame.normalize(String(ch)).first
                }
            }
            hints = max(0, saved.hintsUsed ?? 0)
            if saved.status == .completed {
                finished = true
                score = saved.score
            }
        }

        self.puzzle = puzzle
        self.solution = solution
        self.slots = layout.slots
        self.numbers = layout.numbers
        self.letters = grid
        self.selected = layout.slots.first?.start ?? Cell(row: 0, col: 0)
        self.hintsUsed = hints
        self.finishedEarlier = finished
        self.savedScore = score
    }

    // MARK: Letters

    /// Uppercase with accents removed, so "á" is "A". Ñ stays its own letter.
    /// Returns one letter for a normal letter; anything else (digits,
    /// punctuation, several letters) is left for the caller to reject.
    static func normalize(_ text: String) -> String {
        text.uppercased().map { ch -> String in
            ch == "Ñ" ? "Ñ" : String(ch).folding(options: .diacriticInsensitive, locale: nil)
        }.joined()
    }

    // MARK: Layout

    /// Standard crossword numbering: scan row by row; a square gets the next
    /// number if an Across and/or Down word of 2+ squares starts there.
    private static func layout(of solution: [[Character?]]) -> (slots: [Slot], numbers: [Cell: Int]) {
        let rows = solution.count
        func isOpen(_ r: Int, _ c: Int) -> Bool {
            r >= 0 && r < rows && c >= 0 && c < solution[r].count && solution[r][c] != nil
        }

        var numbers: [Cell: Int] = [:]
        var across: [Slot] = []
        var down: [Slot] = []
        var next = 1

        for r in 0..<rows {
            for c in 0..<solution[r].count where isOpen(r, c) {
                let startsAcross = !isOpen(r, c - 1) && isOpen(r, c + 1)
                let startsDown = !isOpen(r - 1, c) && isOpen(r + 1, c)
                guard startsAcross || startsDown else { continue }

                numbers[Cell(row: r, col: c)] = next
                if startsAcross {
                    var cells: [Cell] = []
                    var cc = c
                    while isOpen(r, cc) { cells.append(Cell(row: r, col: cc)); cc += 1 }
                    across.append(Slot(number: next, direction: .across, cells: cells))
                }
                if startsDown {
                    var cells: [Cell] = []
                    var rr = r
                    while isOpen(rr, c) { cells.append(Cell(row: rr, col: c)); rr += 1 }
                    down.append(Slot(number: next, direction: .down, cells: cells))
                }
                next += 1
            }
        }
        return (across + down, numbers)
    }

    var rowCount: Int { solution.count }
    var columnCount: Int { solution.first?.count ?? 0 }

    private func contains(_ cell: Cell) -> Bool {
        cell.row >= 0 && cell.row < rowCount && cell.col >= 0 && cell.col < solution[cell.row].count
    }

    func isBlock(_ cell: Cell) -> Bool { !isOpen(cell) }

    func isOpen(_ cell: Cell) -> Bool { contains(cell) && solution[cell.row][cell.col] != nil }

    func letter(at cell: Cell) -> Character? { contains(cell) ? letters[cell.row][cell.col] : nil }

    func isCorrect(_ cell: Cell) -> Bool {
        isOpen(cell) && letters[cell.row][cell.col] == solution[cell.row][cell.col]
    }

    private var openCells: [Cell] {
        var cells: [Cell] = []
        for r in 0..<rowCount {
            for c in 0..<solution[r].count where solution[r][c] != nil {
                cells.append(Cell(row: r, col: c))
            }
        }
        return cells
    }

    // MARK: Game state

    /// Every square matches the solution.
    var isSolved: Bool { !openCells.isEmpty && openCells.allSatisfy(isCorrect) }

    /// Solved with Check & Solve, or saved as completed earlier: no more
    /// typing or hints.
    var isOver: Bool { (isSolved && checked) || finishedEarlier }

    /// Every white square has a letter (right or wrong).
    var isFilled: Bool { openCells.allSatisfy { letter(at: $0) != nil } }

    /// Squares with a letter that doesn't match the solution.
    var incorrectCells: Set<Cell> {
        Set(openCells.filter { letter(at: $0) != nil && !isCorrect($0) })
    }

    /// Anything typed or revealed yet (the view saves on exit only if so).
    var hasProgress: Bool { hintsUsed > 0 || openCells.contains { letter(at: $0) != nil } }

    /// 1.0 once finished (a crossword can't be lost). For a game completed
    /// earlier, the score that was saved with it.
    var score: Double {
        if finishedEarlier, let savedScore { return savedScore }
        return isSolved ? 1 : 0
    }

    // MARK: Checking

    enum CheckOutcome: Equatable {
        case solved       // every square is right: the game ends
        case wrong        // the grid is full but some letters are wrong
        case incomplete   // empty squares left, or the game is over: ignored
    }

    /// True when the Check & Solve button should be enabled: every square
    /// has a letter (right or wrong) and the game isn't over.
    var canCheck: Bool { !isOver && isFilled }

    /// The Check & Solve button. A correct grid finishes the game; a wrong
    /// one changes nothing, so the player keeps trying.
    @discardableResult
    mutating func check() -> CheckOutcome {
        guard canCheck else { return .incomplete }
        if isSolved {
            checked = true
            return .solved
        }
        return .wrong
    }

    // MARK: Selection

    func slot(at cell: Cell, direction: Direction) -> Slot? {
        slots.first { $0.direction == direction && $0.cells.contains(cell) }
    }

    /// The word being typed: the selected square, in the current direction.
    var activeSlot: Slot? { slot(at: selected, direction: direction) }

    var activeCells: Set<Cell> { Set(activeSlot?.cells ?? []) }

    /// The clue text, or "N letters" when the puzzle has no clue for it.
    func clue(for slot: Slot) -> String {
        let text = (slot.direction == .across ? puzzle.acrossClues : puzzle.downClues)[slot.number] ?? ""
        return text.isEmpty ? "\(slot.cells.count) letters" : text
    }
    
    /// Returns the English translation of a clue.
    func clueEnglish(for slot: Slot) -> String {

        let text = (
            slot.direction == .across
                ? puzzle.acrossCluesEnglish
                : puzzle.downCluesEnglish
        )[slot.number] ?? ""

        return text.isEmpty ? clue(for: slot) : text
    }

    /// Tapping a square selects it. Tapping the selected square again
    /// switches between Across and Down (if it has a word both ways). Black
    /// squares are ignored. A square with only one word switches to it.
    mutating func select(_ cell: Cell) {
        guard !isOver, isOpen(cell) else { return }
        if cell == selected {
            if slot(at: cell, direction: direction.other) != nil { direction = direction.other }
        } else {
            selected = cell
            if slot(at: cell, direction: direction) == nil { direction = direction.other }
        }
    }

    /// The clue bar's arrows: next (+1) or previous (-1) clue, wrapping
    /// around (Across 1 … last Across, Down 1 … last Down). Lands on the
    /// first empty square of that word.
    mutating func moveToClue(offset: Int) {
        guard !isOver, !slots.isEmpty else { return }
        let current = activeSlot.flatMap { slots.firstIndex(of: $0) } ?? 0
        let count = slots.count
        let target = slots[((current + offset) % count + count) % count]
        direction = target.direction
        selected = target.cells.first { letter(at: $0) == nil } ?? target.start
    }

    // MARK: Typing

    /// Puts a letter in the selected square and moves to the next square of
    /// the word (staying on the last one). Returns false (and changes
    /// nothing) if the game is over or it isn't a letter. Accents are
    /// accepted and stored without the accent.
    @discardableResult
    mutating func type(_ letter: String) -> Bool {
        let normalized = MiniCrosswordGame.normalize(letter)
        guard !isOver,
              normalized.count == 1,
              let ch = normalized.first,
              ch.isLetter else { return false }
        letters[selected.row][selected.col] = ch
        advance()
        return true
    }

    /// The ⌫ key: clears the selected square, or, if it's already empty,
    /// steps back one square in the word and clears that one.
    mutating func deleteLast() {
        guard !isOver else { return }
        if letter(at: selected) != nil {
            letters[selected.row][selected.col] = nil
            return
        }
        if let slot = activeSlot, let index = slot.cells.firstIndex(of: selected), index > 0 {
            selected = slot.cells[index - 1]
            letters[selected.row][selected.col] = nil
        }
    }

    private mutating func advance() {
        guard let slot = activeSlot,
              let index = slot.cells.firstIndex(of: selected),
              index + 1 < slot.cells.count else { return }
        selected = slot.cells[index + 1]
    }

    // MARK: Hints

    /// The square a hint would fill: the selected square if it isn't right,
    /// else the first wrong or empty square of the current word, else the
    /// first one in the grid. nil if no hint can be used: the game is over,
    /// or fewer than 2 squares are wrong (a hint must never finish the game).
    var hintTarget: Cell? {
        guard !isOver else { return nil }
        let unsolved = openCells.filter { !isCorrect($0) }
        guard unsolved.count >= 2 else { return nil }
        if !isCorrect(selected) { return selected }
        if let slot = activeSlot, let cell = slot.cells.first(where: { !isCorrect($0) }) { return cell }
        return unsolved.first
    }

    var canUseHint: Bool { hintTarget != nil }

    /// Reveals one letter. Returns false if no hint can be used. The XP cost
    /// is applied later by ProgressRules.gameXP (never below 0).
    @discardableResult
    mutating func useHint() -> Bool {
        guard let target = hintTarget, let answer = solution[target.row][target.col] else { return false }
        letters[target.row][target.col] = answer
        hintedCells.insert(target)
        selected = target
        if slot(at: target, direction: direction) == nil { direction = direction.other }
        advance()
        hintsUsed += 1
        return true
    }

    // MARK: Celebrations

    /// Words whose squares are all right.
    var solvedSlots: Set<Slot> { Set(slots.filter { $0.cells.allSatisfy(isCorrect) }) }

    /// Words that are all right now and aren't in `seen`, in clue order (all
    /// Across, then all Down). One letter where two words cross can finish
    /// both, so this can return two.
    func newlySolvedSlots(excluding seen: Set<Slot>) -> [Slot] {
        slots.filter { !seen.contains($0) && $0.cells.allSatisfy(isCorrect) }
    }

    /// True if a hint filled any square of this word.
    func usedHint(_ slot: Slot) -> Bool { slot.cells.contains { hintedCells.contains($0) } }

    // MARK: Saving

    /// One string per row, "." for an empty square or a black square.
    var encodedRows: [String] {
        (0..<rowCount).map { r in
            String((0..<solution[r].count).map { c -> Character in
                solution[r][c] == nil ? "." : (letters[r][c] ?? ".")
            })
        }
    }

    /// What to pass to `appState.record(.game(key: "crossword", result:))`.
    /// `.inProgress` with no score while playing; `.completed` once solved.
    func result() -> GameResult {
        GameResult(
            status: isOver ? .completed : .inProgress,
            score: isOver ? score : nil,
            mistakes: nil, solvedGroups: nil, guesses: nil,
            filledCells: encodedRows,
            hintsUsed: hintsUsed,
            foundWords: nil,
            revealedLetters: nil)
    }

    /// The XP this finished game earned, or nil while it's still going.
    /// Used when a finished game is reopened (same idea as WordCookiesGame).
    var xpEarned: Int? {
        guard isOver else { return nil }
        return ProgressRules.gameXP(score: score, hintsUsed: hintsUsed)
    }
}
