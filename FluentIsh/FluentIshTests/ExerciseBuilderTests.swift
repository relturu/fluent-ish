//
//  ExerciseBuilderTests.swift
//  FluentIshTests
//
//  Skill Exercises built from the user's word bank (word bank restructure,
//  Phase 3): which words are used, how each item is made, and that a day's
//  exercise always comes out the same.
//

import Foundation
import Testing
@testable import FluentIsh

// MARK: Helpers

private func word(_ id: String, _ term: String, lemma: String? = nil, gender: String? = nil,
                  pos: String = "noun", definition: String = "", category: String = "Basics",
                  example: String? = nil, exampleEn: String? = nil) -> Word {
    var w = Word(language: "es", term: term, lemma: lemma ?? term, gender: gender, partOfSpeech: pos,
                 definitionEn: definition.isEmpty ? "meaning of \(term)" : definition,
                 category: category, level: "A2", example: example, exampleEn: exampleEn, azure: nil)
    w.id = id
    return w
}

private let acera = word("w_acera", "la acera", lemma: "acera", gender: "f", definition: "sidewalk",
                         category: "City", example: "Camina por la acera, que hay mucho tráfico.",
                         exampleEn: "Walk on the sidewalk; there's a lot of traffic.")
private let esquina = word("w_esquina", "la esquina", lemma: "esquina", gender: "f", definition: "corner",
                           category: "City", example: "Hay una panadería en la esquina.",
                           exampleEn: "There's a bakery on the corner.")
private let cuesta = word("w_cuesta", "la cuesta", lemma: "cuesta", gender: "f", definition: "slope",
                          category: "Nature", example: "Esta cuesta es dura.", exampleEn: "This hill is tough.")
private let llave = word("w_llave", "la llave", lemma: "llave", gender: "f", definition: "key",
                         category: "Home", example: "Le dejé una llave a la vecina.",
                         exampleEn: "I left a key with my neighbor.")
private let banco = word("w_banco", "el banco", lemma: "banco", gender: "m", definition: "bench",
                         category: "City", example: "Nos sentamos en un banco del parque.",
                         exampleEn: "We sat on a park bench.")
private let hola = word("w_hola", "hola", pos: "interjection", definition: "hello",
                        example: "¡Hola! ¿Qué tal?", exampleEn: "Hi! How's it going?")
private let gracias = word("w_gracias", "gracias", pos: "interjection", definition: "thanks",
                           example: "Muchas gracias por tu ayuda.", exampleEn: "Thanks a lot for your help.")
private let adios = word("w_adios", "adiós", pos: "interjection", definition: "goodbye",
                         example: "¡Adiós! Hasta mañana.", exampleEn: "Goodbye! See you tomorrow.")
private let porFavor = word("w_por_favor", "por favor", pos: "expression", definition: "please",
                            example: "Un café, por favor.", exampleEn: "A coffee, please.")
/// Conjugated in its example, so it can't be a Fill in the Blank item.
private let perderse = word("w_perderse", "perderse", pos: "verb", definition: "to get lost",
                            example: "Me encanta perderme por las calles del centro.",
                            exampleEn: "I love getting lost in the streets downtown.")

private let all = [acera, esquina, cuesta, llave, banco, hola, gracias, adios, porFavor, perderse]

/// A Sentence Builder item's tiles minus the answer's words: its decoys.
private func decoys(in item: ExerciseItem?) -> [String] {
    guard let item else { return [] }
    var extra = item.choices ?? []
    for answerWord in ExerciseRules.words(item.answer) {
        if let index = extra.firstIndex(of: answerWord) { extra.remove(at: index) }
    }
    return extra
}

// MARK: Finding the blank

struct ExerciseBlankTests {
    @Test func blanksAWordAndKeepsThePunctuation() {
        let found = ExerciseBuilder.blank(hola, in: hola.example!)
        #expect(found?.prompt == "¡___! ¿Qué tal?")
        #expect(found?.answer == "Hola")                      // keeps the example's capital
    }

    @Test func blanksANounWithoutItsArticle() {
        let found = ExerciseBuilder.blank(acera, in: acera.example!)
        #expect(found?.prompt == "Camina por la ___, que hay mucho tráfico.")
        #expect(found?.answer == "acera")
    }

