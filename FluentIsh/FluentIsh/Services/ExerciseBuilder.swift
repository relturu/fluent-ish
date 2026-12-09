//
//  ExerciseBuilder.swift
//  FluentIsh
//
//  Builds Skill Exercises from the user's own words (word bank restructure,
//  Phase 3), so exercises review what the user knows least. The result is a
//  normal `Exercise`, so ExerciseView plays it like a seeded one.
//
//  - Definition Match: Spanish term ↔ English definition.
//  - Fill in the Blank: the word blanked out of its example sentence; wrong
//    choices are other words of the same part of speech (same gender for
//    nouns, so the article doesn't give the answer away), always from a
//    different category, so only one choice makes sense in the sentence.
//  - Sentence Builder: the English example is the prompt; the player builds
//    the Spanish example from shuffled tiles. Medium adds 1 decoy tile and
//    hard adds 2: close wrong words like "la" for "el" (see `decoys`).
//
//  Easy, medium and hard of a type use different words (`buildLevels`): the
//  levels take turns down the ranked list, so playing one doesn't give away
//  the next.
//
//  Shuffles use a generator seeded from the day, type and difficulty, so an
//  exercise looks the same every time it's opened that day. No UI and no
//  Firebase: tested in FluentIshTests/ExerciseBuilderTests.swift.
//

import Foundation

/// A built exercise plus the word behind each item (`wordIds[i]` ↔
/// `exercise.items[i]`), so results can update the word bank.
struct BuiltExercise {
    let exercise: Exercise
    let wordIds: [String]
}

