//
//  VocabLessonView.swift
//  FluentIsh
//
//  Daily Spanish vocabulary cards and their session review.
//

import SwiftUI

struct VocabLessonView: View {
    private enum Mode: Equatable {
        case cards
        case list
    }

    private enum Phase {
        case studying
        case saving
        case failed(String, retryable: Bool)
        case review(ActivityOutcome)
    }

    let words: [TodayModel.DeckWord]
    let lessonTitle: String

    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var mode = Mode.cards
    @State private var index = 0
    @State private var startedAt = Date()
    @State private var phase = Phase.studying
    @State private var showLevelUp = false

    private var currentWord: TodayModel.DeckWord? {
        words.indices.contains(index) ? words[index] : nil
    }

    var body: some View {
        Group {
            switch phase {
            case .studying:
                studying
            case .saving:
                ProgressView("Saving lesson…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed(let message, let retryable):
                failed(message, retryable: retryable)
            case .review(let outcome):
                VocabSessionReviewView(
                    words: words,
                    lessonTitle: lessonTitle,
                    outcome: outcome,
                    onBack: { dismiss() }
                )
            }
        }
        .background(Color.canvas)
        .safeAreaInset(edge: .top, spacing: 0) {
            GameHeaderBar(
                title: isReviewing ? "Session Review" : "Daily Vocab Lesson",
                subtitle: isReviewing ? lessonTitle : "Words & Definitions"
            ) {
                if !isReviewing {
                    modePicker
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showLevelUp) {
            if case .review(let outcome) = phase {
                VocabLevelUpSheet(outcome: outcome)
            }
        }
        .onAppear {
            guard words.isEmpty else { return }
            phase = .failed("Today's vocabulary isn't available yet. Go back and try loading the lesson again.",
                            retryable: false)
        }
    }

    private var isReviewing: Bool {
        if case .review = phase { true } else { false }
    }

    private var studying: some View {
        VStack(spacing: 0) {
            if words.isEmpty {
                failed("Today's vocabulary isn't available yet. Go back and try loading the lesson again.")
            } else {
                lessonProgress
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 12)

                if mode == .cards {
                    cardPager
                } else {
                    ScrollView {
                        VStack(spacing: 14) {
                            ForEach(Array(words.enumerated()), id: \.element.id) { _, deckWord in
                                VocabWordCard(deckWord: deckWord)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }

                lessonControls
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// One flip card per word, swiped sideways a page at a time. `index` stays
    /// the single source of truth: swiping writes it through `pageID`, and the
    /// Prev/Next buttons change it and the pager follows.
    private var cardPager: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(words) { deckWord in
                    VocabFlipCard(deckWord: deckWord, isCurrent: deckWord.id == currentWord?.id)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                        .containerRelativeFrame(.horizontal)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: pageID)
        .scrollIndicators(.hidden)
        .frame(maxHeight: .infinity)
    }

    private var pageID: Binding<String?> {
        Binding(
            get: { currentWord?.id },
            set: { id in
                if let newIndex = words.firstIndex(where: { $0.id == id }) { index = newIndex }
            }
        )
    }

    private var lessonProgress: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(mode == .cards ? "Word \(index + 1) of \(words.count)" : "\(words.count) words")
                    .font(.jakarta(13, 700))
                    .foregroundStyle(Color.inkMuted)
                Spacer()
                if mode == .cards, let currentWord {
                    Text(currentWord.isReview ? "Review" : "New")
                        .font(.jakarta(13, 800))
                        .foregroundStyle(currentWord.isReview ? Color.aquaText : Color.flameText)
                } else {
                    Text("\(reviewCount) review · \(words.count - reviewCount) new")
                        .font(.jakarta(12, 700))
                        .foregroundStyle(Color.inkMuted)
                }
            }
            HStack(spacing: 3) {
                ForEach(Array(words.enumerated()), id: \.element.id) { wordIndex, word in
                    Capsule()
                        .fill(mode == .list || wordIndex <= index ? Color.flameFill : Color.segmentTrack)
                        .frame(height: 7)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(mode == .cards ? "Word \(index + 1) of \(words.count)" : "All \(words.count) words")
        }
    }

    private var reviewCount: Int { words.filter(\.isReview).count }

    private var lessonControls: some View {
        HStack(spacing: 12) {
            if mode == .cards {
                Button {
                    Haptics.tap()
                    withAnimation(.snappy) { index = max(0, index - 1) }
                } label: {
                    Label("Prev", systemImage: "chevron.left")
                }
                .buttonStyle(.tactile(.outline))
                .disabled(index == 0)

                Button {
                    Haptics.tap()
                    if index == words.count - 1 {
                        completeLesson()
                    } else {
                        withAnimation(.snappy) { index += 1 }
                    }
                } label: {
                    Label(index == words.count - 1 ? "Finish Lesson" : "Next Word",
                          systemImage: index == words.count - 1 ? "checkmark" : "chevron.right")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.tactile(.primary, fullWidth: true))
            } else {
                Button {
                    Haptics.tap()
                    completeLesson()
                } label: {
                    Label("Complete Lesson", systemImage: "checkmark")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.tactile(.primary, fullWidth: true))
            }
        }
        .disabled(isSaving)
    }

    private var isSaving: Bool {
        if case .saving = phase { true } else { false }
    }

    private var modePicker: some View {
        HStack(spacing: 2) {
            modeButton(.cards, title: "Cards", symbol: "square.stack")
            modeButton(.list, title: "List", symbol: "list.bullet")
        }
        .padding(3)
        .background(Color.segmentTrack, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityLabel("Lesson view mode")
    }

    private func modeButton(_ selection: Mode, title: String, symbol: String) -> some View {
        let selected = mode == selection
        return Button {
            Haptics.tap()
            withAnimation(.easeInOut(duration: 0.18)) { mode = selection }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(selected ? Color.white : Color.inkMuted)
                .frame(width: 34, height: 34)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.flameFill)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) view")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func failed(_ message: String, retryable: Bool = false) -> some View {
        VStack(spacing: 16) {
            MascotView(mood: .thinking, size: .md)
            Text(message)
                .textStyle(.body)
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
            if retryable {
                Button("Try Again", action: completeLesson)
                    .buttonStyle(.tactile(.primary, fullWidth: true))
            }
            Button("Back to Today") { dismiss() }
                .buttonStyle(.tactile(retryable ? .outline : .primary, fullWidth: true))
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func completeLesson() {
        guard !isSaving else { return }
        guard let uid = appState.uid, words.allSatisfy({ $0.word.id != nil }) else {
            phase = .failed("This lesson is missing a word ID or signed-in user, so it can't be saved.",
                            retryable: false)
            return
        }

        phase = .saving
        let answers = words.compactMap { deckWord in
            deckWord.word.id.map { VocabAnswer(wordId: $0, correct: true) }
        }
        let minutes = ExerciseRules.minutes(from: startedAt, to: Date())
        Task {
            do {
                let outcome = try await appState.service.completeVocabLesson(
                    answers,
                    minutes: minutes,
                    uid: uid,
                    language: appState.language,
                    today: appState.today
                )
                Haptics.success()
                phase = .review(outcome)
                // The review opens with confetti; the level-up sheet waits
                // for it to finish so the two don't compete.
                if outcome.leveledUp {
                    try? await Task.sleep(for: .seconds(Celebrations.finishSeconds + 0.1))
                    showLevelUp = true
                }
            } catch {
                Haptics.error()
                phase = .failed("Couldn't save today's lesson: \(error.localizedDescription)",
                                retryable: true)
            }
        }
    }
}

/// Cards mode: the term on the front, tap to flip to the definition and
/// example. Flipping is optional, so you can swipe past without it.
private struct VocabFlipCard: View {
    let deckWord: TodayModel.DeckWord
    /// Only the card on screen keeps its flipped and hint state; the others reset.
    let isCurrent: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flipped = false
    @State private var showSymbol = false

    private var word: Word { deckWord.word }

    /// The picture hint, if the word has one and this OS knows the symbol
    /// (an unknown name would draw nothing, so the button stays hidden).
    private var symbol: String? {
        guard let name = word.symbol, UIImage(systemName: name) != nil else { return nil }
        return name
    }

    var body: some View {
        Group {
            if reduceMotion {
                // No spinning: the two faces cross-fade instead.
                ZStack {
                    if flipped { back.transition(.opacity) } else { front.transition(.opacity) }
                }
                .animation(.easeInOut(duration: 0.2), value: flipped)
            } else {
                FlipContainer(angle: flipped ? 180 : 0) { front } back: { back }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: 520)
        .contentShape(Rectangle())
        .onTapGesture(perform: flip)
        .accessibilityAction(named: flipped ? "Show word" : "Show definition", flip)
        .onChange(of: isCurrent) { _, current in
            if !current {
                flipped = false
                showSymbol = false
            }
        }
        // The picture hint goes back to the word by itself after a moment.
        .task(id: showSymbol) {
            guard showSymbol else { return }
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.25)) { showSymbol = false }
        }
    }

    private func flip() {
        Haptics.tap()
        showSymbol = false
        if reduceMotion {
            flipped.toggle()
        } else {
            withAnimation(.spring(duration: 0.55, bounce: 0.2)) { flipped.toggle() }
        }
    }

    // MARK: Front

    private var front: some View {
        face {
            VStack(spacing: 0) {
                HStack(spacing: 7) {
                    Text(word.category.uppercased())
                        .font(.jakarta(11, 800))
                        .tracking(0.35)
                        .foregroundStyle(Color.inkMuted)
                    Text(deckWord.isReview ? "REVIEW" : "NEW")
                        .font(.jakarta(9, 800))
                        .foregroundStyle(deckWord.isReview ? Color.chipReviewText : Color.chipNewText)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(deckWord.isReview ? Color.chipReviewBg : Color.chipNewBg,
                                    in: Capsule())
                    Spacer(minLength: 0)
                    if symbol != nil { hintButton }
                    AudioButton(text: word.term)
                }

                Spacer(minLength: 12)

                ZStack {
                    if showSymbol, let symbol {
                        Image(systemName: symbol)
                            .font(.system(size: 96, weight: .semibold))
                            .foregroundStyle(Color.flameText)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                            .accessibilityHidden(true)
                    } else {
                        Text(word.term)
                            .font(.jakarta(34, 800))
                            .tracking(-0.8)
                            .foregroundStyle(Color.flameText)
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.6)
                            .transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 110)

                HStack(spacing: 8) {
                    if let phonetic = word.phonetic {
                        Text(phonetic)
                            .font(.jakarta(14, 500))
                            .foregroundStyle(Color.inkMuted)
                    }
                    Text(word.partOfSpeech.capitalized)
                        .font(.jakarta(10, 800))
                        .foregroundStyle(Color.ink)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.segmentTrack, in: Capsule())
                }
                .padding(.top, 6)

                Spacer(minLength: 12)

                Label("Tap to flip", systemImage: "arrow.triangle.2.circlepath")
                    .font(.jakarta(12, 700))
                    .foregroundStyle(Color.inkMuted)
            }
        }
    }

    /// Swaps the word for its picture for a couple of seconds. Hidden from
    /// VoiceOver: the picture adds nothing for someone who can't see it.
    private var hintButton: some View {
        Button {
            Haptics.tap()
            withAnimation(.easeInOut(duration: 0.25)) { showSymbol.toggle() }
        } label: {
            Image(systemName: showSymbol ? "textformat" : "photo")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.aquaText)
                .frame(width: 32, height: 32)
                .background(Color.aqua.opacity(0.15),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHidden(true)
    }

    // MARK: Back

    private var back: some View {
        face {
            VStack(spacing: 10) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 10) {
                            Text(word.term)
                                .font(.jakarta(20, 800))
                                .foregroundStyle(Color.flameText)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(word.partOfSpeech.capitalized)
                                .font(.jakarta(10, 800))
                                .foregroundStyle(Color.ink)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Color.segmentTrack, in: Capsule())
                            Spacer(minLength: 0)
                            AudioButton(text: word.term)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Label("DEFINITION", systemImage: "book.closed")
                                .font(.jakarta(12, 800))
                                .foregroundStyle(Color.chipReviewText)
                            Text(word.definitionEn)
                                .font(.jakarta(18, 800))
                                .foregroundStyle(Color.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(Color(light: 0xFFF8EC, dark: 0x17143A),
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Color.aqua.opacity(0.18))
                        }

                        HStack(alignment: .top, spacing: 10) {
                            VStack(alignment: .leading, spacing: 7) {
                                Text(word.example ?? "Example not available.")
                                    .font(.jakarta(15, 600).italic())
                                    .foregroundStyle(Color.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(word.exampleEn ?? "Translation not available.")
                                    .font(.jakarta(13, 500))
                                    .foregroundStyle(Color.inkMuted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                            if let example = word.example {
                                AudioButton(text: example)
                            }
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)

                Label("Tap to flip back", systemImage: "arrow.triangle.2.circlepath")
                    .font(.jakarta(12, 700))
                    .foregroundStyle(Color.inkMuted)
            }
        }
    }

    /// The card chrome, shared by both faces so each rotates with its own border.
    private func face<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.hairline)
            }
            .shadow(color: Color.indigo.opacity(0.05), radius: 3, y: 2)
    }
}

/// Spins between two faces around the vertical axis. It's `Animatable` so the
/// angle is interpolated each frame, which lets the face swap happen exactly
/// at 90°, when the card is edge-on. The back is pre-turned by 180° so its
/// text doesn't come out mirrored.
private struct FlipContainer<Front: View, Back: View>: View, Animatable {
    var angle: Double
    let front: Front
    let back: Back

    init(angle: Double, @ViewBuilder front: () -> Front, @ViewBuilder back: () -> Back) {
        self.angle = angle
        self.front = front()
        self.back = back()
    }

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        ZStack {
            if angle < 90 {
                front
            } else {
                back.rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
            }
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
    }
}

private struct VocabWordCard: View {
    let deckWord: TodayModel.DeckWord
    private var word: Word { deckWord.word }

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 7) {
                        Text(word.category.uppercased())
                            .font(.jakarta(11, 800))
                            .tracking(0.35)
                            .foregroundStyle(Color.inkMuted)
                        Text(deckWord.isReview ? "REVIEW" : "NEW")
                            .font(.jakarta(9, 800))
                            .foregroundStyle(deckWord.isReview ? Color.chipReviewText : Color.chipNewText)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(deckWord.isReview ? Color.chipReviewBg : Color.chipNewBg,
                                        in: Capsule())
                    }
                    Text(word.term)
                        .font(.jakarta(27, 800))
                        .tracking(-0.7)
                        .foregroundStyle(Color.flameText)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        if let phonetic = word.phonetic {
                            Text(phonetic)
                                .font(.jakarta(14, 500))
                                .foregroundStyle(Color.inkMuted)
                        } else {
                            Text("IPA transcription unavailable")
                                .font(.jakarta(12, 600))
                                .foregroundStyle(Color.coralText)
                        }
                        Text(word.partOfSpeech.capitalized)
                            .font(.jakarta(10, 800))
                            .foregroundStyle(Color.ink)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.segmentTrack, in: Capsule())
                    }
                }
                Spacer(minLength: 0)
                AudioButton(text: word.term)
            }

