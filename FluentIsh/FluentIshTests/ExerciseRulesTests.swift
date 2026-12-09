//
//  ExerciseRulesTests.swift
//  FluentIshTests
//

import Foundation
import Testing
@testable import FluentIsh

struct FillBlankRulesTests {
    @Test func splitsAroundTheBlank() throws {
        let parts = try #require(ExerciseRules.blankParts("Yo ___ café por la mañana."))
        #expect(parts.before == "Yo ")
        #expect(parts.after == " café por la mañana.")
    }

    @Test func englishStaysOpenExceptOnHard() {
        #expect(ExerciseRules.englishStaysOpen(difficulty: "easy"))
        #expect(ExerciseRules.englishStaysOpen(difficulty: "medium"))
        #expect(!ExerciseRules.englishStaysOpen(difficulty: "hard"))
    }

    @Test func blankAtTheStartOrEnd() throws {
        let start = try #require(ExerciseRules.blankParts("¿___ cuesta el pan?"))
        #expect(start.before == "¿")
        let end = try #require(ExerciseRules.blankParts("Hoy hace mucho ___"))
        #expect(end.after == "")
    }

    @Test func noBlankIsNil() {
        #expect(ExerciseRules.blankParts("Hola") == nil)
    }

    @Test func fillsTheSentenceForAudio() {
        let item = ExerciseItem(prompt: "Yo ___ café.", answer: "bebo", choices: nil, promptEn: nil)
        #expect(ExerciseRules.filledSentence(item) == "Yo bebo café.")
    }
}

struct SentenceBuilderRulesTests {
    @Test func tilesComeFromChoices() {
        let item = ExerciseItem(prompt: "I like coffee.", answer: "Me gusta el café.",
                                choices: ["café.", "Me", "el", "gusta"], promptEn: nil)
        #expect(ExerciseRules.tiles(for: item) == ["café", "Me", "el", "gusta"])
    }

    @Test func tilesFallBackToTheAnswer() {
        let item = ExerciseItem(prompt: "x", answer: "Comemos en casa.", choices: nil, promptEn: nil)
        #expect(ExerciseRules.tiles(for: item) == ["Comemos", "en", "casa"])
    }

    @Test func tilesHaveNoEndMarks() {
        #expect(ExerciseRules.words("¡Hola, Ana! ¿Qué tal?") == ["¡Hola,", "Ana", "¿Qué", "tal"])
        #expect(ExerciseRules.words("Bueno...") == ["Bueno"])
    }

    @Test func checksTheOrderWithoutEndMarks() {
        let answer = "¿Quedamos a las ocho en la plaza?"
        #expect(ExerciseRules.isCorrectSentence(
            picked: ["¿Quedamos", "a", "las", "ocho", "en", "la", "plaza"], answer: answer))
        #expect(!ExerciseRules.isCorrectSentence(
            picked: ["¿Quedamos", "a", "las", "nueve", "en", "la", "plaza"], answer: answer))
        #expect(!ExerciseRules.isCorrectSentence(picked: ["¿Quedamos"], answer: answer))
    }

    @Test func hintAddsTheNextTile() {
        let tiles = ["café.", "Me", "el", "gusta"]
        #expect(ExerciseRules.hintPlacement(picked: [], tiles: tiles, answer: "Me gusta el café.") == [1])
        #expect(ExerciseRules.hintPlacement(picked: [1], tiles: tiles, answer: "Me gusta el café.") == [1, 3])
    }

    @Test func hintDropsWrongTilesFirst() {
        let tiles = ["café.", "Me", "el", "gusta"]
        // "Me el" is wrong after "Me": keep "Me", drop "el", add "gusta".
        #expect(ExerciseRules.hintPlacement(picked: [1, 2], tiles: tiles, answer: "Me gusta el café.") == [1, 3])
    }

    @Test func hintHandlesRepeatedWords() {
        // Two "la" tiles: the hint must use the second one, not reuse the first.
        let tiles = ["la", "la", "casa", "y"]
        #expect(ExerciseRules.hintPlacement(picked: [0, 2, 3], tiles: tiles, answer: "la casa y la") == [0, 2, 3, 1])
    }

    @Test func hintOnACompleteSentenceChangesNothing() {
        let tiles = ["Hoy", "invito", "yo"]
        #expect(ExerciseRules.hintPlacement(picked: [0, 1, 2], tiles: tiles, answer: "Hoy invito yo.") == [0, 1, 2])
    }

    @Test func dragLeftLandsBeforeTheTarget() {
        #expect(ExerciseRules.move(3, onto: 1, in: [1, 2, 3]) == [3, 1, 2])
    }

    @Test func dragRightLandsAfterTheTarget() {
        #expect(ExerciseRules.move(1, onto: 3, in: [1, 2, 3]) == [2, 3, 1])
        #expect(ExerciseRules.move(1, onto: 2, in: [1, 2, 3]) == [2, 1, 3])
    }

    @Test func dropOnEmptySpaceMovesToTheEnd() {
        #expect(ExerciseRules.move(1, onto: nil, in: [1, 2, 3]) == [2, 3, 1])
    }

    @Test func dropOnItselfOrFromOutsideChangesNothing() {
        #expect(ExerciseRules.move(2, onto: 2, in: [1, 2, 3]) == [1, 2, 3])
        #expect(ExerciseRules.move(9, onto: 1, in: [1, 2, 3]) == [1, 2, 3])
    }
}

