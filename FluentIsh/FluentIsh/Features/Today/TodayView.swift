//
//  TodayView.swift
//  FluentIsh
//
//  Today tab: greeting row, Daily Vocab card (word preview + Start button),
//  Today's Games (Connections and Mini Crossword side by side, Word Cookies
//  below) with live previews, "Exercises" (extra practice). Content comes from
//  TodayModel; progress (solved games, lesson done, 0/3) comes live from
//  `appState.todayLog`, so finishing a game updates this screen by itself.
//
//  Play / Start pushes the teammate screen or the Daily Vocab lesson
//  (TodayDestination below). The exercise rows open ExerciseView. The counter
//  is x/3: Connections, Mini Crossword and Word Cookies (V1Games).
//
//  DEBUG: `-todaySheet level` opens the level sheet at launch;
//  `-todayOpen vocab|connections|wordCookies` opens a
//  filler screen and `-todayOpen fillBlank|sentenceBuilder|definitionMatch`
//  an exercise at the stored difficulty (for screenshots).
//

import SwiftUI

struct TodayView: View {
    @Environment(AppState.self) private var appState
    @State private var model = TodayModel()
    @AppStorage("exerciseDifficulty") private var difficulty = "medium"

    @State private var showLevel = false
    @State private var pushed: TodayRoute?

    var body: some View {
        TabPage(title: "Today", spacing: 14) {
            HStack(spacing: 14) {
                LevelPill(flag: appState.targetLanguage.flag, level: appState.level.name) { showLevel = true }
                AppStreakIndicator()
            }
        } content: {
            if let error = appState.errorMessage {
                Text(error).textStyle(.body).foregroundStyle(Color.coralText)
            }
            greeting
            switch model.phase {
            case .loading:
                loadingCard
            case .failed(let message):
                failedCard(message)
            case .loaded:
                vocabCard
                gamesSection
                exercisesSection
            }
        }
        .navigationDestination(for: TodayRoute.self, destination: destination)
        .navigationDestination(item: $pushed, destination: destination)
        .sheet(isPresented: $showLevel) {
            LevelProgressSheet(flag: appState.targetLanguage.flag, level: appState.level)
        }
        .task(id: "\(appState.uid ?? "")|\(appState.language)|\(appState.contentVersion)") { await load() }
        .onAppear(perform: openDebugSheet)
    }

    private func destination(_ route: TodayRoute) -> some View {
        TodayDestination(route: route, puzzle: model.puzzle, exercises: model.allExercises,
                         exerciseWordIds: model.wordIds(forExercise:), connections: model.connections(saved:),
                         deck: model.deck, lessonTitle: model.lesson?.title ?? "Today's Words")
    }

    private func load() async {
        guard let uid = appState.uid else { return }
        await model.load(uid: uid, language: appState.language, today: appState.today, service: appState.service)
    }

    private var log: DailyLog? { appState.todayLog }

    // MARK: Greeting

