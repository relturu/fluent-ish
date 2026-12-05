import Testing
@testable import FluentIsh

struct CelebrationRulesTests {
    @Test func everyThirdRightAnswerInARowIsACombo() {
        var combo = CelebrationCombo()
        let levels = (0..<7).map { _ in combo.correct() }
        #expect(levels == [.correct(0), .correct(1), .combo(0),
                           .correct(2), .correct(3), .combo(1),
                           .correct(4)])
    }

    @Test func aWrongAnswerStartsTheComboAgain() {
        var combo = CelebrationCombo()
        _ = combo.correct()
        _ = combo.correct()
        combo.wrong()
        #expect(combo.inARow == 0)
        #expect(combo.correct() == .correct(2))
        #expect(combo.correct() == .correct(3))
        #expect(combo.correct() == .combo(0))
    }

    @Test func praiseRotatesThroughTheWordsInOrder() {
        #expect(Celebration.correct(0).praise(in: .spanish) == Praise(text: "¡Bien!", en: "Good!"))
        #expect(Celebration.correct(1).praise(in: .spanish).text == "¡Muy bien!")
        #expect(Celebration.correct(2).praise(in: .spanish) == Praise(text: "¡Correcto!", en: "Correct!"))
        #expect(Celebration.correct(6).praise(in: .spanish) == Praise(text: "¡Así se hace!", en: "That's the way!"))
        #expect(Celebration.correct(7).praise(in: .spanish).text == "¡Bien!")   // wraps around
        #expect(Celebration.combo(1).praise(in: .spanish).text == "¡Increíble!")
        #expect(Celebration.combo(4).praise(in: .spanish) == Praise(text: "¡Sigue así!", en: "Keep it up!"))
        #expect(Celebration.combo(6).praise(in: .spanish).text == "¡Genial!")  // wraps around
    }

    @Test func everyLanguageHasTheSameNumberOfWordsWithTheSameEnglish() {
        for n in 0..<7 {
            let english = Celebration.correct(n).praise(in: .spanish).en
            for language in LearningLanguage.allCases {
                #expect(Celebration.correct(n).praise(in: language).en == english)
            }
        }
        for n in 0..<6 {
            let english = Celebration.combo(n).praise(in: .spanish).en
            for language in LearningLanguage.allCases {
                #expect(Celebration.combo(n).praise(in: language).en == english)
            }
        }
    }

    @Test func aStartingPointShiftsTheWordsButNotTheCombo() {
        var combo = CelebrationCombo(start: 5)
        #expect(combo.correct() == .correct(5))
        #expect(combo.correct() == .correct(6))
        #expect(combo.correct() == .combo(5))
    }

    @Test func everyLanguageHasItsOwnPraise() {
        #expect(Celebration.correct(0).praise(in: .french).text == "Bien !")
        #expect(Celebration.correct(0).praise(in: .italian).text == "Bene!")
        #expect(Celebration.correct(0).praise(in: .portuguese).text == "Boa!")
        #expect(Celebration.combo(0).praise(in: .french).text == "Génial !")
        #expect(Celebration.finish(perfect: false).praise(in: .italian).text == "Ce l'hai fatta!")
        #expect(Celebration.finish(perfect: false).praise(in: .french).text == "Tu as réussi !")
    }

    @Test func aPerfectFinishSaysPerfect() {
        for language in LearningLanguage.allCases {
            let praise = Celebration.finish(perfect: true).praise(in: language)
            #expect(praise.text == language.perfect)
            #expect(praise.en == "Perfect!")
        }
        #expect(Celebration.finish(perfect: false).praise(in: .spanish).text == "¡Lo lograste!")
    }
}
