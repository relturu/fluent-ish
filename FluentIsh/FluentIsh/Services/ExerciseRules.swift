//
//  ExerciseRules.swift
//  FluentIsh
//
//  Pure rules for the Skill Exercises (Fill in the Blank, Sentence Builder,
//  Definition Match). No UI and no Firebase, so they're unit tested in
//  FluentIshTests/ExerciseRulesTests.swift.
//
//  plan.md defaults: hints are free in V1, a wrong answer can be retried,
//  and accuracy counts first tries only.
//

import Foundation

nonisolated enum ExerciseRules {
    static let blank = "___"

    // MARK: Fill in the Blank

    /// "Yo ___ café." → ("Yo ", " café."). nil if the prompt has no blank.
    static func blankParts(_ prompt: String) -> (before: String, after: String)? {
        guard let range = prompt.range(of: blank) else { return nil }
        return (String(prompt[..<range.lowerBound]), String(prompt[range.upperBound...]))
    }

    /// The sentence with the blank filled in, for the speaker button.
    static func filledSentence(_ item: ExerciseItem) -> String {
        guard let parts = blankParts(item.prompt) else { return item.prompt }
        return parts.before + item.answer + parts.after
    }

    // MARK: Sentence Builder

    /// The tiles to choose from: `choices` (which may include decoys), or the
    /// answer split into words if the seed gave none.
    static func tiles(for item: ExerciseItem) -> [String] {
        if let choices = item.choices, !choices.isEmpty { return choices.map(withoutEndMark) }
        return words(item.answer)
    }

    /// The sentence as tiles, without end marks ("casa." → "casa"), so the
    /// full stop doesn't show which word goes last.
    static func words(_ sentence: String) -> [String] {
        sentence.split(separator: " ").map { withoutEndMark(String($0)) }
    }

    /// Drops ". ! ? …" from the end of a tile. Opening "¿ ¡" and commas stay.
    static func withoutEndMark(_ tile: String) -> String {
        var tile = tile
        while let last = tile.last, ".!?…".contains(last), tile.count > 1 { tile.removeLast() }
        return tile
    }

    /// The picked tiles, joined with spaces, are exactly the answer.
    static func isCorrectSentence(picked: [String], answer: String) -> Bool {
        picked == words(answer)
    }

    /// The hint: keeps the correct start of what's been picked, drops the
    /// rest, and adds the next correct tile. Works on tile indices because a
    /// word can appear on two tiles ("la", "la").
    static func hintPlacement(picked: [Int], tiles: [String], answer: String) -> [Int] {
        let target = words(answer)
        var kept: [Int] = []
        for index in picked {
            guard kept.count < target.count, tiles[index] == target[kept.count] else { break }
            kept.append(index)
        }
        guard kept.count < target.count else { return kept }
        let next = target[kept.count]
        if let free = tiles.indices.first(where: { tiles[$0] == next && !kept.contains($0) }) {
            kept.append(free)
        }
        return kept
    }

    /// Drag to rearrange: moves the `tile` already in the box into the slot
    /// of `target` (another tile in the box), or to the end when `target` is
    /// nil. Dragging right lands after the target, dragging left lands
    /// before it, so the tile always ends up where it was dropped.
    static func move(_ tile: Int, onto target: Int?, in picked: [Int]) -> [Int] {
        guard let from = picked.firstIndex(of: tile), tile != target else { return picked }
        var result = picked
        result.remove(at: from)
        guard let target, let to = picked.firstIndex(of: target) else {
            result.append(tile)
            return result
        }
        result.insert(tile, at: to)
        return result
    }

    // MARK: Scoring

    /// Share of items right on the first try, as a whole percent.
    static func accuracyPercent(firstTry: Int, total: Int) -> Int {
        guard total > 0 else { return 100 }
        return Int((Double(min(firstTry, total)) / Double(total) * 100).rounded())
    }

    /// Word bank results for a finished exercise: each item's word, right if
    /// it was right on the first try. Empty unless there's one word per
    /// item (seeded exercises have no words attached).
    static func wordAnswers(wordIds: [String], results: [Bool]) -> [VocabAnswer] {
        guard !wordIds.isEmpty, wordIds.count == results.count else { return [] }
        return zip(wordIds, results).map { VocabAnswer(wordId: $0, correct: $1) }
    }

    /// Fill in the Blank's English line: on Easy and Medium it stays once
    /// tapped open; on Hard it opens as a pop-up that must be closed first.
    static func englishStaysOpen(difficulty: String) -> Bool {
        difficulty != "hard"
    }

    // MARK: Once a day

    /// What gets saved with the first finish: each question with its
    /// first-try result. A missing result (shouldn't happen) counts as a miss.
    static func result(items: [ExerciseItem], firstTries: [Bool], hintsUsed: Int) -> ExerciseResult {
        ExerciseResult(hintsUsed: hintsUsed, items: items.indices.map { index in
            ExerciseItemResult(prompt: items[index].prompt, answer: items[index].answer,
                               promptEn: items[index].promptEn,
                               firstTry: index < firstTries.count && firstTries[index])
        })
    }

    /// Each exercise (type + difficulty) is played once a day; after that it
    /// opens on its results. Easy being done leaves Medium and Hard open.
    static func isFinished(_ id: String?, in log: DailyLog?) -> Bool {
        guard let id, let log else { return false }
        return log.exercisesCompleted.contains(id)
    }

    /// Time on the screen, rounded up to whole minutes (at least 1), as
    /// plan.md's "Minutes" rule says.
    static func minutes(from start: Date, to end: Date) -> Int {
        max(1, Int((end.timeIntervalSince(start) / 60).rounded(.up)))
    }
}