    @Test func blanksAWholeExpression() {
        let found = ExerciseBuilder.blank(porFavor, in: porFavor.example!)
        #expect(found?.prompt == "Un café, ___.")
        #expect(found?.answer == "por favor")
    }

    @Test func conjugatedVerbHasNoBlank() {
        #expect(ExerciseBuilder.blank(perderse, in: perderse.example!) == nil)
    }
}

// MARK: Items

struct ExerciseItemBuilderTests {
    @Test func fillBlankHasTheRightNumberOfUniqueChoices() {
        for (difficulty, expected) in [("easy", 3), ("medium", 4), ("hard", 4)] {
            var rng = SeededGenerator(seed: "test")
            let item = ExerciseBuilder.fillBlank(acera, difficulty: difficulty, pool: all, rng: &rng)
            #expect(item?.choices?.count == expected)
            #expect(Set(item?.choices ?? []).count == expected)
            #expect(item?.choices?.filter { $0 == "acera" }.count == 1)
            #expect(item?.promptEn == acera.exampleEn)
        }
    }

    @Test func fillBlankPrefersNounsOfTheSameGender() {
        // Easy needs 2 wrong choices; cuesta and llave are the feminine nouns
        // outside acera's category (esquina is also "City", so it's left out).
        var rng = SeededGenerator(seed: "gender")
        let item = ExerciseBuilder.fillBlank(acera, difficulty: "easy", pool: all, rng: &rng)
        let wrong = (item?.choices ?? []).filter { $0 != "acera" }
        #expect(Set(wrong) == ["cuesta", "llave"])
    }

    @Test func fillBlankNeverUsesWordsFromTheAnswersCategory() {
        // esquina and banco are "City" like acera, so they could fit the
        // sentence too ("Camina por la esquina"). They must never be offered.
        for difficulty in ["easy", "medium", "hard"] {
            var rng = SeededGenerator(seed: "category-\(difficulty)")
            let item = ExerciseBuilder.fillBlank(acera, difficulty: difficulty, pool: all, rng: &rng)
            #expect(item != nil)
            #expect(item?.choices?.contains("esquina") == false)
            #expect(item?.choices?.contains("banco") == false)
        }
    }

    @Test func fillBlankSkipsAWordWhenOtherCategoriesRunOut() {
        // Only City words in the pool: no safe wrong choices, so no item.
        var rng = SeededGenerator(seed: "empty")
        #expect(ExerciseBuilder.fillBlank(acera, difficulty: "easy", pool: [acera, esquina, banco], rng: &rng) == nil)
    }

    @Test func fillBlankCapitalizesChoicesWhenTheAnswerIs() {
        var rng = SeededGenerator(seed: "caps")
        let item = ExerciseBuilder.fillBlank(hola, difficulty: "easy", pool: all, rng: &rng)
        #expect(item?.choices?.allSatisfy { $0.first?.isUppercase == true } == true)
    }

    @Test func sentenceBuilderHasEveryWordButNotInOrder() {
        var rng = SeededGenerator(seed: "build")
        let item = ExerciseBuilder.sentenceBuilder(cuesta, difficulty: "easy", pool: all, rng: &rng)
        #expect(item?.prompt == cuesta.exampleEn)
        #expect(item?.answer == cuesta.example)
        #expect(item?.choices?.sorted() == ExerciseRules.words(cuesta.example!).sorted())
        #expect(item?.choices != ExerciseRules.words(cuesta.example!))
    }

    @Test func decoyCountGrowsWithDifficulty() {
        // cuesta (4 words) is too short for hard, so hard uses esquina (6).
        for (w, difficulty, extra) in [(cuesta, "easy", 0), (cuesta, "medium", 1), (esquina, "hard", 2)] {
            var rng = SeededGenerator(seed: "decoys")
            let item = ExerciseBuilder.sentenceBuilder(w, difficulty: difficulty, pool: all, rng: &rng)
            #expect(item?.choices?.count == ExerciseRules.words(w.example!).count + extra)
        }
    }

