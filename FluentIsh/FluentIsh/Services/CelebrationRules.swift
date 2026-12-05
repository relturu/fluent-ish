//
//  CelebrationRules.swift
//  FluentIsh
//
//  The rules behind game celebrations (docs/plan.md "Celebrations"), with no
//  UI and no sound, so they can be unit tested (CelebrationRulesTests).
//
//  Three levels:
//    1. correct: every right answer gets a short praise word
//    2. streak:  every 3rd right answer in a row gets a stronger word
//    3. finish:  the activity is done; confetti and dancing Churro
//  A wrong answer resets the streak.
//
//  Praise is in the language being learned, with the English underneath.
//  The words rotate in order, so the same game always says the same things.
//

import Foundation

/// One celebration to show. The Int picks the praise word from its list
/// (wrapping round): how many of that kind came before it in this game,
/// plus the game's random starting point.
nonisolated enum Celebration: Equatable {
    case correct(Int)
    case streak(Int)
    case finish(perfect: Bool)
}

/// Counts right answers in a row for one game.
nonisolated struct CelebrationStreak: Equatable {
    /// Right answers in a row that make a streak (then 6, 9…).
    static let length = 3

    private(set) var inARow = 0
    private var corrects: Int
    private var streaks: Int

    /// `start` is where this game begins in the word lists, so every game
    /// doesn't open with the same word. 0 in tests; random in the app.
    init(start: Int = 0) {
        corrects = start
        streaks = start
    }

    /// A right answer: a streak on every 3rd in a row, otherwise level 1.
    mutating func correct() -> Celebration {
        inARow += 1
        if inARow.isMultiple(of: Self.length) {
            streaks += 1
            return .streak(streaks - 1)
        }
        corrects += 1
        return .correct(corrects - 1)
    }

    /// A wrong answer: the streak starts again.
    mutating func wrong() {
        inARow = 0
    }
}

/// A praise word in the learning language and its English.
nonisolated struct Praise: Equatable {
    let text: String
    let en: String
}

extension Celebration {
    /// The word to show and say for this celebration.
    func praise(in language: LearningLanguage) -> Praise {
        switch self {
        case .correct(let n): Self.pick(Self.correctWords(language), n)
        case .streak(let n): Self.pick(Self.streakWords(language), n)
        case .finish(let perfect): perfect ? Self.perfectWord(language) : Self.finishWord(language)
        }
    }

    private static func pick(_ words: [Praise], _ n: Int) -> Praise {
        words[max(0, n) % words.count]
    }

    // Short and common, so they're easy to hear and remember. Spanish stays
    // neutral between Spain and Latin America; Portuguese is Brazilian (the
    // app's pt voice). Same English for every language, same order.
    // Reworked Dec 1 (Sai): correct words are about the answer (1–3 words, so
    // they're said before the pop-up fades); "keep it up" moved to streaks.

    private static func correctWords(_ language: LearningLanguage) -> [Praise] {
        let words: [String] = switch language {
        case .spanish: ["¡Bien!", "¡Muy bien!", "¡Correcto!", "¡Exacto!",
                        "¡Eso es!", "¡Bien hecho!", "¡Así se hace!"]
        case .french: ["Bien !", "Très bien !", "C'est juste !", "Exactement !",
                       "C'est ça !", "Bien joué !", "Voilà !"]
        case .italian: ["Bene!", "Molto bene!", "Giusto!", "Esatto!",
                        "Proprio così!", "Ben fatto!", "Così si fa!"]
        case .portuguese: ["Boa!", "Muito bem!", "Correto!", "Exato!",
                           "Isso mesmo!", "Mandou bem!", "É isso aí!"]
        }
        let english = ["Good!", "Very good!", "Correct!", "Exactly!",
                       "That's it!", "Well done!", "That's the way!"]
        return zip(words, english).map { Praise(text: $0, en: $1) }
    }

    private static func streakWords(_ language: LearningLanguage) -> [Praise] {
        let words: [String] = switch language {
        case .spanish: ["¡Genial!", "¡Increíble!", "¡Excelente!", "¡Fantástico!",
                        "¡Sigue así!", "¡Qué racha!"]
        case .french: ["Génial !", "Incroyable !", "Excellent !", "Fantastique !",
                       "Continue comme ça !", "Quelle série !"]
        case .italian: ["Grande!", "Incredibile!", "Eccellente!", "Fantastico!",
                        "Continua così!", "Che serie!"]
        case .portuguese: ["Ótimo!", "Incrível!", "Excelente!", "Fantástico!",
                           "Continue assim!", "Que sequência!"]
        }
        let english = ["Great!", "Amazing!", "Excellent!", "Fantastic!",
                       "Keep it up!", "What a streak!"]
        return zip(words, english).map { Praise(text: $0, en: $1) }
    }

    private static func finishWord(_ language: LearningLanguage) -> Praise {
        switch language {
        case .spanish: Praise(text: "¡Lo lograste!", en: "You did it!")
        case .french: Praise(text: "Tu as réussi !", en: "You did it!")
        case .italian: Praise(text: "Ce l'hai fatta!", en: "You did it!")
        case .portuguese: Praise(text: "Você conseguiu!", en: "You did it!")
        }
    }

    /// Uses the existing `LearningLanguage.perfect` so the app says it one way.
    private static func perfectWord(_ language: LearningLanguage) -> Praise {
        Praise(text: language.perfect, en: "Perfect!")
    }
}