struct ExerciseScoringTests {
    @Test func accuracyIsAWholePercent() {
        #expect(ExerciseRules.accuracyPercent(firstTry: 4, total: 4) == 100)
        #expect(ExerciseRules.accuracyPercent(firstTry: 3, total: 4) == 75)
        #expect(ExerciseRules.accuracyPercent(firstTry: 0, total: 3) == 0)
        #expect(ExerciseRules.accuracyPercent(firstTry: 2, total: 3) == 67)
        #expect(ExerciseRules.accuracyPercent(firstTry: 0, total: 0) == 100)
    }

    @Test func minutesRoundUpWithAMinimumOfOne() {
        let start = Date(timeIntervalSince1970: 0)
        #expect(ExerciseRules.minutes(from: start, to: start) == 1)
        #expect(ExerciseRules.minutes(from: start, to: start.addingTimeInterval(59)) == 1)
        #expect(ExerciseRules.minutes(from: start, to: start.addingTimeInterval(61)) == 2)
        #expect(ExerciseRules.minutes(from: start, to: start.addingTimeInterval(120)) == 2)
    }
}

/// Exercises are played once a day, then open on their results.
struct ExerciseOnceADayTests {
    let items = [
        ExerciseItem(prompt: "Yo ___ café.", answer: "bebo", choices: ["bebo", "como"], promptEn: "I drink coffee."),
        ExerciseItem(prompt: "Hoy hace ___.", answer: "calor", choices: ["calor", "mesa"]),
    ]

    @Test func resultKeepsEachQuestionAndItsFirstTry() {
        let result = ExerciseRules.result(items: items, firstTries: [true, false], hintsUsed: 1)
        #expect(result.hintsUsed == 1)
        #expect(result.items.map(\.prompt) == ["Yo ___ café.", "Hoy hace ___."])
        #expect(result.items.map(\.answer) == ["bebo", "calor"])
        #expect(result.items.map(\.promptEn) == ["I drink coffee.", nil])
        #expect(result.items.map(\.firstTry) == [true, false])
        #expect(result.firstTryCount == 1)
    }

    @Test func missingFirstTryCountsAsAMiss() {
        let result = ExerciseRules.result(items: items, firstTries: [true], hintsUsed: 0)
        #expect(result.items.map(\.firstTry) == [true, false])
    }

    @Test func onlyTheFinishedDifficultyIsLocked() {
        var log = ProgressRules.emptyLog(date: "2026-12-08", language: "es")
        log.exercisesCompleted = ["gen_fillBlank_easy"]
        #expect(ExerciseRules.isFinished("gen_fillBlank_easy", in: log))
        #expect(!ExerciseRules.isFinished("gen_fillBlank_medium", in: log))
        #expect(!ExerciseRules.isFinished("gen_sentenceBuilder_easy", in: log))
        #expect(!ExerciseRules.isFinished(nil, in: log))
        #expect(!ExerciseRules.isFinished("gen_fillBlank_easy", in: nil))
    }

    @Test func firstFinishSavesTheResultAndLaterOnesDont() {
        let first = ExerciseRules.result(items: items, firstTries: [true, true], hintsUsed: 0)
        let later = ExerciseRules.result(items: items, firstTries: [false, false], hintsUsed: 2)
        let empty = ProgressRules.emptyLog(date: "2026-12-08", language: "es")
        let once = ProgressRules.applying(.exercise(id: "e1", result: first), xp: 10, minutes: 2, to: empty)
        #expect(once.exerciseResults?["e1"] == first)
        let twice = ProgressRules.applying(.exercise(id: "e1", result: later), xp: 0, minutes: 1, to: once)
        #expect(twice.exerciseResults?["e1"] == first)
        #expect(twice.exercisesCompleted == ["e1"])
    }
}