    @Test func decoysPreferSwappedArticles() {
        // "Hay una panadería en la esquina." → "un" and "el" are the closest decoys.
        var rng = SeededGenerator(seed: "articles")
        let item = ExerciseBuilder.sentenceBuilder(esquina, difficulty: "hard", pool: all, rng: &rng)
        #expect(Set(decoys(in: item)) == ["un", "el"])
    }

    @Test func decoysFallBackToTheSameKindOfWord() {
        // No article or pronoun to swap, so the decoy is another feminine noun.
        let gente = word("w_gente", "la gente", lemma: "gente", gender: "f", definition: "people",
                         example: "Hay mucha gente aquí.", exampleEn: "There are lots of people here.")
        var rng = SeededGenerator(seed: "kind")
        let item = ExerciseBuilder.sentenceBuilder(gente, difficulty: "medium", pool: all + [gente], rng: &rng)
        #expect(decoys(in: item).count == 1)
        #expect(decoys(in: item).allSatisfy { ["acera", "esquina", "cuesta", "llave"].contains($0) })
    }

    @Test func decoysNeverRepeatAWordInTheSentence() {
        for w in all {
            var rng = SeededGenerator(seed: w.id ?? "")
            guard let item = ExerciseBuilder.sentenceBuilder(w, difficulty: "hard", pool: all, rng: &rng) else { continue }
            let inSentence = Set(ExerciseRules.words(item.answer).map { ExerciseBuilder.normalized(ExerciseBuilder.core($0)) })
            let extra = decoys(in: item)
            #expect(extra.count == 2, "\(w.term)")
            #expect(Set(extra.map { ExerciseBuilder.normalized(ExerciseBuilder.core($0)) }).isDisjoint(with: inSentence))
        }
    }

    @Test func decoysKeepPunctuationAndCapitals() {
        #expect(ExerciseBuilder.replacingCore(of: "yo.", with: "tú") == "tú.")
        #expect(ExerciseBuilder.replacingCore(of: "¿Dónde", with: "cuándo") == "¿Cuándo")
        #expect(ExerciseBuilder.replacingCore(of: "el", with: "la") == "la")
    }

    @Test func sentenceLengthLimitGrowsWithDifficulty() {
        var rng = SeededGenerator(seed: "long")
        // 6 words: too long for easy (5), fine for medium (7).
        #expect(ExerciseBuilder.sentenceBuilder(esquina, difficulty: "easy", pool: all, rng: &rng) == nil)
        #expect(ExerciseBuilder.sentenceBuilder(esquina, difficulty: "medium", pool: all, rng: &rng) != nil)
        // 8 words: too long for medium (7), fine for hard (9).
        #expect(ExerciseBuilder.sentenceBuilder(perderse, difficulty: "medium", pool: all, rng: &rng) == nil)
        #expect(ExerciseBuilder.sentenceBuilder(perderse, difficulty: "hard", pool: all, rng: &rng) != nil)
    }

    @Test func sentenceMinimumGrowsWithDifficulty() {
        var rng = SeededGenerator(seed: "short")
        // 3 words ("¡Hola! ¿Qué tal?"): fine for easy (3+), too short for medium (4+).
        #expect(ExerciseBuilder.sentenceBuilder(hola, difficulty: "easy", pool: all, rng: &rng) != nil)
        #expect(ExerciseBuilder.sentenceBuilder(hola, difficulty: "medium", pool: all, rng: &rng) == nil)
        // 4 words: fine for medium (4+), too short for hard (6+).
        #expect(ExerciseBuilder.sentenceBuilder(cuesta, difficulty: "medium", pool: all, rng: &rng) != nil)
        #expect(ExerciseBuilder.sentenceBuilder(cuesta, difficulty: "hard", pool: all, rng: &rng) == nil)
    }

    @Test func hardSentenceBuilderHasALimitToo() {
        var rng = SeededGenerator(seed: "long")
        let ten = word("w_largo", "el parque", lemma: "parque", gender: "m", definition: "park",
                       example: "Los domingos vamos todos juntos al parque grande del barrio.",
                       exampleEn: "On Sundays we all go together to the big neighborhood park.")
        // 10 words: too long even for hard (9).
        #expect(ExerciseBuilder.sentenceBuilder(ten, difficulty: "hard", pool: all, rng: &rng) == nil)
    }

