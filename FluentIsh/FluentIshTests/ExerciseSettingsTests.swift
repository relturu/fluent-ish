//
//  ExerciseSettingsTests.swift
//  FluentIshTests
//
//  The sizes, names and small text helpers of the exercise builder (word
//  bank restructure, Phase 3): IDs that go into dailyLog.exercisesCompleted,
//  how many items and choices each difficulty has, and the seeded shuffles.
//

import Foundation
import Testing
@testable import FluentIsh

// MARK: Helpers

private func word(_ id: String, _ term: String, lemma: String? = nil, pos: String = "noun",
                  definition: String = "", example: String? = nil, exampleEn: String? = nil) -> Word {
    var w = Word(language: "es", term: term, lemma: lemma ?? term, gender: nil, partOfSpeech: pos,
                 definitionEn: definition.isEmpty ? "meaning of \(term)" : definition,
                 category: "Basics", level: "A2", example: example, exampleEn: exampleEn, azure: nil)
    w.id = id
    return w
}

/// Enough words with examples for every exercise type to build.
private let bank = [
    word("w_acera", "la acera", lemma: "acera", definition: "sidewalk",
         example: "Camina por la acera, que hay mucho tráfico.", exampleEn: "Walk on the sidewalk."),
    word("w_esquina", "la esquina", lemma: "esquina", definition: "corner",
         example: "Hay una panadería en la esquina.", exampleEn: "There's a bakery on the corner."),
    word("w_cuesta", "la cuesta", lemma: "cuesta", definition: "slope",
         example: "Esta cuesta es dura.", exampleEn: "This hill is tough."),
    word("w_llave", "la llave", lemma: "llave", definition: "key",
         example: "Le dejé una llave a la vecina.", exampleEn: "I left a key with my neighbor."),
    word("w_banco", "el banco", lemma: "banco", definition: "bench",
         example: "Nos sentamos en un banco del parque.", exampleEn: "We sat on a park bench."),
    word("w_ventana", "la ventana", lemma: "ventana", definition: "window",
         example: "Abre la ventana, por favor.", exampleEn: "Open the window, please."),
]

private let acera = bank[0]
private let banco = bank[4]
private let hola = word("w_hola", "hola", pos: "interjection", definition: "hello")
private let perderse = word("w_perderse", "perderse", pos: "verb", definition: "to get lost")

// MARK: Settings

struct ExerciseSettingsTests {
    @Test func idsAreGenTypeDifficultyAndUniquePerExercise() {
        #expect(ExerciseBuilder.id(type: "fillBlank", difficulty: "easy") == "gen_fillBlank_easy")
        let ids = ExerciseBuilder.types.flatMap { type in
            ExerciseBuilder.difficulties.map { ExerciseBuilder.id(type: type, difficulty: $0) }
        }
        #expect(ids.count == 9 && Set(ids).count == 9)     // 3 types × 3 difficulties, no clashes in dailyLog
    }

    @Test func fillBlankHasThreeChoicesOnEasyAndFourOtherwise() {
        #expect(ExerciseBuilder.choiceCount(difficulty: "easy") == 3)
        #expect(ExerciseBuilder.choiceCount(difficulty: "medium") == 4)
        #expect(ExerciseBuilder.choiceCount(difficulty: "hard") == 4)
    }

    @Test func sentenceLengthLimitGrowsWithDifficulty() {
        // Sentence Builder sentences are 3–5 / 4–7 / 6–9 words (docs/plan.md,
        // "Size by difficulty"); this is the longest each level allows.
        #expect(ExerciseBuilder.maxSentenceWords(difficulty: "easy") == 5)
        #expect(ExerciseBuilder.maxSentenceWords(difficulty: "medium") == 7)
        #expect(ExerciseBuilder.maxSentenceWords(difficulty: "hard") == 9)
    }

    @Test func itemCountsByTypeAndDifficulty() {
        let levels = ["easy", "medium", "hard"]
        #expect(levels.map { ExerciseBuilder.itemCount(type: "definitionMatch", difficulty: $0) } == [4, 5, 6])
        #expect(levels.map { ExerciseBuilder.itemCount(type: "fillBlank", difficulty: $0) } == [3, 4, 5])
        #expect(levels.map { ExerciseBuilder.itemCount(type: "sentenceBuilder", difficulty: $0) } == [3, 4, 5])
    }

