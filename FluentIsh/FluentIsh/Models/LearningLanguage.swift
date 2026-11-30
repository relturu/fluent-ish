import Foundation

nonisolated enum LearningLanguage: String, CaseIterable, Identifiable {
    case spanish = "es"
    case french = "fr"
    case italian = "it"
    case portuguese = "pt"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .spanish: "Spanish"
        case .french: "French"
        case .italian: "Italian"
        case .portuguese: "Portuguese"
        }
    }

    var flag: String {
        switch self {
        case .spanish: "🇪🇸"
        case .french: "🇫🇷"
        case .italian: "🇮🇹"
        case .portuguese: "🇧🇷"
        }
    }

    var speechLocale: String {
        switch self {
        case .spanish: "es-ES"
        case .french: "fr-FR"
        case .italian: "it-IT"
        case .portuguese: "pt-BR"
        }
    }

    var greeting: String {
        switch self {
        case .spanish: "¡Hola!"
        case .french: "Bonjour !"
        case .italian: "Ciao!"
        case .portuguese: "Olá!"
        }
    }

    var wellDone: String {
        switch self {
        case .spanish: "¡Bien hecho!"
        case .french: "Bien joué !"
        case .italian: "Ben fatto!"
        case .portuguese: "Muito bem!"
        }
    }

    var perfect: String {
        switch self {
        case .spanish: "¡Perfecto!"
        case .french: "Parfait !"
        case .italian: "Perfetto!"
        case .portuguese: "Perfeito!"
        }
    }

    func streakMessage(days: Int) -> String {
        switch self {
        case .spanish: "¡\(days) días en racha! 🔥"
        case .french: "\(days) jours de série ! 🔥"
        case .italian: "\(days) giorni di fila! 🔥"
        case .portuguese: "\(days) dias seguidos! 🔥"
        }
    }

    func greeting(for name: String) -> String {
        guard !name.isEmpty else { return greeting }
        return switch self {
        case .spanish: "¡Hola, \(name)!"
        case .french: "Bonjour, \(name) !"
        case .italian: "Ciao, \(name)!"
        case .portuguese: "Olá, \(name)!"
        }
    }

    static func supported(_ code: String) -> LearningLanguage? {
        LearningLanguage(rawValue: code.lowercased())
    }
}