    @Test func definitionMatchPairsTermAndMeaning() {
        let item = ExerciseBuilder.definitionMatch(acera)
        #expect(item.prompt == "la acera" && item.answer == "sidewalk")
    }
}

// MARK: Whole exercises

struct ExerciseBuildTests {
    @Test func usesTheLeastFamiliarWordsFirst() {
        let built = ExerciseBuilder.build(type: "definitionMatch", difficulty: "easy",
                                          words: all, pool: all, seed: "s")
        #expect(built?.wordIds == ["w_acera", "w_esquina", "w_cuesta", "w_llave"])
        #expect(built?.exercise.items.count == 4)
        #expect(built?.exercise.id == "gen_definitionMatch_easy")
    }

    @Test func itemCountGrowsWithDifficulty() {
        let counts = ["easy", "medium", "hard"].map {
            ExerciseBuilder.build(type: "definitionMatch", difficulty: $0, words: all, pool: all, seed: "s")?
                .exercise.items.count
        }
        #expect(counts == [4, 5, 6])
    }

    @Test func skipsWordsThatDontFitTheType() {
        // perderse comes first but can't be blanked, so the next words are used.
        let words = [perderse, acera, esquina, cuesta]
        let built = ExerciseBuilder.build(type: "fillBlank", difficulty: "easy", words: words, pool: all, seed: "s")
        #expect(built?.wordIds == ["w_acera", "w_esquina", "w_cuesta"])
    }

    @Test func wordIdsLineUpWithItems() {
        let built = ExerciseBuilder.build(type: "fillBlank", difficulty: "medium", words: all, pool: all, seed: "s")
        #expect(built?.wordIds.count == built?.exercise.items.count)
        #expect(built?.exercise.items.first?.answer == "acera")
    }

    @Test func sameDaySameExercise() {
        let a = ExerciseBuilder.build(type: "fillBlank", difficulty: "hard", words: all, pool: all, seed: "2026-11-22")
        let b = ExerciseBuilder.build(type: "fillBlank", difficulty: "hard", words: all, pool: all, seed: "2026-11-22")
        #expect(a?.exercise.items.map(\.choices) == b?.exercise.items.map(\.choices))
    }

    @Test func tooFewWordsGivesNoExercise() {
        #expect(ExerciseBuilder.build(type: "definitionMatch", difficulty: "easy",
                                      words: [acera], pool: all, seed: "s") == nil)
        #expect(ExerciseBuilder.build(type: "fillBlank", difficulty: "easy",
                                      words: [], pool: all, seed: "s") == nil)
    }
}

// MARK: Easy, medium and hard use different words

/// Enough words for all three Definition Match levels (4 + 5 + 6 pairs).
private let bigBank = (1...20).map { word("w_\($0)", "palabra\($0)", definition: "meaning \($0)") }

private func levelWordIds(_ levels: [String: BuiltExercise], _ type: String) -> [[String]] {
    ExerciseBuilder.difficulties.map { levels[ExerciseBuilder.id(type: type, difficulty: $0)]?.wordIds ?? [] }
}

struct ExerciseLevelsTests {
    @Test func levelsShareNoWords() {
        let levels = ExerciseBuilder.buildLevels(type: "definitionMatch", words: bigBank, pool: bigBank, day: "d")
        let ids = levelWordIds(levels, "definitionMatch")
        #expect(ids.map(\.count) == [4, 5, 6])
        #expect(Set(ids.flatMap { $0 }).count == 15)        // 15 different words
    }

    @Test func levelsTakeTurnsDownTheRanking() {
        let levels = ExerciseBuilder.buildLevels(type: "definitionMatch", words: bigBank, pool: bigBank, day: "d")
        let ids = levelWordIds(levels, "definitionMatch")
        // Easy, medium, hard, easy, … so each level gets one of the top 3 words.
        #expect(ids[0].prefix(2) == ["w_1", "w_4"])
        #expect(ids[1].prefix(2) == ["w_2", "w_5"])
        #expect(ids[2].prefix(2) == ["w_3", "w_6"])
    }