    private var greeting: some View {
        // The greeting uses the line; Toto sits on the right of it.
        HStack(spacing: 8) {
            Text(appState.targetLanguage.greeting(for: appState.firstName))
                .textStyle(.serifHero)
                .foregroundStyle(Color.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
            MascotView(mood: .waving, size: .sm)
        }
    }

    // MARK: Daily Vocab

    private var vocabDone: Bool { log?.vocabCompleted ?? false }

    private var vocabCard: some View {
        TodayCard {
            HStack(alignment: .firstTextBaseline) {
                Text("Daily Vocab").textStyle(.serifTitle).foregroundStyle(Color.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 8)
            }
            Text(model.lesson?.title ?? "Today")
                .textStyle(.h3)
                .foregroundStyle(Color.inkMuted)
                .padding(.top, -6)
            VocabWordPreview(deck: model.deck)
            NavigationLink(value: TodayRoute.vocab) {
                HStack(spacing: 10) {
                    if !vocabDone {
                        Image(systemName: "play.fill")
                            .font(.system(size: 13, weight: .black))
                    }
                    Text(vocabDone ? "Review" : "Start Daily Vocab")
                        .textStyle(.h3)
                }
                // Once the lesson is done the orange fades to the same dark
                // blue the game buttons had (they turn orange instead), and
                // the glow goes away. It stays a solid button: you can still
                // open the lesson to review.
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 50)
                .background(vocabDone ? Color(light: 0x1F1B4D, dark: 0x151238) : Color.flameFill,
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: Color.flameFill.opacity(vocabDone ? 0 : 0.35), radius: 10, y: 5)
                .animation(.easeInOut(duration: 0.8), value: vocabDone)
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
            .accessibilityLabel(vocabDone ? "Review Daily Vocab" : "Start Daily Vocab")
        }
    }

    // MARK: Today's Games

    private var gamesSection: some View {
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Today's Games").textStyle(.serifTitle).foregroundStyle(Color.ink)
                Spacer()
                Text("\(V1Games.completed(in: log))/\(V1Games.keys.count)")
                    .textStyle(.bodyMedium)
                    .monospacedDigit()
                    .foregroundStyle(Color.inkMuted)
                    .accessibilityLabel("\(V1Games.completed(in: log)) of \(V1Games.keys.count) games done")
            }
            .padding(.top, 6)

            if let puzzle = model.puzzle {
                let games = log?.games ?? [:]
                // Connections and Mini Crossword share a row (same height), and
                // Word Cookies has the full-width card below. The Word Cookies
                // card is left out for a day seeded before Word Cookies existed.
                HStack(alignment: .top, spacing: 12) {
                    GameCard(title: "Connections", kind: .init(games["connections"]),
                             route: .connections, highlighted: vocabDone) {
                        ConnectionsPreview(groups: puzzle.connections.groups,
                                           solvedGroups: games["connections"]?.solvedGroups ?? [])
                    }
                    GameCard(title: "Mini Crossword", kind: .init(games["crossword"]),
                             route: .crossword, highlighted: vocabDone) {
                        CrosswordPreview(solution: puzzle.crossword.solution,
                                         completed: games["crossword"]?.status == .completed, cell: 16)
                    }
                }
                if let wordCookies = puzzle.wordCookies {
                    WideGameCard(title: "Word Cookies", kind: .init(games["wordCookies"]),
                                 route: .wordCookies, highlighted: vocabDone) {
                        WordCookiesPreview(puzzle: wordCookies, saved: games["wordCookies"], side: 72)
                            .fixedSize()
                    }
                }
            }
        }
    }

    // MARK: Skill Exercises

    private static let exerciseTypes = [
        ("fillBlank", "Fill in the Blank"),
        ("sentenceBuilder", "Sentence Builder"),
        ("definitionMatch", "Definition Match"),
    ]

    /// "Exercises": one tinted card holding the difficulty picker and
    /// the three exercise rows.
    private var exercisesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                // The title wraps to two lines, as in the mockup; the picker
                // always keeps its full width.
                Text("Exercises").textStyle(.serifTitle).foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                DifficultyPicker(selection: $difficulty)
                    .fixedSize()
            }

            VStack(spacing: 0) {
                ForEach(Array(Self.exerciseTypes.enumerated()), id: \.offset) { index, item in
                    if index > 0 { Divider().overlay(Color.hairline) }
                    exerciseRow(type: item.0, title: item.1)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.segmentTrack.opacity(0.55), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.hairline))
        .padding(.top, 6)
    }

    @ViewBuilder
    private func exerciseRow(type: String, title: String) -> some View {
        let exercise = model.exercise(type: type, difficulty: difficulty)
        let done = ExerciseRules.isFinished(exercise?.id, in: log)
        NavigationLink(value: TodayRoute.exercise(id: exercise?.id ?? type)) {
            HStack(spacing: 8) {
                Text(title).textStyle(.h3).foregroundStyle(Color.ink)
                if done {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.successText)
                        .accessibilityLabel("done today")
                }
                Spacer()
                // Outlined so it reads as something to tap: a circle around the
                // arrow, stretching into a pill when "Results" sits beside it.
                HStack(spacing: 6) {
                    // Done today: the row opens the results, not a replay.
                    if done {
                        Text("Results").font(.jakarta(13, 700)).foregroundStyle(Color.inkMuted)
                    }
                    Image(systemName: "arrow.right")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Color.inkMuted)
                }
                .padding(.horizontal, done ? 12 : 0)
                .frame(minWidth: 34, minHeight: 34)
                .overlay(Capsule().strokeBorder(Color.inkMuted.opacity(0.5), lineWidth: 1.5))
            }
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(exercise == nil)
    }

    // MARK: Loading and errors

    private var loadingCard: some View {
        TodayCard {
            HStack(spacing: 12) {
                ProgressView()
                Text("Loading today's lesson…").textStyle(.body).foregroundStyle(Color.inkMuted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        }
    }

    private func failedCard(_ message: String) -> some View {
        TodayCard {
            VStack(spacing: 12) {
                MascotView(mood: .thinking, size: .md)
                Text(message).textStyle(.body).foregroundStyle(Color.ink).multilineTextAlignment(.center)
                Button("Try again") { Task { await load() } }
                    .buttonStyle(.tactile(.primary, size: .small))
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func openDebugSheet() {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "todayOpen") {
        case "vocab": pushed = .vocab
        case "connections": pushed = .connections
        case "wordCookies": pushed = .wordCookies
        case let type? where Self.exerciseTypes.contains(where: { $0.0 == type }):
            // -todayOpen fillBlank|sentenceBuilder|definitionMatch, at the stored difficulty.
            Task {
                while model.phase == .loading { try? await Task.sleep(for: .milliseconds(200)) }
                if let id = model.exercise(type: type, difficulty: difficulty)?.id { pushed = .exercise(id: id) }
            }
        default: break
        }
        if UserDefaults.standard.string(forKey: "todaySheet") == "level" { showLevel = true }
        #endif
    }
}

// MARK: - Pieces

/// One word of today's deck at a time, with its meaning, a speaker button and a
/// dot per word. Tapping the card steps to the next word and wraps to the first.
/// The current dot is orange.
private struct VocabWordPreview: View {
    let deck: [TodayModel.DeckWord]
    @State private var index = 0
    @Environment(AppState.self) private var appState

    /// Clamped, in case the deck shrinks after a lesson.
    private var current: TodayModel.DeckWord? {
        deck.isEmpty ? nil : deck[min(index, deck.count - 1)]
    }

    var body: some View {
        if let item = current {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(item.word.term)
                                .textStyle(.serifHero)
                                .foregroundStyle(Color.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .layoutPriority(1)
                            Text(item.word.partOfSpeech)
                                .textStyle(.body)
                                .foregroundStyle(Color.inkMuted)
                                .lineLimit(1)
                        }
                        Text(item.word.definitionEn)
                            .textStyle(.h3)
                            .foregroundStyle(Color.inkMuted)
                    }
                    Spacer(minLength: 0)
                    Button {
                        Speech.speak(item.word.term, language: appState.targetLanguage.speechLocale)
                    } label: {
                        Image(systemName: "speaker.wave.2")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(Color.ink)
                            .frame(width: 52, height: 52)
                            .background(Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.hairline))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Listen to \(item.word.term)")
                }
                HStack {
                    HStack(spacing: 6) {
                        ForEach(deck.indices, id: \.self) { position in
                            Capsule()
                                .fill(position == min(index, deck.count - 1)
                                      ? Color.flameFill
                                      : Color.inkMuted.opacity(0.25))
                                .frame(width: position == min(index, deck.count - 1) ? 24 : 8, height: 8)
                        }
                    }
                    Spacer(minLength: 8)
                }
            }
            .padding(20)
            .background(Color.canvas, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.hairline))
            .contentShape(Rectangle())
            .onTapGesture {
                Haptics.tap()
                withAnimation(.spring(duration: 0.25)) { index = (min(index, deck.count - 1) + 1) % deck.count }
            }
            .accessibilityElement(children: .contain)
            .accessibilityHint("Shows the next word")
            .accessibilityAction(named: "Next word") { index = (min(index, deck.count - 1) + 1) % deck.count }
        }
    }
}

