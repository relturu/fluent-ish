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
//  docs/screenshots/design/fill-blank-playing.png. plan.md overrides the
//  mockup: +10 XP per exercise (once a day), hints are free in V1, wrong
//  answers can be retried, accuracy counts first tries only.
//
//  The three item views (ExerciseItemViews.swift) report back with
//  `onDone(firstTry:)`; this view owns the header, progress and saving.
//
//  Once a day: the first finish saves each question's result with the
//  exercise (dailyLog.exerciseResults). Opening a finished exercise again
//  goes straight to those results instead of playing it again.
//

import SwiftUI

struct ExerciseView: View {
    let exercise: Exercise
    /// The word behind each item (built exercises only). Each item's
    /// first-try result updates that word in the user's word bank.
    var wordIds: [String] = []

    /// `finishedEarlier`: already done today, so open on the results.
    /// `savedResult` is nil for exercises finished before results were saved.
    init(exercise: Exercise, wordIds: [String] = [], finishedEarlier: Bool = false,
         savedResult: ExerciseResult? = nil) {
        self.exercise = exercise
        self.wordIds = wordIds
        _phase = State(initialValue: finishedEarlier ? .review(savedResult) : .playing)
    }

    @Environment(AppState.self) private var appState

    @State private var index = 0
    /// First-try result per item, in item order (a hinted item is false).
    @State private var results: [Bool] = []
    @State private var hintsUsed = 0
    /// Bumped by the header's "?" button; the item view reacts to it.
    @State private var hintRequest = 0
    @State private var showHowTo = false
    @State private var startedAt = Date()
    @State private var phase: Phase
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
        /// Just finished and saved.
        case done(ActivityOutcome, ExerciseResult)
        /// Finished earlier today: results only, no replay.
        case review(ExerciseResult?)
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
            case .done(let outcome, let result):
                ExerciseRecap(exercise: exercise, outcome: outcome, result: result)
            case .review(let result):
                ExerciseRecap(exercise: exercise, outcome: nil, result: result)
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
        // Not over the results of an exercise that's already done.
        .howToPlayOnFirstVisit(exercise.type, skip: !isPlaying) { showHowTo = true }
        .celebrations(celebrations) {
            if isPlaying { finishRequest += 1 }
        }
    }

    /// Turns each answer into a celebration. Wrong resets the streak; a hint
    /// is neutral. The final answer (right or hinted) is the finish.
    /// Definition Match has no mid-game pop-ups: just the chime, and the
    /// matched pair turning green at the top (plan.md, "Definition Match
    /// feedback").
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
        } else if answer == .right && isMatch {
            CelebrationSounds.play(.correct)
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
                              isLast: isLastScreen,
                              englishStaysOpen: ExerciseRules.englishStaysOpen(difficulty: exercise.difficulty),
                              hintRequest: hintRequest, finishRequest: finishRequest,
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
        let result = ExerciseRules.result(items: exercise.items, firstTries: results, hintsUsed: hintsUsed)
        Task {
            do {
                let outcome = try await appState.record(.exercise(id: id, result: result),
                                                        minutes: minutes, words: words)
                // The celebration already played on the final answer; the
                // recap shows the XP.
                Haptics.success()
                phase = .done(outcome, result)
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
             [.init(text: "Read the sentence. Tap to see the English if you need it.", icon: "text.alignleft"),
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
              .init(text: "Matched pairs move to the top.", icon: "checkmark.circle"),
              .init(text: "Stuck? Use \"?\" to match the next pair (free).", icon: "questionmark.circle"),
              .init(text: "Match every pair to finish!", icon: "trophy")])
        }
    }
}

// MARK: - Recap