    @Test func aLevelSkipsWordsThatDontFitItAndLeavesThemForTheOthers() {
        // Sentence lengths: hola 3, banco 7, esquina 6, cuesta 4, llave 7, acera 8.
        // Easy takes 3–5 words, medium 4–7, hard 6–9.
        let words = [hola, banco, esquina, llave, acera, cuesta]
        let levels = ExerciseBuilder.buildLevels(type: "sentenceBuilder", words: words, pool: all, day: "d")
        let ids = levelWordIds(levels, "sentenceBuilder")
        // (Medium and hard then reuse a few words to fill up; easy has none that fit.)
        #expect(ids[0] == ["w_hola", "w_cuesta"])
        #expect(ids[1].prefix(2) == ["w_banco", "w_llave"])
        #expect(ids[2].prefix(2) == ["w_esquina", "w_acera"])
    }

    @Test func aSmallBankReusesWordsInsteadOfFallingShort() {
        // 10 words, but the three Definition Match levels need 15.
        let levels = ExerciseBuilder.buildLevels(type: "definitionMatch", words: all, pool: all, day: "d")
        let ids = levelWordIds(levels, "definitionMatch")
        #expect(ids.map(\.count) == [4, 5, 6])
        // Fresh words are handed out first; reuse only fills the gaps.
        #expect(ids[0] == ["w_acera", "w_llave", "w_gracias", "w_perderse"])
        #expect(ids[1].prefix(3) == ["w_esquina", "w_banco", "w_adios"])
        #expect(ids[2].prefix(3) == ["w_cuesta", "w_hola", "w_por_favor"])
    }

    @Test func eachLevelKeepsItsIdAndDifficulty() {
        let levels = ExerciseBuilder.buildLevels(type: "fillBlank", words: all, pool: all, day: "d")
        for difficulty in ExerciseBuilder.difficulties {
            let exercise = levels[ExerciseBuilder.id(type: "fillBlank", difficulty: difficulty)]?.exercise
            #expect(exercise?.difficulty == difficulty)
            #expect(exercise?.items.first?.choices?.count == ExerciseBuilder.choiceCount(difficulty: difficulty))
        }
    }

    @Test func sameDaySameLevels() {
        let a = ExerciseBuilder.buildLevels(type: "fillBlank", words: all, pool: all, day: "2026-12-09")
        let b = ExerciseBuilder.buildLevels(type: "fillBlank", words: all, pool: all, day: "2026-12-09")
        for id in a.keys {
            #expect(a[id]?.wordIds == b[id]?.wordIds)
            #expect(a[id]?.exercise.items.map(\.choices) == b[id]?.exercise.items.map(\.choices))
        }
    }

    @Test func noWordsGivesNoLevels() {
        #expect(ExerciseBuilder.buildLevels(type: "fillBlank", words: [], pool: all, day: "d").isEmpty)
    }
}

// MARK: The day's order stays put

struct ExerciseDayOrderTests {
    @Test func firstLoadOfTheDayUsesTheRanking() {
        #expect(ProgressRules.keepingEarlierOrder(["a", "b", "c"], earlier: nil) == ["a", "b", "c"])
    }

    @Test func laterLoadsKeepTheMorningOrder() {
        // After playing, "a" moved down the ranking; today's order doesn't change.
        #expect(ProgressRules.keepingEarlierOrder(["b", "c", "a"], earlier: ["a", "b", "c"]) == ["a", "b", "c"])
    }

    @Test func wordsNewSinceThenGoLastAndGoneWordsAreDropped() {
        #expect(ProgressRules.keepingEarlierOrder(["d", "b", "a"], earlier: ["a", "b", "c"]) == ["a", "b", "d"])
    }
}

// MARK: Results for the word bank

struct ExerciseWordAnswerTests {
    @Test func oneAnswerPerItem() {
        let answers = ExerciseRules.wordAnswers(wordIds: ["a", "b"], results: [true, false])
        #expect(answers == [VocabAnswer(wordId: "a", correct: true), VocabAnswer(wordId: "b", correct: false)])
    }

    @Test func seededExercisesSendNothing() {
        #expect(ExerciseRules.wordAnswers(wordIds: [], results: [true, true]).isEmpty)
        #expect(ExerciseRules.wordAnswers(wordIds: ["a"], results: [true, false]).isEmpty)
    }
}
