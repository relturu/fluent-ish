//
//  ExerciseItemViews.swift
//  FluentIsh
//
//  The three exercise boards. Each one checks its own answers, shakes on a
//  miss, applies a hint when `hintRequest` changes, and calls `onDone`
//  when the player moves on. A hinted item never counts as a first try.
//
//  Each board also reports every answer through `onAnswer` as soon as it
//  happens (right, wrong, or solved with a hint), with `isFinal` true for
//  the answer that completes the whole exercise. ExerciseView turns these
//  into celebrations (docs/plan.md "Celebrations").
//
//  Prototype: GamesAndExercises.tsx, Fill in the Blank 1107–1254,
//  Sentence Builder 1255–1388, Definition Match 1389–1553.
//

import SwiftUI

/// One answer on an exercise board, for celebrations.
enum ExerciseAnswer {
    case right
    case wrong
    /// Solved by a hint (or right after a hint): no praise, streak kept.
    case hinted
}

// MARK: - Fill in the Blank

struct FillBlankItemView: View {
    let item: ExerciseItem
    let number: Int
    let total: Int
    let isLast: Bool
    let hintRequest: Int
    /// Bumped when the final confetti closes: acts like the Finish button.
    let finishRequest: Int
    let onAnswer: (_ answer: ExerciseAnswer, _ isFinal: Bool) -> Void
    let onDone: (_ firstTry: Bool) -> Void

    @State private var wrong: Set<String> = []
    @State private var solved = false
    @State private var hinted = false
    @State private var misses = 0

    private var options: [String] { item.choices ?? [item.answer] }

    var body: some View {
        ExerciseLayout(isLast: isLast, canContinue: solved, continueLabel: nil) {
            onDone(wrong.isEmpty && !hinted)
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("\(number) / \(total)").textStyle(.caption).foregroundStyle(Color.flame)
                    Spacer()
                    AudioButton(text: ExerciseRules.filledSentence(item))
                }
                sentence
                    .font(.jakarta(24, 800))
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let english = item.promptEn {
                    Text(english).font(.jakarta(13, 500)).foregroundStyle(Color.ink.opacity(0.6))
                }
            }

            VStack(spacing: 10) {
                ForEach(options, id: \.self) { option in
                    OptionRow(text: option, state: state(of: option)) { choose(option) }
                }
            }
            .shake(misses)
        }
        .onChange(of: hintRequest) {
            guard !solved else { return }
            hinted = true
            solved = true
            onAnswer(.hinted, isLast)
        }
        .onChange(of: finishRequest) {
            if solved { onDone(wrong.isEmpty && !hinted) }
        }
    }

    /// "Yo ______ café." with the blank (or the right answer) in orange.
    private var sentence: Text {
        let fill = Text(solved ? item.answer : "______")
            .foregroundStyle(Color.flame)
            .underline(color: .flame)
        guard let parts = ExerciseRules.blankParts(item.prompt) else { return Text(item.prompt) }
        return Text("\(parts.before)\(fill)\(parts.after)")
    }

    private func state(of option: String) -> OptionRow.State {
        if solved && option == item.answer { return .correct }
        if wrong.contains(option) { return .wrong }
        return solved ? .disabled : .idle
    }

    private func choose(_ option: String) {
        guard !solved, !wrong.contains(option) else { return }
        if option == item.answer {
            Haptics.success()
            withAnimation(.spring(duration: 0.25)) { solved = true }
            onAnswer(.right, isLast)
        } else {
            Haptics.error()
            wrong.insert(option)
            misses += 1
            onAnswer(.wrong, false)
        }
    }
}

/// One answer row: white, then indigo with a green ✓ when right, faded
/// with a red × when wrong.
struct OptionRow: View {
    enum State { case idle, correct, wrong, disabled }

    let text: String
    let state: State
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(text).font(.jakarta(15, 700))
                Spacer()
                switch state {
                case .correct: Image(systemName: "checkmark").foregroundStyle(Color.success)
                case .wrong: Image(systemName: "xmark").foregroundStyle(Color.coral)
                default: EmptyView()
                }
            }
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(state == .correct ? Color.canvas : Color.ink)
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .background(state == .correct ? Color.ink : Color.card,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(state == .wrong ? Color.coral.opacity(0.6) : Color.hairline, lineWidth: 1.5)
            }
            .opacity(state == .wrong || state == .disabled ? 0.55 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(state == .correct ? "correct" : state == .wrong ? "wrong" : "")
    }
}