/// Easy · Medium · Hard, a white pill on a beige track when selected.
private struct DifficultyPicker: View {
    @Binding var selection: String

    var body: some View {
        HStack(spacing: 2) {
            ForEach(["easy", "medium", "hard"], id: \.self) { level in
                let active = selection == level
                Button {
                    Haptics.tap()
                    withAnimation(.spring(duration: 0.25)) { selection = level }
                } label: {
                    Text(level.capitalized)
                        .font(.jakarta(13, active ? 700 : 600))
                        .foregroundStyle(active ? Color.ink : Color.inkMuted)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background {
                            if active {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Color.card)
                                    .shadow(color: Color.indigo.opacity(0.08), radius: 2, y: 1)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Color.segmentTrack.opacity(0.8), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// Where Play / Start goes: a filler screen naming the teammate who builds
/// it. Each test action is the exact `record` call the real screen should
/// make when the player finishes.
struct TodayDestination: View {
    let route: TodayRoute
    let puzzle: DailyPuzzle?
    var exercises: [Exercise] = []
    /// The word behind each item of a built exercise, to update the word bank.
    var exerciseWordIds: (String) -> [String] = { _ in [] }
    /// This user's Connections (personal group mixed in), given today's save.
    var connections: (GameResult?) -> ConnectionsSetup? = { _ in nil }
    var deck: [TodayModel.DeckWord] = []
    var lessonTitle = "Today's Words"

    @Environment(AppState.self) private var appState

    var body: some View {
        switch route {
        case .vocab:
            VocabLessonView(words: deck, lessonTitle: lessonTitle)
        case .connections:
            let saved = appState.todayLog?.games["connections"]
            if let setup = connections(saved) {
                ConnectionsView(puzzle: setup.puzzle, saved: saved, personalGroup: setup.personalGroup,
                                tileWordIds: setup.tileWordIds)
            } else if let puzzle {
                ConnectionsView(puzzle: puzzle.connections, saved: saved)
            } else {
                ProgressView()
            }
        case .wordCookies:
            // Sai's screen (Features/Games/WordCookies/). The same puzzle for
            // everyone; `saved` restores today's game from the live daily log.
            if let wordCookies = puzzle?.wordCookies {
                WordCookiesView(puzzle: wordCookies,
                                saved: appState.todayLog?.games["wordCookies"]) { result, minutes in
                    // Found words with a word doc (always the base deck word)
                    // update the word bank, once, when the game first finishes.
                    let firstFinish = result.status == .completed
                        && appState.todayLog?.games["wordCookies"]?.status != .completed
                    let game = WordCookiesGame(puzzle: wordCookies, restoring: result)
                    let words = firstFinish
                        ? GameMix.wordCookiesAnswers(rows: game.rows, foundWords: game.foundWords,
                                                     hintedWords: game.hintedWords)
                        : []
                    return try await appState.record(.game(key: "wordCookies", result: result), minutes: minutes,
                                                     words: words)
                }
            } else {
                // Opened before today's puzzle finished loading (e.g. -todayOpen).
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.canvas)
            }
        case .exercise(let id):
            if let exercise = exercises.first(where: { $0.id == id }), !exercise.items.isEmpty {
                // Once a day: a finished exercise opens on its results.
                ExerciseView(exercise: exercise, wordIds: exerciseWordIds(id),
                             finishedEarlier: ExerciseRules.isFinished(id, in: appState.todayLog),
                             savedResult: appState.todayLog?.exerciseResults?[id])
            } else {
                FillerScreen(title: "Skill Exercise", owner: "Arielle", mood: .proud,
                             summary: "Fill in the Blank, Sentence Builder and Definition Match, from the exercises collection. Finishing calls record(.exercise(id:)).") {
                    try await appState.record(.exercise(id: id), minutes: 2)
                }
            }
        case .crossword:
            if let crossword = puzzle?.crossword {
                MiniCrosswordView(puzzle: MiniCrosswordBoard(crossword),
                                  saved: appState.todayLog?.games["crossword"]) { result, minutes in
                    try await appState.record(.game(key: "crossword", result: result), minutes: minutes)
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.canvas)
            }
        }
    }
}
