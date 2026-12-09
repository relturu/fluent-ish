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
    /// false on Hard: the English opens as a pop-up to close (ExerciseRules.englishStaysOpen).
    var englishStaysOpen = true
    let hintRequest: Int
    /// Bumped when the final confetti closes: acts like the Finish button.
    let finishRequest: Int
    let onAnswer: (_ answer: ExerciseAnswer, _ isFinal: Bool) -> Void
    let onDone: (_ firstTry: Bool) -> Void

    @State private var wrong: Set<String> = []
    @State private var solved = false
    @State private var hinted = false
    @State private var misses = 0
    /// The English line was tapped open (starts hidden on every question).
    @State private var showEnglish = false

    private var options: [String] { item.choices ?? [item.answer] }

    var body: some View {
        ExerciseLayout(isLast: isLast, canContinue: solved, continueLabel: nil) {
            onDone(wrong.isEmpty && !hinted)
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("\(number) / \(total)").textStyle(.caption).foregroundStyle(Color.flameText)
                    Spacer()
                    AudioButton(text: ExerciseRules.filledSentence(item))
                }
                sentence
                    .font(.jakarta(24, 800))
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if item.promptEn != nil {
                    // Hidden until tapped. Easy/Medium: then it stays under the
                    // sentence for this question. Hard: it opens as a pop-up
                    // (englishPopup) that must be closed before answering.
                    // Free: not a hint, doesn't change the score.
                    if showEnglish && englishStaysOpen, let english = item.promptEn {
                        Text(english).font(.jakarta(13, 500)).foregroundStyle(Color.ink.opacity(0.6))
                            .transition(.opacity)
                    } else {
                        Button {
                            Haptics.tap()
                            withAnimation(.easeOut(duration: 0.2)) { showEnglish = true }
                        } label: {
                            Label("Tap to see English translation", systemImage: "character.bubble")
                                .font(.jakarta(13, 700))
                                .foregroundStyle(Color.ink.opacity(0.7))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .overlay(Capsule().strokeBorder(Color.hairline, lineWidth: 1.5))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(spacing: 10) {
                ForEach(options, id: \.self) { option in
                    OptionRow(text: option, state: state(of: option)) { choose(option) }
                }
            }
            .shake(misses)
        }
        .overlay {
            if showEnglish && !englishStaysOpen, let english = item.promptEn {
                englishPopup(english)
            }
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

    /// Hard only: the English over a dimmed screen. It covers the choices and
    /// the Next button, so it has to be closed before going on; a tap
    /// anywhere closes it.
    private func englishPopup(_ english: String) -> some View {
        Button {
            Haptics.tap()
            withAnimation(.easeOut(duration: 0.2)) { showEnglish = false }
        } label: {
            ZStack {
                Color.black.opacity(0.4).ignoresSafeArea()
                VStack(spacing: 14) {
                    Text("ENGLISH").textStyle(.caption).foregroundStyle(Color.inkMuted)
                    Text(english)
                        .font(.jakarta(18, 700)).foregroundStyle(Color.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Label("Tap to close", systemImage: "xmark")
                        .font(.jakarta(13, 700)).foregroundStyle(Color.inkMuted)
                }
                .padding(24)
                .frame(maxWidth: .infinity)
                .background(Color.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.hairline))
                .padding(.horizontal, 32)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .transition(.opacity)
        .accessibilityLabel("English: \(english)")
        .accessibilityHint("Tap to close")
        .accessibilityAddTraits(.isModal)
    }

    /// "Yo ______ café." with the blank (or the right answer) in orange.
    private var sentence: Text {
        let fill = Text(solved ? item.answer : "______")
            .foregroundStyle(Color.flameText)
            .underline(color: .flameText)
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
                case .correct: Image(systemName: "checkmark").foregroundStyle(Color.successText)
                case .wrong: Image(systemName: "xmark").foregroundStyle(Color.coralText)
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

    // Drag to rearrange (positions are in the answer box's coordinate space).
    private static let box = "sentenceBox"
    /// Each placed tile's resting frame, so we know which word is under the finger.
    @State private var slots: [Int: CGRect] = [:]
    @State private var dragged: Int?
    @State private var finger: CGPoint = .zero
    @State private var grab: CGSize = .zero
    @State private var lastTarget: Int?

    private var tiles: [String] { ExerciseRules.tiles(for: item) }
    private var pickedWords: [String] { picked.map { tiles[$0] } }

    var body: some View {
        ExerciseLayout(isLast: isLast, canContinue: solved || !picked.isEmpty,
                       continueLabel: solved ? nil : "Check") {
            if solved { onDone(!missed && !hinted) } else { check() }
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Translate · \(number) / \(total)").textStyle(.caption).foregroundStyle(Color.flameText)
                    Spacer()
                    AudioButton(text: item.answer)
                }
                Text("“\(item.prompt)”")
                    .font(.jakarta(24, 800)).foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Drop area: tap a placed word to send it back, or hold and drag it
            // to a new spot (the other words slide aside as you go).
            FlowLayout(spacing: 8) {
                if picked.isEmpty {
                    Text("Tap words below in order…")
                        .font(.jakarta(13, 700)).foregroundStyle(Color.inkMuted)
                }
                ForEach(picked, id: \.self) { index in
                    // The Button is only for the look (and VoiceOver); touches
                    // go to the tap and drag gestures below instead, because a
                    // Button swallows the press and a drag could never start.
                    Button(tiles[index]) { unpick(index) }
                        .buttonStyle(.tactile(solved ? .aqua : .primary, size: .small))
                        .disabled(solved)
                        .allowsHitTesting(false)
                        .scaleEffect(dragged == index ? 1.08 : 1)
                        .offset(dragOffset(for: index))
                        .zIndex(dragged == index ? 1 : 0)
                        // Measured after the offset, so this is the tile's slot
                        // in the layout, not where the finger has moved it.
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.box)) } action: {
                            slots[index] = $0
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { unpick(index) }
                        .gesture(reorderGesture(for: index), isEnabled: !solved)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 100, alignment: .leading)
            .coordinateSpace(.named(Self.box))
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
        guard !solved, dragged == nil else { return }
        Haptics.tap()
        withAnimation(.spring(duration: 0.25)) { picked.removeAll { $0 == index } }
    }

    // MARK: Drag to rearrange

    /// Hold briefly, then drag. The hold keeps a normal swipe free to scroll
    /// the page, and a quick tap still sends the word back.
    private func reorderGesture(for index: Int) -> some Gesture {
        LongPressGesture(minimumDuration: 0.2)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.box)))
            .onChanged { value in
                guard case .second(true, let drag?) = value, let slot = slots[index] else { return }
                if dragged == nil {
                    Haptics.tap()
                    // Where on the tile the finger grabbed it, so it doesn't jump.
                    grab = CGSize(width: drag.startLocation.x - slot.midX,
                                  height: drag.startLocation.y - slot.midY)
                    withAnimation(.spring(duration: 0.2)) { dragged = index }
                }
                finger = drag.location
                reorder(index, at: drag.location)
            }
            .onEnded { _ in
                withAnimation(.spring(duration: 0.25)) { dragged = nil }
                lastTarget = nil
            }
    }

    /// While dragging, the tile follows the finger; everything else sits in its slot.
    private func dragOffset(for index: Int) -> CGSize {
        guard dragged == index, let slot = slots[index] else { return .zero }
        return CGSize(width: finger.x - grab.width - slot.midX,
                      height: finger.y - grab.height - slot.midY)
    }

    /// Moves the dragged tile into the slot of the word under the finger, or
    /// to the end once the finger is past the last word.
    private func reorder(_ index: Int, at point: CGPoint) {
        let others = picked.filter { $0 != index }
        let target: Int?
        if let hit = others.first(where: { slots[$0]?.contains(point) == true }) {
            target = hit
        } else if let last = picked.last, last != index, let end = slots[last],
                  point.y > end.maxY || (point.y >= end.minY && point.x > end.maxX) {
            target = nil
        } else {
            lastTarget = nil
            return
        }
        // After a swap the finger can still be over the word it just passed
        // (words differ in width); without this they'd flicker back and forth.
        guard target != lastTarget || target == nil else { return }
        let moved = ExerciseRules.move(index, onto: target, in: picked)
        guard moved != picked else { return }
        lastTarget = target
        Haptics.tap()
        withAnimation(.spring(duration: 0.25)) { picked = moved }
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Links each tile to its half of a solved row, so it slides up into place.
    @Namespace private var tiles

    /// The English column, shuffled once.
    @State private var englishOrder: [Int] = []
    @State private var pickedSpanish: Int?
    @State private var pickedEnglish: Int?
    /// Matched pairs in the order they were matched; shown as rows on top.
    @State private var solved: [Int] = []
    /// True while a pair slides up, so no tile moves under a finger.
    @State private var isMoving = false
    /// Pairs that had a miss or were given by a hint: not first tries.
    @State private var notFirstTry: Set<Int> = []
    /// Pairs given by a hint: their rows stay neutral instead of green.
    @State private var hinted: Set<Int> = []
    @State private var misses = 0

    private var allMatched: Bool { solved.count == items.count }
    private var spanishLeft: [Int] { items.indices.filter { !solved.contains($0) } }
    private var englishLeft: [Int] { englishOrder.filter { !solved.contains($0) } }

    var body: some View {
        ExerciseLayout(isLast: true, canContinue: allMatched, continueLabel: nil) {
            onDone(items.indices.map { !notFirstTry.contains($0) })
        } content: {
            Text("Match each \(appState.targetLanguage.name) word with its meaning.")
                .font(.jakarta(14, 600)).foregroundStyle(Color.ink.opacity(0.7))

            VStack(spacing: 8) {
                ForEach(solved, id: \.self) { index in
                    SolvedPairRow(word: items[index].prompt, meaning: items[index].answer,
                                  isRight: !hinted.contains(index), index: index, namespace: tiles)
                }
            }

            HStack(alignment: .top, spacing: 10) {
                VStack(spacing: 8) {
                    ForEach(spanishLeft, id: \.self) { index in
                        MatchTile(text: items[index].prompt, isTargetLanguage: true,
                                  selected: pickedSpanish == index) {
                            Speech.speak(items[index].prompt, language: appState.targetLanguage.speechLocale)
                            pickedSpanish = index
                            check()
                        }
                        .matchedGeometryEffect(id: "es-\(index)", in: tiles)
                    }
                }
                VStack(spacing: 8) {
                    ForEach(englishLeft, id: \.self) { index in
                        MatchTile(text: items[index].answer, isTargetLanguage: false,
                                  selected: pickedEnglish == index) {
                            pickedEnglish = index
                            check()
                        }
                        .matchedGeometryEffect(id: "en-\(index)", in: tiles)
                    }
                }
            }
            .shake(misses)
            .allowsHitTesting(!isMoving)
        }
        .onAppear {
            if englishOrder.isEmpty { englishOrder = Array(items.indices).shuffled() }
        }
        .onChange(of: hintRequest) {
            guard !isMoving, let next = spanishLeft.first else { return }
            notFirstTry.insert(next)
            hinted.insert(next)
            pickedSpanish = nil
            pickedEnglish = nil
            solve(next)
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
            solve(spanish)
            onAnswer(.right, allMatched)
        } else {
            Haptics.error()
            notFirstTry.insert(spanish)
            misses += 1
            onAnswer(.wrong, false)
        }
    }

    /// Moves a pair to the bottom of the solved rows. The two tiles slide up
    /// into it and the tiles left close the gaps; taps wait until it lands.
    private func solve(_ index: Int) {
        // VoiceOver can't see the slide or the green, so say which pair it
        // was. Does nothing when VoiceOver is off.
        AccessibilityNotification.Announcement("\(items[index].prompt) matched with \(items[index].answer)").post()
        guard !reduceMotion else {
            solved.append(index)
            return
        }
        isMoving = true
        withAnimation(.spring(duration: 0.35, bounce: 0.15)) {
            solved.append(index)
        } completion: {
            isMoving = false
        }
    }
}

/// A matched pair: the word and its meaning side by side, in the same two
/// columns as the tiles so each one slides straight up into place. Green
/// when the player matched it; neutral when a hint gave it.
private struct SolvedPairRow: View {
    let word: String
    let meaning: String
    let isRight: Bool
    let index: Int
    let namespace: Namespace.ID

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            half(word, isTargetLanguage: true)
                .matchedGeometryEffect(id: "es-\(index)", in: namespace)
            half(meaning, isTargetLanguage: false)
                .matchedGeometryEffect(id: "en-\(index)", in: namespace)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue("matched")
    }

    private func half(_ text: String, isTargetLanguage: Bool) -> some View {
        Text(text)
            .font(.jakarta(isTargetLanguage ? 14 : 13, isTargetLanguage ? 800 : 700))
            .foregroundStyle(Color.ink)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(.horizontal, 12)
            // A light green fill keeps the ink text readable in light and dark.
            .background(isRight ? Color.success.opacity(0.25) : Color.raised,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                if isRight {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.successEdge, lineWidth: 1.5)
                }
            }
    }
}

/// A Definition Match card: orange when a Spanish card is picked, indigo
/// for English.
private struct MatchTile: View {
    let text: String
    let isTargetLanguage: Bool
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.jakarta(isTargetLanguage ? 14 : 13, isTargetLanguage ? 800 : 700))
                .foregroundStyle(selected ? (isTargetLanguage ? Color.white : Color.canvas) : Color.ink)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .padding(.horizontal, 12)
                .background(selected ? (isTargetLanguage ? Color.flameFill : Color.ink) : Color.card,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.hairline))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
