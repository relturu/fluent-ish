import Testing
import UserNotifications
@testable import FluentIsh

struct LearningLanguageTests {
    @Test func supportedLanguagesHaveStableCodesNamesFlagsAndVoices() {
        #expect(LearningLanguage.allCases.map(\.rawValue) == ["es", "fr", "it", "pt"])
        #expect(LearningLanguage.allCases.map(\.name) == ["Spanish", "French", "Italian", "Portuguese"])
        #expect(LearningLanguage.allCases.map(\.speechLocale) == ["es-ES", "fr-FR", "it-IT", "pt-BR"])
    }

    @Test func languageCodesAreCaseInsensitiveAndUnsupportedCodesAreRejected() {
        #expect(LearningLanguage.supported("FR") == .french)
        #expect(LearningLanguage.supported("pt") == .portuguese)
        #expect(LearningLanguage.supported("de") == nil)
    }

    @Test func greetingsMatchTheSelectedLanguage() {
        #expect(LearningLanguage.spanish.greeting(for: "Ana") == "¡Hola, Ana!")
        #expect(LearningLanguage.french.greeting(for: "Ana") == "Bonjour, Ana !")
        #expect(LearningLanguage.italian.greeting(for: "Ana") == "Ciao, Ana!")
        #expect(LearningLanguage.portuguese.greeting(for: "Ana") == "Olá, Ana!")
    }

    @Test func celebrationsMatchTheSelectedLanguage() {
        #expect(LearningLanguage.spanish.wellDone == "¡Bien hecho!")
        #expect(LearningLanguage.french.wellDone == "Bien joué !")
        #expect(LearningLanguage.italian.wellDone == "Ben fatto!")
        #expect(LearningLanguage.portuguese.wellDone == "Muito bem!")
        #expect(LearningLanguage.french.perfect == "Parfait !")
    }
}

struct DailyReminderServiceTests {
    @Test func defaultReminderTimeIsNoon() throws {
        let minuteOfDay = DailyReminderService.defaultMinuteOfDay
        let request = try DailyReminderService.request(hour: minuteOfDay / 60, minute: minuteOfDay % 60,
                                                       dailyGoalMinutes: 10)
        let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)

        #expect(trigger.dateComponents.hour == 12)
        #expect(trigger.dateComponents.minute == 0)
    }

    @Test func requestRepeatsEveryDayAtTheSelectedLocalTime() throws {
        let request = try DailyReminderService.request(hour: 12, minute: 30, dailyGoalMinutes: 10)
        let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)

        #expect(request.identifier == DailyReminderService.identifier)
        #expect(trigger.repeats)
        #expect(trigger.dateComponents.hour == 12)
        #expect(trigger.dateComponents.minute == 30)
    }

    @Test(arguments: [5, 15])
    func notificationBodyIncludesTheSavedGoal(minutes: Int) throws {
        let request = try DailyReminderService.request(hour: 12, minute: 0, dailyGoalMinutes: minutes)

        #expect(request.content.body ==
                "Your \(minutes)-minute daily practice goal is ready. Open Fluent·ish to keep your streak going.")
    }

    @Test func requestRejectsInvalidTimes() {
        #expect(throws: DailyReminderError.self) {
            try DailyReminderService.request(hour: 24, minute: 0, dailyGoalMinutes: 10)
        }
        #expect(throws: DailyReminderError.self) {
            try DailyReminderService.request(hour: 12, minute: 60, dailyGoalMinutes: 10)
        }
        #expect(throws: DailyReminderError.self) {
            try DailyReminderService.request(hour: 12, minute: 0, dailyGoalMinutes: 0)
        }
    }
}
