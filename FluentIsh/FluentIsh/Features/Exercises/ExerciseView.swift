//
//  ExerciseView.swift
//  FluentIsh
//
//  One Skill Exercise, opened from Today's Skill Exercises rows: built from
//  the user's least familiar words (ExerciseBuilder), or a seeded one from
//  the `exercises` collection. It plays the items one by one, then saves
//  with `appState.record(.exercise(id:), words:)` and shows the recap.
//
//  Design: design/ai-studio/src/pages/GamesAndExercises.tsx lines 1107–1553,
//  docs/design_screenshots/fill-blank-playing.png. plan.md overrides the
//  mockup: +10 XP per exercise (once a day), hints are free in V1, wrong
//  answers can be retried, accuracy counts first tries only.
//
//  The three item views (ExerciseItemViews.swift) report back with
//  `onDone(firstTry:)`; this view owns the header, progress and saving.
//

import SwiftUI

struct ExerciseView: View {
    let exercise: Exercise
    /// The word behind each item (built exercises only). Each item's
    /// first-try result updates that word in the user's word bank.
    var wordIds: [String] = []

    @Environment(AppState.self) private var appState

    @State private var index = 0
    /// First-try result per item, in item order (a hinted item is false).
    @State private var results: [Bool] = []
    private var firstTryCorrect: Int { results.filter { $0 }.count }
    @State private var hintsUsed = 0
    /// Bumped by the header's "?" button; the item view reacts to it.
    @State private var hintRequest = 0
    @State private var showHowTo = false
    @State private var startedAt = Date()
    @State private var phase = Phase.playing
    /// Praise for each right answer, a streak for 3 in a row, confetti on
    /// the final answer (Components/Celebrations.swift).
    @State private var celebrations = Celebrations()
    /// No wrong answers and no hints so far: the finish says "¡Perfecto!".
    @State private var flawless = true
    /// Bumped when the final confetti closes: the board then does what its
    /// Finish button does, so Continue goes straight to the recap.
    @State private var finishRequest = 0

    enum Phase {
        case playing
        case saving
        case failed(String)
        case done(ActivityOutcome)
    }

    private var isMatch: Bool { exercise.type == "definitionMatch" }
    /// Definition Match is one board; the others are one screen per item.
    private var screens: Int { isMatch ? 1 : exercise.items.count }
    private var isLastScreen: Bool { index >= screens - 1 }

    var body: some View {
        Group {
            switch phase {
            case .playing:
                playing
            case .saving:
                ProgressView("Saving…").frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed(let message):
                failed(message)
            case .done(let outcome):
                ExerciseRecap(exercise: exercise, outcome: outcome, hintsUsed: hintsUsed,
                              accuracy: ExerciseRules.accuracyPercent(firstTry: firstTryCorrect,
                                                                       total: exercise.items.count))
            }
        }
        .background(Color.canvas)
        .safeAreaInset(edge: .top, spacing: 0) {
            GameHeaderBar(title: exercise.title, subtitle: subtitle,
                          onHowToPlay: isPlaying ? { showHowTo = true } : nil,
                          onHint: isPlaying ? { hintsUsed += 1; hintRequest += 1 } : nil)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showHowTo) {
            let howTo = howTo(exercise.type)
            HowToPlaySheet(intro: howTo.intro, steps: howTo.steps)
        }
        // First time each exercise type is opened; replays go straight in.
        .howToPlayOnFirstVisit(exercise.type) { showHowTo = true }
        .celebrations(celebrations) {
            if isPlaying { finishRequest += 1 }
        }
    }

    /// Turns each answer into a celebration. Wrong resets the streak; a hint
    /// is neutral. The final answer (right or hinted) is the finish.
    private func answered(_ answer: ExerciseAnswer, isFinal: Bool) {
        switch answer {
        case .wrong:
            flawless = false
            celebrations.wrong()
            return
        case .hinted:
            flawless = false
        case .right:
            break
        }
        if isFinal {
            celebrations.finish(perfect: flawless)
        } else if answer == .right {
            celebrations.correct()
        }
    }

    private var isPlaying: Bool {
        if case .playing = phase { true } else { false }
    }

    private var subtitle: String {
        let level = exercise.difficulty.capitalized
        guard isPlaying else { return level }
        return isMatch ? "\(level) · \(exercise.items.count) pairs" : "\(level) · \(index + 1) of \(screens)"
    }

    // MARK: Playing

    @ViewBuilder
    private var playing: some View {
        switch exercise.type {
        case "fillBlank":
            FillBlankItemView(item: exercise.items[index], number: index + 1, total: screens,
                              isLast: isLastScreen, hintRequest: hintRequest, finishRequest: finishRequest,
                              onAnswer: answered, onDone: advance)
                .id(index)              // fresh state for each item
        case "sentenceBuilder":
            SentenceBuilderItemView(item: exercise.items[index], number: index + 1, total: screens,
                                    isLast: isLastScreen, hintRequest: hintRequest, finishRequest: finishRequest,
                                    onAnswer: answered, onDone: advance)
                .id(index)
        default:
            DefinitionMatchView(items: exercise.items, hintRequest: hintRequest, finishRequest: finishRequest,
                                onAnswer: answered) { firstTries in
                results = firstTries
                finish()
            }
        }
    }