            VStack(alignment: .leading, spacing: 8) {
                Label("DEFINITION", systemImage: "book.closed")
                    .font(.jakarta(12, 800))
                    .foregroundStyle(Color.chipReviewText)
                Text(word.definitionEn)
                    .font(.jakarta(16, 800))
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color(light: 0xFFF8EC, dark: 0x17143A),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.aqua.opacity(0.18))
            }

            Rectangle().fill(Color.hairline).frame(height: 1)

            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 7) {
                    Text(word.example ?? "Example not available.")
                        .font(.jakarta(15, 600).italic())
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(word.exampleEn ?? "Translation not available.")
                        .font(.jakarta(13, 500))
                        .foregroundStyle(Color.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if let example = word.example {
                    AudioButton(text: example)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.hairline)
        }
        .shadow(color: Color.indigo.opacity(0.05), radius: 3, y: 2)
    }
}

private struct VocabSessionReviewView: View {
    let words: [TodayModel.DeckWord]
    let lessonTitle: String
    let outcome: ActivityOutcome
    let onBack: () -> Void

    @Environment(AppState.self) private var appState
    /// Confetti, dancing Toto and the spoken praise when the review opens.
    @State private var celebrations = Celebrations()

    /// "¡Lo lograste!" in the learning language (the same as a finished game).
    private var praise: Praise { Celebration.finish(perfect: false).praise(in: appState.targetLanguage) }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                MascotView(mood: .proud, size: .lg, lively: true)
                    .padding(.top, 24)