// MARK: - Sentence Builder

struct SentenceBuilderItemView: View {
    let item: ExerciseItem
    let number: Int
    let total: Int
    let isLast: Bool
    let hintRequest: Int
    /// Bumped when the final confetti closes: acts like the Finish button.
    let finishRequest: Int
    let onAnswer: (_ answer: ExerciseAnswer, _ isFinal: Bool) -> Void
    let onDone: (_ firstTry: Bool) -> Void

    /// Indices into `tiles`, in the order placed (a word can be on two tiles).
    @State private var picked: [Int] = []
    @State private var solved = false
    @State private var missed = false
    @State private var hinted = false
    @State private var misses = 0

    private var tiles: [String] { ExerciseRules.tiles(for: item) }
    private var pickedWords: [String] { picked.map { tiles[$0] } }

    var body: some View {
        ExerciseLayout(isLast: isLast, canContinue: solved || !picked.isEmpty,
                       continueLabel: solved ? nil : "Check") {
            if solved { onDone(!missed && !hinted) } else { check() }
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Translate · \(number) / \(total)").textStyle(.caption).foregroundStyle(Color.flame)
                    Spacer()
                    AudioButton(text: item.answer)
                }
                Text("“\(item.prompt)”")
                    .font(.jakarta(24, 800)).foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Drop area: tap a placed word to send it back.
            FlowLayout(spacing: 8) {
                if picked.isEmpty {
                    Text("Tap words below in order…")
                        .font(.jakarta(13, 700)).foregroundStyle(Color.ink.opacity(0.4))
                }
                ForEach(picked, id: \.self) { index in
                    Button(tiles[index]) { unpick(index) }
                        .buttonStyle(.tactile(solved ? .aqua : .primary, size: .small))
                        .disabled(solved)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 100, alignment: .leading)
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(solved ? Color.success : Color.ink.opacity(0.25),
                                  style: StrokeStyle(lineWidth: 2, dash: solved ? [] : [7, 5]))
            }
            .shake(misses)

            // Word bank: used tiles stay as faint placeholders so nothing jumps.
            FlowLayout(spacing: 8) {
                ForEach(tiles.indices, id: \.self) { index in
                    let used = picked.contains(index)
                    Button(tiles[index]) { pick(index) }
                        .buttonStyle(.tactile(.outline, size: .small))
                        .opacity(used ? 0.25 : 1)
                        .disabled(used || solved)
                }
            }
        }
        .onChange(of: hintRequest) {
            guard !solved else { return }
            hinted = true
            withAnimation(.spring(duration: 0.25)) {
                picked = ExerciseRules.hintPlacement(picked: picked, tiles: tiles, answer: item.answer)
            }
            if ExerciseRules.isCorrectSentence(picked: pickedWords, answer: item.answer) {
                solved = true
                onAnswer(.hinted, isLast)
            }
        }
        .onChange(of: finishRequest) {
            if solved { onDone(!missed && !hinted) }
        }
    }

    private func pick(_ index: Int) {
        Haptics.tap()
        withAnimation(.spring(duration: 0.25)) { picked.append(index) }
    }

    private func unpick(_ index: Int) {
        Haptics.tap()
        withAnimation(.spring(duration: 0.25)) { picked.removeAll { $0 == index } }
    }

    private func check() {
        if ExerciseRules.isCorrectSentence(picked: pickedWords, answer: item.answer) {
            Haptics.success()
            withAnimation(.spring(duration: 0.25)) { solved = true }
            // Finished by hand after a hint placed some words: still neutral.
            onAnswer(hinted ? .hinted : .right, isLast)
        } else {
            Haptics.error()
            missed = true
            misses += 1
            onAnswer(.wrong, false)
        }
    }
}

// MARK: - Definition Match

struct DefinitionMatchView: View {
    let items: [ExerciseItem]
    let hintRequest: Int
    /// Bumped when the final confetti closes: acts like the Finish button.
    let finishRequest: Int
    let onAnswer: (_ answer: ExerciseAnswer, _ isFinal: Bool) -> Void
    /// First-try result for each pair, in item order.
    let onDone: (_ firstTries: [Bool]) -> Void