    @Test func everyTypeHasATitleAndSubtitle() {
        #expect(ExerciseBuilder.title("fillBlank") == "Fill in the Blank")
        #expect(ExerciseBuilder.title("sentenceBuilder") == "Sentence Builder")
        #expect(ExerciseBuilder.title("definitionMatch") == "Definition Match")
        for type in ExerciseBuilder.types { #expect(!ExerciseBuilder.subtitle(type).isEmpty) }
    }

    @Test func aBuiltExerciseCarriesItsIdTitleAndDifficulty() throws {
        let built = try #require(ExerciseBuilder.build(type: "definitionMatch", difficulty: "medium", words: bank,
                                                       pool: bank, seed: "2026-11-24_gen_definitionMatch_medium"))
        #expect(built.exercise.id == "gen_definitionMatch_medium")
        #expect(built.exercise.title == "Definition Match")
        #expect(built.exercise.difficulty == "medium")
        #expect(built.exercise.language == "es")
    }
}

// MARK: Text helpers

struct ExerciseTextHelperTests {
    @Test func bareFormDropsAnArticle() {
        #expect(ExerciseBuilder.bareForm(acera) == "acera")
        #expect(ExerciseBuilder.bareForm(banco) == "banco")
        #expect(ExerciseBuilder.bareForm(word("w_ojos", "los ojos", lemma: "ojo")) == "ojos")
    }

    @Test func bareFormKeepsTheLemmaWhenThereIsNoArticle() {
        #expect(ExerciseBuilder.bareForm(hola) == "hola")
        #expect(ExerciseBuilder.bareForm(perderse) == "perderse")
    }

    @Test func normalizedIgnoresCaseAndAccents() {
        #expect(ExerciseBuilder.normalized("Adiós") == ExerciseBuilder.normalized("adios"))
        #expect(ExerciseBuilder.normalized("ÉXITO") == ExerciseBuilder.normalized("éxito"))
    }

    @Test func coreStripsPunctuationAroundATile() {
        #expect(ExerciseBuilder.core("¿Dónde") == "Dónde")
        #expect(ExerciseBuilder.core("yo.") == "yo")
        #expect(ExerciseBuilder.core("hola") == "hola")
    }

    @Test func replacingCoreKeepsPunctuationAndCapital() {
        #expect(ExerciseBuilder.replacingCore(of: "¿Dónde", with: "cuándo") == "¿Cuándo")
        #expect(ExerciseBuilder.replacingCore(of: "yo.", with: "tú") == "tú.")
        #expect(ExerciseBuilder.replacingCore(of: "casa", with: "tienda") == "tienda")
    }
}

// MARK: Seeded shuffles

struct SeededGeneratorTests {
    private func draws(_ seed: String) -> [UInt64] {
        var rng = SeededGenerator(seed: seed)
        return (0..<5).map { _ in rng.next() }
    }

    @Test func sameSeedSameSequence() {
        #expect(draws("2026-11-24_gen_fillBlank_easy") == draws("2026-11-24_gen_fillBlank_easy"))
    }

    @Test func differentSeedsDiffer() {
        #expect(draws("2026-11-24_gen_fillBlank_easy") != draws("2026-11-25_gen_fillBlank_easy"))
        #expect(draws("2026-11-24_gen_fillBlank_easy") != draws("2026-11-24_gen_fillBlank_hard"))
    }
}

struct BuildOrderTests {
    @Test func theSameWordsComeBackInTheSameOrderOnAnyDay() throws {
        let monday = try #require(ExerciseBuilder.build(type: "sentenceBuilder", difficulty: "medium", words: bank,
                                                        pool: bank, seed: "2026-11-23_gen_sentenceBuilder_medium"))
        let tuesday = try #require(ExerciseBuilder.build(type: "sentenceBuilder", difficulty: "medium", words: bank,
                                                         pool: bank, seed: "2026-11-24_gen_sentenceBuilder_medium"))
        // Which words are used depends on the bank's order, not the day.
        #expect(monday.wordIds == tuesday.wordIds)
    }
}