                VStack(spacing: 5) {
                    Text(praise.text)
                        .textStyle(.serifTitle)
                        .foregroundStyle(Color.ink)
                    Text("Daily Vocab Lesson · \(lessonTitle)")
                        .textStyle(.body)
                        .foregroundStyle(Color.inkMuted)
                        .multilineTextAlignment(.center)
                }

                stat(value: outcome.xpAwarded > 0 ? "+\(outcome.xpAwarded)" : "+0",
                     label: "XP Earned", color: .flameText)

                VStack(alignment: .leading, spacing: 10) {
                    Text("WORDS PRACTICED")
                        .textStyle(.caption)
                        .foregroundStyle(Color.inkMuted)
                    ForEach(words) { deckWord in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(deckWord.word.term)
                                .font(.jakarta(14, 800))
                                .foregroundStyle(Color.ink)
                            Spacer(minLength: 8)
                            Text(deckWord.word.definitionEn)
                                .font(.jakarta(12, 500))
                                .foregroundStyle(Color.inkMuted)
                                .multilineTextAlignment(.trailing)
                        }
                        .padding(.vertical, 6)
                        if deckWord.id != words.last?.id {
                            Rectangle().fill(Color.hairline).frame(height: 1)
                        }
                    }
                }
                .padding(16)
                .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.hairline)
                }

                Button("Back to Today", action: onBack)
                    .buttonStyle(.tactile(.primary, fullWidth: true))
                    .padding(.top, 4)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
        }
        .scrollBounceBehavior(.basedOnSize)
        .celebrations(celebrations)
        // The suggestion sits under the praise in the confetti. It's only a
        // suggestion: nothing opens, the player picks what to do next.
        .onAppear { celebrations.finish(perfect: false, detail: "Good job! Play games to practise these words.") }
    }

    private func stat(value: String, label: String, color: Color) -> some View {
        VStack(spacing: 5) {
            Text(value)
                .font(.jakarta(20, 800))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(label.uppercased())
                .font(.jakarta(10, 800))
                .tracking(0.4)
                .foregroundStyle(Color.inkMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.hairline)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct VocabLevelUpSheet: View {
    let outcome: ActivityOutcome

    @Environment(\.dismiss) private var dismiss

    private var level: ProgressRules.LevelInfo {
        outcome.level
    }

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "sparkles")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Color.purpleText)
            Text("Level Up!")
                .font(.fraunces(24, 700))
                .foregroundStyle(Color.ink)
            Text("You reached Level \(level.name). You know \(level.words) words!")
                .font(.jakarta(14, 600))
                .foregroundStyle(Color.inkMuted)
                .multilineTextAlignment(.center)
            Button("Keep Going") { dismiss() }
                .buttonStyle(.tactile(.primary, fullWidth: true))
        }
        .padding(24)
        .presentationDetents([.height(280)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.modal)
        .presentationCornerRadius(28)
    }
}

#Preview("Flip card") {
    let word = Word(
        id: "w_llave", language: "es", term: "la llave", lemma: "llave", phonetic: "/la ˈʝa.βe/",
        gender: "f", partOfSpeech: "noun", definitionEn: "key", category: "Home", level: "A2",
        example: "No encuentro la llave.", exampleEn: "I can't find the key.", azure: nil,
        symbol: "key.fill"
    )
    VocabFlipCard(deckWord: TodayModel.DeckWord(word: word, isReview: false), isCurrent: true)
        .padding(20)
        .background(Color.canvas)
}