    @Environment(AppState.self) private var appState

    /// The English column, shuffled once.
    @State private var englishOrder: [Int] = []
    @State private var pickedSpanish: Int?
    @State private var pickedEnglish: Int?
    @State private var matched: Set<Int> = []
    /// Pairs that had a miss or were given by a hint: not first tries.
    @State private var notFirstTry: Set<Int> = []
    @State private var misses = 0

    private var allMatched: Bool { matched.count == items.count }

    var body: some View {
        ExerciseLayout(isLast: true, canContinue: allMatched, continueLabel: nil) {
            onDone(items.indices.map { !notFirstTry.contains($0) })
        } content: {
            Text("Match each \(appState.targetLanguage.name) word with its meaning.")
                .font(.jakarta(14, 600)).foregroundStyle(Color.ink.opacity(0.7))

            HStack(alignment: .top, spacing: 10) {
                VStack(spacing: 8) {
                    ForEach(items.indices, id: \.self) { index in
                        MatchTile(text: items[index].prompt, isTargetLanguage: true,
                                  selected: pickedSpanish == index, matched: matched.contains(index)) {
                            Speech.speak(items[index].prompt, language: appState.targetLanguage.speechLocale)
                            pickedSpanish = index
                            check()
                        }
                    }
                }
                VStack(spacing: 8) {
                    ForEach(englishOrder, id: \.self) { index in
                        MatchTile(text: items[index].answer, isTargetLanguage: false,
                                  selected: pickedEnglish == index, matched: matched.contains(index)) {
                            pickedEnglish = index
                            check()
                        }
                    }
                }
            }
            .shake(misses)
        }
        .onAppear {
            if englishOrder.isEmpty { englishOrder = Array(items.indices).shuffled() }
        }
        .onChange(of: hintRequest) {
            guard let next = items.indices.first(where: { !matched.contains($0) }) else { return }
            notFirstTry.insert(next)
            pickedSpanish = nil
            pickedEnglish = nil
            withAnimation(.easeOut(duration: 0.25)) { _ = matched.insert(next) }
            onAnswer(.hinted, allMatched)
        }
        .onChange(of: finishRequest) {
            if allMatched { onDone(items.indices.map { !notFirstTry.contains($0) }) }
        }
    }

    private func check() {
        guard let spanish = pickedSpanish, let english = pickedEnglish else {
            Haptics.tap()
            return
        }
        pickedSpanish = nil
        pickedEnglish = nil
        if spanish == english {
            Haptics.success()
            withAnimation(.easeOut(duration: 0.25)) { _ = matched.insert(spanish) }
            onAnswer(.right, allMatched)
        } else {
            Haptics.error()
            notFirstTry.insert(spanish)
            misses += 1
            onAnswer(.wrong, false)
        }
    }
}

/// A Definition Match card: orange when a Spanish card is picked, indigo
/// for English, faded once matched.
private struct MatchTile: View {
    let text: String
    let isTargetLanguage: Bool
    let selected: Bool
    let matched: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.jakarta(isTargetLanguage ? 14 : 13, isTargetLanguage ? 800 : 700))
                .foregroundStyle(selected ? (isTargetLanguage ? Color.white : Color.canvas) : Color.ink)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .padding(.horizontal, 12)
                .background(selected ? (isTargetLanguage ? Color.flame : Color.ink) : Color.card,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.hairline))
                .opacity(matched ? 0.25 : 1)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(matched)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityValue(matched ? "matched" : "")
    }
}

// MARK: - Shared layout

/// Scrolling content with the big button pinned to the bottom.
private struct ExerciseLayout<Content: View>: View {
    let isLast: Bool
    let canContinue: Bool
    /// nil means "Next", or "Finish" on the last screen.
    let continueLabel: String?
    let onContinue: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) { content }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 24)
            }
            .scrollBounceBehavior(.basedOnSize)

            Button(continueLabel ?? (isLast ? "Finish" : "Next"), action: onContinue)
                .buttonStyle(.tactile(.primary, size: .large, fullWidth: true))
                .disabled(!canContinue)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
        }
    }
}