nonisolated enum ExerciseBuilder {
    static let types = ["fillBlank", "sentenceBuilder", "definitionMatch"]
    static let difficulties = ["easy", "medium", "hard"]

    /// Document-style ID for the daily log ("done today" tick, XP once a day).
    static func id(type: String, difficulty: String) -> String { "gen_\(type)_\(difficulty)" }

    /// Items per exercise: Definition Match pairs, or screens for the others.
    static func itemCount(type: String, difficulty: String) -> Int {
        let base = type == "definitionMatch" ? 4 : 3
        switch difficulty {
        case "hard": return base + 2
        case "medium": return base + 1
        default: return base
        }
    }

    /// Fill in the Blank options: 3 on easy (plan.md), 4 otherwise.
    static func choiceCount(difficulty: String) -> Int { difficulty == "easy" ? 3 : 4 }

    /// Shortest example sentence (in words) for Sentence Builder, so hard
    /// never hands out a 3-word sentence. The ranges overlap (3–5, 4–7, 6–9)
    /// so every level has enough sentences.
    static func minSentenceWords(difficulty: String) -> Int {
        switch difficulty {
        case "easy": 3
        case "medium": 4
        default: 6
        }
    }

    /// Longest example sentence (in words) for Sentence Builder.
    static func maxSentenceWords(difficulty: String) -> Int {
        switch difficulty {
        case "easy": 5
        case "medium": 7
        default: 9
        }
    }

    /// Builds one exercise. `words` is the word bank, least familiar first
    /// (then starter words); items take the first eligible words in that
    /// order. `pool` supplies wrong choices and decoys. nil if too few words fit.
    static func build(type: String, difficulty: String, words: [Word], pool: [Word], seed: String) -> BuiltExercise? {
        var draft = Draft(type: type, difficulty: difficulty, seed: seed)
        while !draft.isFull, draft.take(from: words, pool: pool, skipping: []) != nil {}
        return draft.finished(language: words.first?.language ?? "es")
    }

    /// Builds easy, medium and hard of one type with **different words**, so
    /// playing one level doesn't give away the answers of the next. The
    /// levels take turns down the ranked list (easy, medium, hard, easy, …),
    /// each taking its next unused word that fits it, so every level gets
    /// some of the least familiar words. If a level runs out of unused words
    /// (a small bank), it reuses the other levels' words. Shuffles are seeded
    /// by `day` and the exercise ID, like `build`. Keyed by exercise ID; a
    /// level that can't be built is missing.
    static func buildLevels(type: String, words: [Word], pool: [Word], day: String) -> [String: BuiltExercise] {
        var drafts = difficulties.map {
            Draft(type: type, difficulty: $0, seed: "\(day)_\(id(type: type, difficulty: $0))")
        }
        var taken: Set<String> = []
        var anyTaken = true
        while anyTaken {
            anyTaken = false
            for index in drafts.indices where !drafts[index].isFull {
                if let id = drafts[index].take(from: words, pool: pool, skipping: taken) {
                    taken.insert(id)
                    anyTaken = true
                }
            }
        }
        for index in drafts.indices {
            while !drafts[index].isFull, drafts[index].take(from: words, pool: pool, skipping: []) != nil {}
        }

        var result: [String: BuiltExercise] = [:]
        for draft in drafts {
            if let built = draft.finished(language: words.first?.language ?? "es") {
                result[built.exercise.id ?? ""] = built
            }
        }
        return result
    }

    /// One exercise being filled, item by item.
    struct Draft {
        let type: String
        let difficulty: String
        let count: Int
        private var rng: SeededGenerator
        private(set) var items: [ExerciseItem] = []
        private(set) var wordIds: [String] = []
        private var usedAnswers: Set<String> = []
        /// Words that can't make an item at this level, so they aren't tried
        /// again (that would also use up the seeded shuffles differently).
        private var unfit: Set<String> = []

        init(type: String, difficulty: String, seed: String) {
            self.type = type
            self.difficulty = difficulty
            count = ExerciseBuilder.itemCount(type: type, difficulty: difficulty)
            rng = SeededGenerator(seed: seed)
        }

        var isFull: Bool { items.count >= count }

        /// Adds an item from the first word in `words` that isn't in
        /// `skipping` and fits this level. Returns its word ID, or nil if no
        /// word fits.
        mutating func take(from words: [Word], pool: [Word], skipping: Set<String>) -> String? {
            for word in words {
                guard let id = word.id, !skipping.contains(id), !wordIds.contains(id), !unfit.contains(id) else { continue }
                let item: ExerciseItem?
                switch type {
                case "fillBlank": item = ExerciseBuilder.fillBlank(word, difficulty: difficulty, pool: pool, rng: &rng)
                case "sentenceBuilder":
                    item = ExerciseBuilder.sentenceBuilder(word, difficulty: difficulty, pool: pool, rng: &rng)
                default: item = ExerciseBuilder.definitionMatch(word)
                }
                // Two items with the same answer would be ambiguous (e.g. two
                // matching definitions), so skip the second.
                guard let item, usedAnswers.insert(ExerciseBuilder.normalized(item.answer)).inserted else {
                    unfit.insert(id)
                    continue
                }
                items.append(item)
                wordIds.append(id)
                return id
            }
            return nil
        }

        /// The exercise, or nil if too few words fit.
        func finished(language: String) -> BuiltExercise? {
            guard items.count >= (type == "definitionMatch" ? 2 : 1) else { return nil }
            let exercise = Exercise(id: ExerciseBuilder.id(type: type, difficulty: difficulty), language: language,
                                    type: type, title: ExerciseBuilder.title(type),
                                    subtitle: ExerciseBuilder.subtitle(type), difficulty: difficulty, items: items)
            return BuiltExercise(exercise: exercise, wordIds: wordIds)
        }
    }

    // MARK: Item builders

    static func definitionMatch(_ word: Word) -> ExerciseItem {
        ExerciseItem(prompt: word.term, answer: word.definitionEn)
    }

    /// nil if the word doesn't appear unchanged in its example (e.g. a verb
    /// that's conjugated there), or there aren't enough wrong choices.
    static func fillBlank(_ word: Word, difficulty: String, pool: [Word],
                          rng: inout SeededGenerator) -> ExerciseItem? {
        guard let example = word.example, let found = blank(word, in: example) else { return nil }
        let capitalized = found.answer.first?.isUppercase ?? false
        let answerKey = normalized(found.answer)

        // Only words from another category: a same-category word ("té" for
        // "café") would often fit the sentence too. Same part of speech first
        // (and same gender for nouns), then any single word.
        let candidates = pool.filter {
            $0.id != word.id && $0.category != word.category && !bareForm($0).contains(" ")
        }
        let close = candidates.filter {
            $0.partOfSpeech == word.partOfSpeech && (word.partOfSpeech != "noun" || $0.gender == word.gender)
        }
        var wrong: [String] = []
        for other in close.shuffled(using: &rng) + candidates.shuffled(using: &rng) {
            guard wrong.count < choiceCount(difficulty: difficulty) - 1 else { break }
            var form = bareForm(other)
            if capitalized { form = form.prefix(1).uppercased() + form.dropFirst() }
            guard normalized(form) != answerKey, !wrong.contains(form) else { continue }
            wrong.append(form)
        }
        guard wrong.count == choiceCount(difficulty: difficulty) - 1 else { return nil }
        return ExerciseItem(prompt: found.prompt, answer: found.answer,
                            choices: ([found.answer] + wrong).shuffled(using: &rng), promptEn: word.exampleEn)
    }

    /// nil without an example and translation, or if the example is too short
    /// or too long for the difficulty.
    static func sentenceBuilder(_ word: Word, difficulty: String, pool: [Word],
                                rng: inout SeededGenerator) -> ExerciseItem? {
        guard let example = word.example, let english = word.exampleEn else { return nil }
        let answerTiles = ExerciseRules.words(example)
        guard answerTiles.count >= minSentenceWords(difficulty: difficulty),
              answerTiles.count <= maxSentenceWords(difficulty: difficulty) else { return nil }

        let tiles = answerTiles + decoys(for: answerTiles, word: word, count: decoyCount(difficulty: difficulty),
                                         pool: pool, rng: &rng)
        // Never hand over the tiles already in order.
        var shuffled = tiles.shuffled(using: &rng)
        if Array(shuffled.prefix(answerTiles.count)) == answerTiles { shuffled = Array(shuffled.reversed()) }
        return ExerciseItem(prompt: english, answer: example, choices: shuffled)
    }

    // MARK: Sentence Builder decoys

    /// Extra wrong tiles in Sentence Builder: none on easy, 1 on medium, 2 on hard.
    static func decoyCount(difficulty: String) -> Int {
        switch difficulty {
        case "hard": 2
        case "medium": 1
        default: 0
        }
    }

    /// Small words with a close but wrong partner. Swapping one gives a
    /// sentence that looks almost right but doesn't match the English.
    /// Matched exactly (lowercased), so "está" (the verb) isn't taken for "esta".
    static let swaps: [String: String] = [
        "el": "la", "la": "el", "los": "las", "las": "los",
        "un": "una", "una": "un", "unos": "unas", "unas": "unos",
        "yo": "tú", "tú": "yo", "él": "ella", "ella": "él",
        "nosotros": "ellos", "ellos": "nosotros",
        "mi": "tu", "tu": "mi", "me": "te", "te": "me",
        "este": "esta", "esta": "este", "ese": "esa", "esa": "ese",
    ]

    /// Wrong tiles that almost fit, closest first:
    /// 1. a swapped article or pronoun ("la" for "el", "tú" for "yo"),
    /// 2. the item's word swapped for another of the same part of speech
    ///    (same gender for nouns, like Fill in the Blank),
    /// 3. any single word from the pool, if the first two run out.
    /// A decoy keeps the punctuation and capital of the tile it copies
    /// ("¿Dónde" → "¿Cuándo"), so the punctuation doesn't give it away. Decoys never
    /// match a word already in the sentence.
    static func decoys(for answerTiles: [String], word: Word, count: Int, pool: [Word],
                       rng: inout SeededGenerator) -> [String] {
        guard count > 0 else { return [] }

        let swapped = answerTiles.compactMap { tile in
            swaps[core(tile).lowercased()].map { replacingCore(of: tile, with: $0) }
        }
        var sameKind: [String] = []
        let forms = Set([word.lemma, bareForm(word)].map(normalized))
        if let tile = answerTiles.first(where: { forms.contains(normalized(core($0))) }) {
            sameKind = pool
                .filter { $0.id != word.id && $0.partOfSpeech == word.partOfSpeech
                    && (word.partOfSpeech != "noun" || $0.gender == word.gender) }
                .map(bareForm)
                .filter { !$0.contains(" ") }
                .map { replacingCore(of: tile, with: $0) }
        }
        let anyWord = pool.map(bareForm).filter { !$0.contains(" ") }

        var used = Set(answerTiles.map { normalized(core($0)) })
        var result: [String] = []
        for candidate in swapped.shuffled(using: &rng) + sameKind.shuffled(using: &rng)
            + anyWord.shuffled(using: &rng) where result.count < count {
            guard used.insert(normalized(core(candidate))).inserted else { continue }
            result.append(candidate)
        }
        return result
    }

    /// A tile without the punctuation around it: "¿Dónde" → "Dónde".
    static func core(_ tile: String) -> String {
        tile.trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.symbols))
    }

    /// Replaces a tile's word but keeps its punctuation and capital:
    /// ("¿Dónde", "cuándo") → "¿Cuándo".
    static func replacingCore(of tile: String, with text: String) -> String {
        let old = core(tile)
        guard !old.isEmpty, let range = tile.range(of: old) else { return text }
        let capitalized = old.first?.isUppercase ?? false
        let new = capitalized ? text.prefix(1).uppercased() + text.dropFirst() : text
        return tile.replacingCharacters(in: range, with: new)
    }

    // MARK: Helpers

    /// The example with the word replaced by "___", and the exact text that
    /// was replaced (it keeps the example's capitals: "Hola" in "¡Hola! …").
    static func blank(_ word: Word, in example: String) -> (prompt: String, answer: String)? {
        let forms = Set([word.lemma, bareForm(word)].map(normalized))
        // Expressions ("por favor"): find the phrase itself.
        if let phrase = forms.first(where: { $0.contains(" ") }),
           let range = example.range(of: phrase, options: [.caseInsensitive, .diacriticInsensitive]) {
            return (example.replacingCharacters(in: range, with: ExerciseRules.blank), String(example[range]))
        }
        // Single words: a whole token, ignoring punctuation around it.
        var tokens = example.components(separatedBy: " ")
        for (index, token) in tokens.enumerated() {
            let core = token.trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.symbols))
            guard !core.isEmpty, forms.contains(normalized(core)), let range = token.range(of: core) else { continue }
            tokens[index] = token.replacingCharacters(in: range, with: ExerciseRules.blank)
            return (tokens.joined(separator: " "), core)
        }
        return nil
    }

    /// The term without its article: "la acera" → "acera".
    static func bareForm(_ word: Word) -> String {
        for article in ["el ", "la ", "los ", "las "] where word.term.hasPrefix(article) {
            return String(word.term.dropFirst(article.count))
        }
        return word.lemma
    }

    static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "es"))
    }

    static func title(_ type: String) -> String {
        switch type {
        case "fillBlank": "Fill in the Blank"
        case "sentenceBuilder": "Sentence Builder"
        default: "Definition Match"
        }
    }

    static func subtitle(_ type: String) -> String {
        switch type {
        case "fillBlank": "Completa la Frase"
        case "sentenceBuilder": "Construye la Frase"
        default: "Une las Parejas"
        }
    }
}

/// A small repeatable random generator (SplitMix64). Seeded from a string
/// with FNV-1a, because Swift's `hashValue` changes on every launch.
nonisolated struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: String) {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in seed.utf8 { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3 }
        state = hash
    }

    mutating func next() -> UInt64 {
        state &+= 0x9e37_79b9_7f4a_7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
        z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
        return z ^ (z >> 31)
    }
}