/// The end-of-exercise summary: stats, then every question with a ✓ (right
/// first try) or ✗ (missed or hinted). Shown right after finishing
/// (`outcome` set) and when a finished exercise is opened again (`outcome`
/// nil). `result` is nil only for exercises finished before results were saved.
struct ExerciseRecap: View {
    let exercise: Exercise
    let outcome: ActivityOutcome?
    let result: ExerciseResult?

    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    private var accuracy: Int? {
        result.map { ExerciseRules.accuracyPercent(firstTry: $0.firstTryCount, total: $0.items.count) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                MascotView(mood: .proud, size: .lg, lively: true).padding(.top, 24)
                VStack(spacing: 6) {
                    Text(accuracy == 100 ? appState.targetLanguage.perfect : appState.targetLanguage.wellDone)
                        .textStyle(.serifTitle).foregroundStyle(Color.ink)
                    if outcome == nil {
                        Text("You finished this one today. Here's how it went.")
                            .textStyle(.body).foregroundStyle(Color.inkMuted)
                            .multilineTextAlignment(.center)
                    }
                }

                HStack(spacing: 10) {
                    if let accuracy {
                        stat(value: "\(accuracy)%", label: "First try", color: .aquaText)
                    }
                    // Reopened: the first finish is the one that earned XP.
                    stat(value: "+\(outcome?.xpAwarded ?? ProgressRules.exerciseXP)", label: "XP", color: .flameText)
                    if let hints = result?.hintsUsed {
                        stat(value: "\(hints)", label: hints == 1 ? "Hint" : "Hints", color: .purpleText)
                    }
                }

                if let outcome {
                    GainLine(outcome: outcome, showXP: false)   // the XP box above already shows it

                    if outcome.leveledUp {
                        Label("You reached Level \(outcome.level.name)!", systemImage: "sparkles")
                            .font(.jakarta(14, 800)).foregroundStyle(Color.flameText)
                    } else if outcome.xpAwarded == 0 {
                        Text("Already done today, so no extra XP. Your minutes still count.")
                            .textStyle(.body).foregroundStyle(Color.inkMuted)
                            .multilineTextAlignment(.center)
                    }
                }

                if let result, !result.items.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("YOUR ANSWERS").textStyle(.caption).foregroundStyle(Color.inkMuted)
                        ForEach(result.items.indices, id: \.self) { index in
                            ExerciseResultRow(type: exercise.type, item: result.items[index])
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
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

/// One question on the recap, with the right answer:
/// - Fill in the Blank: the sentence with the answer in orange, English under it
/// - Sentence Builder: the English prompt, then the sentence to build
/// - Definition Match: word — meaning
private struct ExerciseResultRow: View {
    let type: String
    let item: ExerciseItemResult

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.firstTry ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.system(size: 20))
                .foregroundStyle(item.firstTry ? Color.successText : Color.coralText)
                .accessibilityLabel(item.firstTry ? "Right first try" : "Missed or hinted")

            VStack(alignment: .leading, spacing: 4) {
                switch type {
                case "fillBlank":
                    filledSentence.font(.jakarta(15, 700)).foregroundStyle(Color.ink)
                    if let english = item.promptEn {
                        Text(english).font(.jakarta(13, 500)).foregroundStyle(Color.ink.opacity(0.6))
                    }
                case "sentenceBuilder":
                    Text("“\(item.prompt)”").font(.jakarta(13, 500)).foregroundStyle(Color.ink.opacity(0.6))
                    Text(item.answer).font(.jakarta(15, 700)).foregroundStyle(Color.ink)
                default:
                    Text("\(Text(item.prompt).foregroundStyle(Color.flameText))  —  \(item.answer)")
                        .font(.jakarta(15, 700)).foregroundStyle(Color.ink)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)

            AudioButton(text: type == "fillBlank"
                        ? ExerciseRules.filledSentence(ExerciseItem(prompt: item.prompt, answer: item.answer))
                        : type == "sentenceBuilder" ? item.answer : item.prompt)
        }
        .padding(14)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.hairline))
    }

    /// "Yo bebo café." with the answer in orange where the blank was.
    private var filledSentence: Text {
        guard let parts = ExerciseRules.blankParts(item.prompt) else { return Text(item.prompt) }
        return Text("\(parts.before)\(Text(item.answer).foregroundStyle(Color.flameText))\(parts.after)")
    }
}