    private func advance(firstTry: Bool) {
        results.append(firstTry)
        // Praise belongs to the question it was for: gone when the next opens.
        celebrations.clearPopup()
        if isLastScreen {
            finish()
        } else {
            withAnimation(.easeInOut(duration: 0.2)) { index += 1 }
        }
    }

    // MARK: Saving

    private func finish() {
        guard let id = exercise.id else {
            phase = .failed("This exercise has no ID, so it can't be saved.")
            return
        }
        phase = .saving
        let minutes = ExerciseRules.minutes(from: startedAt, to: Date())
        let words = ExerciseRules.wordAnswers(wordIds: wordIds, results: results)
        Task {
            do {
                let outcome = try await appState.record(.exercise(id: id), minutes: minutes, words: words)
                // The celebration already played on the final answer; the
                // recap shows the XP.
                Haptics.success()
                phase = .done(outcome)
            } catch {
                Haptics.error()
                phase = .failed("Couldn't save: \(error.localizedDescription)")
            }
        }
    }

    private func failed(_ message: String) -> some View {
        VStack(spacing: 14) {
            MascotView(mood: .thinking, size: .md)
            Text(message).textStyle(.body).foregroundStyle(Color.ink).multilineTextAlignment(.center)
            Button("Try again") { finish() }
                .buttonStyle(.tactile(.primary, size: .small))
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: How to play (Components/HowToPlaySheet.swift, same look as Connections)

    private func howTo(_ type: String) -> (intro: String, steps: [HowToPlaySheet.Step]) {
        let language = appState.targetLanguage.name
        return switch type {
        case "fillBlank":
            ("Pick the missing word to complete each sentence.",
             [.init(text: "Read the sentence and its English meaning.", icon: "text.alignleft"),
              .init(text: "Tap the \(language) word that fills the blank.", icon: "hand.tap"),
              .init(text: "Stuck? Use \"?\" to see the answer (free).", icon: "questionmark.circle"),
              .init(text: "Fill every blank to finish!", icon: "trophy")])
        case "sentenceBuilder":
            ("Build the \(language) sentence that matches the English.",
             [.init(text: "Tap the \(language) words in order.", icon: "hand.tap"),
              .init(text: "Tap a placed word to send it back.", icon: "arrow.uturn.backward"),
              .init(text: "Tap Check. Stuck? Use \"?\" for the next word (free).", icon: "checkmark.circle"),
              .init(text: "Build every sentence to finish!", icon: "trophy")])
        default:
            ("Match each \(language) word with its English meaning.",
             [.init(text: "Tap a \(language) word, then its meaning.", icon: "hand.tap"),
              .init(text: "Matched pairs fade out.", icon: "checkmark.circle"),
              .init(text: "Stuck? Use \"?\" to match the next pair (free).", icon: "questionmark.circle"),
              .init(text: "Match every pair to finish!", icon: "trophy")])
        }
    }
}

// MARK: - Recap

/// The end-of-exercise summary. Sean's Session Review (porting-guide.md,
/// GamesAndExercises.tsx lines 217–445) replaces this when it exists; keep
/// passing it the same numbers.
struct ExerciseRecap: View {
    let exercise: Exercise
    let outcome: ActivityOutcome
    let hintsUsed: Int
    let accuracy: Int

    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                MascotView(mood: .proud, size: .lg, lively: true).padding(.top, 24)
                VStack(spacing: 6) {
                    Text(accuracy == 100 ? appState.targetLanguage.perfect : appState.targetLanguage.wellDone)
                        .textStyle(.serifTitle).foregroundStyle(Color.ink)
                    Text("\(exercise.title) · \(exercise.difficulty.capitalized)")
                        .textStyle(.body).foregroundStyle(Color.inkMuted)
                }

                HStack(spacing: 10) {
                    stat(value: "\(accuracy)%", label: "First try", color: .aqua)
                    stat(value: "+\(outcome.xpAwarded)", label: "XP", color: .flame)
                    stat(value: "\(hintsUsed)", label: hintsUsed == 1 ? "Hint" : "Hints", color: .connPurple)
                }

                GainLine(outcome: outcome)

                if outcome.leveledUp {
                    Label("You reached Level \(outcome.level.name)!", systemImage: "sparkles")
                        .font(.jakarta(14, 800)).foregroundStyle(Color.flame)
                } else if outcome.xpAwarded == 0 {
                    Text("Already done today, so no extra XP. Your minutes still count.")
                        .textStyle(.body).foregroundStyle(Color.inkMuted)
                        .multilineTextAlignment(.center)
                }

                Button("Back to Today") { dismiss() }
                    .buttonStyle(.tactile(.primary, size: .large, fullWidth: true))
                    .padding(.top, 8)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
    }

    private func stat(value: String, label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.jakarta(22, 800)).foregroundStyle(color)
            Text(label.uppercased()).textStyle(.caption).foregroundStyle(Color.inkMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.hairline))
        .accessibilityElement(children: .combine)
    }
}
