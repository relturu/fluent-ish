//
//  MiniCrosswordView.swift
//  FluentIsh
//
//  Ported from design/ai-studio/src/pages/GamesAndExercises.tsx
//  (the `game-crossword` branch).
//
//  Layout, top to bottom: GameHeaderBar, the clue bar (active clue with
//  previous/next arrows), the 5×5 grid, and the Spanish QWERTY keyboard
//  (with Ñ and ⌫). When the puzzle is solved, the end card replaces the
//  keyboard. All the rules live in MiniCrosswordGame; this view only draws its
//  state and forwards taps and key presses to it.
//
//  Saving works like WordCookiesView: `onSave` gets the game's GameResult
//  (.inProgress mid-game, .completed once solved). Unlike Word Cookies there's
//  no natural "guess" to save on, so mid-game saves happen on each hint and
//  when the player leaves the screen, not on every letter.
//
//  Celebrations (docs/plan.md "Celebrations"): each across/down word that
//  becomes right gets a praise pop-up, every 3rd in a row a stronger one, and
//  a correct Check & Solve gets confetti with dancing Toto (perfect = no
//  hints). A wrong Check & Solve starts the streak again. A word with a hint
//  letter is neutral, and a word is only praised once, even if it's retyped.
//  When the last word makes the whole grid right, it gets no pop-up: its
//  celebration is the finish, when the player taps Check & Solve.
//
//  Self-contained: the keyboard key style and stat box are private copies
//  here, so it doesn't depend on any other game's file.
//

import SwiftUI

struct MiniCrosswordView: View {
    let puzzle: MiniCrosswordBoard
    /// Saves the game (mid-game or finished); returns what `appState.record`
    /// returns (XP awarded etc., used by the end card). nil in previews.
    var onSave: ((GameResult, _ minutes: Int) async throws -> ActivityOutcome)? = nil

    @State private var game: MiniCrosswordGame
    @State private var startedAt = Date()
    @State private var saveError: String?
    @State private var assist: MiniCrosswordAssistMode?
    @State private var celebration: String?
    /// Praise for each word, a streak every 3 in a row, and confetti when
    /// the puzzle is solved (Components/Celebrations.swift).
    @State private var celebrations = Celebrations()
    /// Words already praised, or already right when the screen opened, so
    /// deleting and retyping a word doesn't praise it again.
    @State private var praisedWords: Set<MiniCrosswordGame.Slot>
    /// The "keep trying" popup (a mascot toast, as in Connections).
    @State private var toast: String?
    @State private var toastTask: Task<Void, Never>?
    @State private var outcome: ActivityOutcome?
    @State private var saving = false
    /// Guards `save()` so the finished game is recorded exactly once.
    @State private var hasSaved: Bool
    /// Minutes already sent to `record` during this visit (it adds them up).
    @State private var minutesRecorded = 0
    /// Each save waits for the one before it, so they reach Firestore in order.
    @State private var saveTask: Task<Void, Never>?
    @State private var showEnglishClue = false
    
    @Environment(\.dismiss) private var dismiss
    /// Height of the custom tab bar in MainTabView (same value as Word Cookies).
    private let tabBarHeight: CGFloat = 57

    /// `saved` restores a game started (or finished) earlier today. As in
    /// WordCookiesView, SwiftUI keeps the game already on screen when this init
    /// runs again after a save, so nothing resets mid-play.
    init(puzzle: MiniCrosswordBoard, saved: GameResult? = nil,
         onSave: ((GameResult, _ minutes: Int) async throws -> ActivityOutcome)? = nil) {
        self.puzzle = puzzle
        self.onSave = onSave
        let game = MiniCrosswordGame(puzzle: puzzle, restoring: saved)
        _game = State(initialValue: game)
        _hasSaved = State(initialValue: game.isOver)
        _praisedWords = State(initialValue: game.solvedSlots)
    }

    var body: some View {
        VStack(spacing: 12) {
            if !game.isOver { clueBar }
            if let saveError {
                Text(saveError).textStyle(.body).foregroundStyle(Color.coralText)
            }
            // The grid gets all the height the clue bar and keyboard don't use.
            GeometryReader { space in
                grid(side: cellSide(fitting: space.size))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if game.isOver {
                endCard
            } else {
                keyboard
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 12 + tabBarHeight)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.canvas)
        .safeAreaInset(edge: .top, spacing: 0) {
            GameHeaderBar(title: "Mini Crossword",
                          onHowToPlay: { assist = .howToPlay },
                          onHint: game.isOver ? nil : { assist = .hint })
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $assist) { mode in
            switch mode {
            case .howToPlay:
                MiniCrosswordInstructionsSheet()
            case .hint:
                MiniCrosswordHintSheet(game: game, onRevealLetter: revealLetter)
            }
        }
        .overlay(alignment: .bottom) {
            if let toast {
                MascotToast(message: toast, onTap: hideToast)
                    .padding(.bottom, 80)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .overlay {
            if let celebration {
                CelebrationOverlay(message: celebration) { self.celebration = nil }
            }
        }
        // How to Play opens by itself the first time the crossword is opened
        // on this phone, but not over a finished game that's only being
        // reviewed (Components/HowToPlaySheet.swift).
        .howToPlayOnFirstVisit("miniCrossword", skip: game.isOver) { assist = .howToPlay }
        .celebrations(celebrations)
        .onDisappear {
            // Keep partial progress if the player leaves mid-game.
            if !game.isOver && game.hasProgress { save() }
        }
    }

    // MARK: Clue bar

    private var clueBar: some View {
        HStack(spacing: 8) {
            Button { game.moveToClue(offset: -1) } label: {
                Image(systemName: "chevron.left").font(.system(size: 14, weight: .bold))
            }
            .accessibilityLabel("Previous clue")

            // Tap the clue text to switch between Spanish and English.
            Button {
                withAnimation(.easeInOut(duration: 0.15)) { showEnglishClue.toggle() }
                Haptics.tap()
            } label: {
                Group {
                    if let slot = game.activeSlot {
                        ClueLine(label: "\(slot.number) \(slot.direction.title): ",
                                 text: showEnglishClue ? game.clueEnglish(for: slot) : game.clue(for: slot))
                    } else {
                        Text("Tap a square")
                            .font(.jakarta(13, 600)).foregroundStyle(Color.inkMuted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(showEnglishClue ? "Shows the clue in Spanish" : "Shows the clue in English")

            // Small badge showing which language is currently displayed.
            Text(showEnglishClue ? "EN" : "ES")
                .font(.jakarta(10, 800))
                .foregroundStyle(Color.inkMuted)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Color.raised, in: Capsule())
                .accessibilityHidden(true)

            Button { game.moveToClue(offset: 1) } label: {
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold))
            }
            .accessibilityLabel("Next clue")
        }
        .foregroundStyle(Color.ink.opacity(0.75))
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minHeight: 48)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.hairline))
    }
    // MARK: Grid

    private static let gap: CGFloat = 7
    /// Space between the navy card's edge and the squares.
    private static let boardPadding: CGFloat = 14
    /// The navy card behind the grid. Black squares are drawn in this same
    /// colour (i.e. not drawn), so they look like gaps in the card.
    private static let boardColor = Color(light: 0x120F32, dark: 0x0B0922)

    /// Squares are up to 52pt, shrinking so the whole navy card fits the
    /// width and the height left over, whichever is tighter.
    private func cellSide(fitting space: CGSize) -> CGFloat {
        let columns = CGFloat(max(1, game.columnCount))
        let rows = CGFloat(max(1, game.rowCount))
        let inner = CGSize(width: space.width - 2 * Self.boardPadding,
                           height: space.height - 2 * Self.boardPadding)
        let byWidth = (inner.width - Self.gap * (columns - 1)) / columns
        let byHeight = (inner.height - Self.gap * (rows - 1)) / rows
        return max(0, min(52, byWidth, byHeight).rounded(.down))
    }

    private func grid(side: CGFloat) -> some View {
        VStack(spacing: Self.gap) {
            ForEach(0..<game.rowCount, id: \.self) { row in
                HStack(spacing: Self.gap) {
                    ForEach(0..<game.columnCount, id: \.self) { column in
                        squareView(MiniCrosswordGame.Cell(row: row, col: column), side: side)
                    }
                }
            }
        }
        .padding(Self.boardPadding)
        .background(Self.boardColor, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: Self.boardColor.opacity(0.15), radius: 8, y: 4)
    }

    @ViewBuilder
    private func squareView(_ cell: MiniCrosswordGame.Cell, side: CGFloat) -> some View {
        if game.isBlock(cell) {
            Color.clear
                .frame(width: side, height: side)
                .accessibilityHidden(true)
        } else {
            Button {
                game.select(cell)
            } label: {
                MiniCrosswordSquare(letter: game.letter(at: cell),
                                number: game.numbers[cell],
                                look: look(of: cell),
                                side: side)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityLabel(for: cell))
            .accessibilityAddTraits(cell == game.selected ? .isSelected : [])
        }
    }

    private func look(of cell: MiniCrosswordGame.Cell) -> MiniCrosswordSquare.Look {
        if game.isOver { return .solved }
        if cell == game.selected { return .selected }
        if game.activeCells.contains(cell) { return .inWord }
        return .plain
    }

    private func accessibilityLabel(for cell: MiniCrosswordGame.Cell) -> String {
        var parts = ["Row \(cell.row + 1), column \(cell.col + 1)"]
        if let number = game.numbers[cell] { parts.append("clue \(number)") }
        parts.append(game.letter(at: cell).map { "letter \($0)" } ?? "empty")
        return parts.joined(separator: ", ")
    }

    // MARK: Keyboard

    private enum Key: Hashable {
        case letter(String)
        case delete
    }

    /// Spanish QWERTY, Ñ after L. The Check & Solve button sits under the keys.
    private static let rows: [[Key]] = [
        "QWERTYUIOP".map { .letter(String($0)) },
        "ASDFGHJKLÑ".map { .letter(String($0)) },
        "ZXCVBNM".map { .letter(String($0)) } + [.delete],
    ]

    private var keyboard: some View {
        VStack(spacing: 10) {
            VStack(spacing: 6) {
                ForEach(Self.rows, id: \.self) { row in
                    HStack(spacing: 4) {
                        ForEach(row, id: \.self) { key in
                            keyButton(key)
                        }
                    }
                }
            }

            // Disabled until every square has a letter. TactileButtonStyle
            // fades a disabled button, so the player can see it isn't ready.
            // Once enabled it checks the grid: solved finishes the game,
            // wrong shows a "keep trying" popup.
            Button("Check & Solve", action: checkAnswer)
                .buttonStyle(.tactile(.primary, fullWidth: true))
                .disabled(!game.canCheck)
                .accessibilityHint(game.canCheck ? "Checks your answers" : "Fill every square first")
        }
        .disabled(game.isOver)
    }

    @ViewBuilder
    private func keyButton(_ key: Key) -> some View {
        switch key {
        case .letter(let letter):
            Button(letter) { press(key) }
                .buttonStyle(MiniCrosswordKeyStyle())
        case .delete:
            Button { press(key) } label: {
                Image(systemName: "delete.left").font(.system(size: 15, weight: .bold))
            }
            .buttonStyle(.tactile(.yellow, size: .small))
            .accessibilityLabel("Delete letter")
        }
    }

    private func press(_ key: Key) {
        switch key {
        case .letter(let letter):
            if game.type(letter) {
                Haptics.tap()
                hideToast()
                celebrateNewWords()
            }
        case .delete:
            game.deleteLast()
            hideToast()
        }
    }

    /// The Check & Solve button: a correct grid celebrates and saves the
    /// finished game; a wrong one shows a "keep trying" popup.
    private func checkAnswer() {
        switch game.check() {
        case .solved:
            Haptics.success()
            celebrations.finish(perfect: game.hintsUsed == 0)
            save()
        case .wrong:
            Haptics.error()
            showToast("¡Sigue intentando! Keep trying 💪")
            celebrations.wrong()
        case .incomplete:
            break
        }
    }

    /// After a letter or a hint: praise each word that just became right
    /// (two at once where an across and a down word cross), unless a hint
    /// filled one of its squares. If the whole grid is now right, the
    /// celebration waits for Check & Solve instead.
    private func celebrateNewWords() {
        let newWords = game.newlySolvedSlots(excluding: praisedWords)
        guard !newWords.isEmpty else { return }
        praisedWords.formUnion(newWords)
        guard !game.isSolved else { return }
        for word in newWords where !game.usedHint(word) {
            celebrations.correct()
        }
    }

    // MARK: Toast

    private func showToast(_ text: String) {
        toastTask?.cancel()
        withAnimation(.spring(duration: 0.3)) { toast = text }
        toastTask = Task {
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) { toast = nil }
        }
    }

    private func hideToast() {
        toastTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { toast = nil }
    }

    // MARK: Saving

    /// Saves the game as it is right now: `.inProgress` mid-game, or
    /// `.completed` once solved (only once, see `hasSaved`).
    private func save() {
        guard let onSave else { return }
        let isFinal = game.isOver
        if isFinal {
            guard !hasSaved else { return }
            hasSaved = true
            saving = true
            saveError = nil
        }
        let result = game.result()
        let minutes = WordCookiesGame.minutesToRecord(secondsOnScreen: Date().timeIntervalSince(startedAt),
                                                    alreadyRecorded: minutesRecorded)
        minutesRecorded += minutes
        let previous = saveTask
        saveTask = Task {
            await previous?.value
            do {
                let saved = try await onSave(result, minutes)
                if isFinal { outcome = saved }
                saveError = nil
            } catch {
                minutesRecorded -= minutes
                if isFinal {
                    saveError = "Couldn't save your game: \(error.localizedDescription)"
                    hasSaved = false
                    Haptics.error()
                } else if !game.isOver {
                    saveError = "Couldn't save your progress: \(error.localizedDescription)"
                }
            }
            if isFinal { saving = false }
        }
    }

    /// The hint popup's button: reveal one letter, save (so the hint is kept
    /// and paid for if the player leaves), then close the popup.
    private func revealLetter() {
        if game.useHint() {
            Haptics.tap()
            celebrateNewWords()
            save()
        }
        assist = nil
    }

    // MARK: End card

    private var endCard: some View {
        MiniCrosswordEndCard(
            hintsUsed: game.hintsUsed,
            score: game.score,
            outcome: outcome,
            restoredXP: outcome == nil && hasSaved && !saving ? game.xpEarned : nil,
            saving: saving,
            canSave: onSave != nil,
            saveFailed: saveError != nil,
            onRetry: save,
            onDone: { dismiss() })
    }
}

// MARK: - How-to-play and hint popups

private enum MiniCrosswordAssistMode: String, Identifiable {
    case howToPlay, hint
    var id: String { rawValue }
}

/// How to Play. Same layout as ConnectionsView's instructions sheet: a serif
/// title, a one-line description, four icon rows and a "Got it!" button, in a
/// medium sheet with a drag indicator.
private struct MiniCrosswordInstructionsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 18) {

            Text("How to Play")
                .textStyle(.serifTitle)
                .foregroundStyle(Color.ink)

            Text("Fill the 5×5 grid with Spanish words that answer the Across and Down clues.")
                .textStyle(.body)
                .foregroundStyle(Color.inkMuted)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 12) {
                Label("Tap any square in the 5×5 grid.", systemImage: "hand.tap")
                Label("Type letters to fill in the Across and Down words.", systemImage: "character.cursor.ibeam")
                Label("Fill every square, then tap Check & Solve.", systemImage: "checkmark.circle")
                Label("Click on the clue to see the english translation.", systemImage: "translate")
                Label("Stuck? Tap \"?\" to reveal a letter.", systemImage: "lightbulb")
            }
            .font(.jakarta(14, 600))
            .foregroundStyle(Color.ink)

            Button("Got it!") {
                dismiss()
            }
            .buttonStyle(.tactile(.primary, size: .large, fullWidth: true))
        }
        .padding(24)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}

/// The hint popup: a round "!" badge, a title, the content, and an outlined
/// Close, in a sheet sized to its content (like Word Cookies' hint sheet).
private struct MiniCrosswordHintSheet: View {
    let game: MiniCrosswordGame
    let onRevealLetter: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var height: CGFloat = 260

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            Divider().overlay(Color.hairline)
            hintBody
            Button("Close") { dismiss() }
                .buttonStyle(.tactile(.outline, size: .small, fullWidth: true))
        }
        .padding(20)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .presentationDetents([.height(height)])
        .presentationBackground(Color.modal)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text("!")
                .font(.jakarta(13, 800))
                .foregroundStyle(Color.white)
                .frame(width: 28, height: 28)
                .background(Color.flameFill, in: Circle())
            Text("Hint · Mini Crossword")
                .font(.jakarta(16, 700))
                .foregroundStyle(Color.ink)
        }
        .accessibilityElement(children: .combine)
    }

    private var hintBody: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Reveal one letter. Each hint costs \(ProgressRules.hintPenaltyXP) XP from this game's reward.")
                .font(.jakarta(13, 500))
                .foregroundStyle(Color.ink.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)

            if game.hintsUsed > 0 {
                Text("Hints used: \(game.hintsUsed) (−\(ProgressRules.hintPenaltyXP * game.hintsUsed) XP)")
                    .font(.jakarta(12, 600))
                    .foregroundStyle(Color.inkMuted)
            }

            Button("Reveal a letter (−\(ProgressRules.hintPenaltyXP) XP)", action: onRevealLetter)
                .buttonStyle(.tactile(.primary, size: .small, fullWidth: true))
                .disabled(!game.canUseHint)

            if !game.canUseHint {
                Text(game.isOver ? "The puzzle is solved." : "Only one letter is left to find. That one's yours!")
                    .font(.jakarta(12, 600))
                    .foregroundStyle(Color.inkMuted)
            }
        }
    }
}

// MARK: - Pieces

/// One white square of the grid, with the clue number in its corner.
private struct MiniCrosswordSquare: View {
    enum Look: Equatable {
        case plain      // not selected
        case inWord     // part of the word being typed
        case selected   // the square being typed in
        case solved     // puzzle finished
    }

    let letter: Character?
    let number: Int?
    let look: Look
    let side: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: side * 0.27, style: .continuous)
        ZStack(alignment: .topLeading) {
            Text(letter.map(String.init) ?? "")
                .font(.jakarta(side * 0.42, 800))
                .foregroundStyle(colors.text)
                .frame(width: side, height: side)
            if let number {
                // Inset in proportion to the square, so the number clears the
                // rounded corner (radius side × 0.27) at every square size.
                Text("\(number)")
                    .font(.jakarta(max(8, side * 0.2), 800))
                    .foregroundStyle(colors.text.opacity(0.7))
                    .padding(.leading, side * 0.17)
                    .padding(.top, side * 0.1)
            }
        }
        .frame(width: side, height: side)
        .background(colors.fill, in: shape)
        .overlay(shape.strokeBorder(colors.border, lineWidth: 2))
        .contentShape(Rectangle())
        .animation(.easeOut(duration: 0.1), value: look)
    }

    private var colors: (fill: Color, border: Color, text: Color) {
        switch look {
        // Solid colours, not tints: the squares sit on the navy card, in
        // light and dark mode alike (dark text on every light square).
        case .plain:    (.offWhite, .clear, .indigo)
        case .inWord:   (Color(hex: 0xBFEFE9), Color.aqua, .indigo)
        case .selected: (.flameFill, Color.flameFill, .white)
        case .solved:   (.aqua, Color.aqua, .indigo)
        }
    }
}

/// Shown in place of the keyboard once the puzzle is solved.
private struct MiniCrosswordEndCard: View {
    let hintsUsed: Int
    let score: Double
    /// nil until saving finishes (or in previews, where nothing is saved).
    let outcome: ActivityOutcome?
    /// XP for a finished game reopened later (MiniCrosswordGame.xpEarned).
    let restoredXP: Int?
    let saving: Bool
    let canSave: Bool
    let saveFailed: Bool
    let onRetry: () -> Void
    let onDone: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                MascotView(mood: .proud, size: .sm, lively: true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("¡Crucigrama resuelto!")
                        .textStyle(.serifCard)
                        .foregroundStyle(Color.ink)
                    Text("Every square is right.")
                        .font(.jakarta(13, 500))
                        .foregroundStyle(Color.inkMuted)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                MiniCrosswordStatBox(label: "Hints", value: Text("\(hintsUsed)"))
                MiniCrosswordStatBox(label: "XP", value: xpText, loading: saving)
            }

            ForEach(notes, id: \.self) { note in
                Text(note)
                    .font(.jakarta(12, 600))
                    .foregroundStyle(Color.inkMuted)
            }

            GainLine(outcome: outcome)

            if let outcome, outcome.leveledUp {
                Text("Level up! You're now Level \(outcome.level.name)")
                    .font(.jakarta(12, 800))
                    .foregroundStyle(Color.purpleText)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Color.connPurple.opacity(0.08), in: Capsule())
            }

            if saveFailed {
                Button("Retry save", action: onRetry)
                    .buttonStyle(.tactile(.outline, size: .small, fullWidth: true))
            }
            Button("Back to Today", action: onDone)
                .buttonStyle(.tactile(.primary, fullWidth: true))
        }
        .padding(16)
        .background(Color.card, in: shape)
        .overlay(shape.strokeBorder(Color.hairline))
    }

    private var xpText: Text {
        if let outcome { return Text("+\(outcome.xpAwarded)") }
        if let restoredXP { return Text("+\(restoredXP)") }
        return Text(canSave && !saveFailed ? "…" : "–")
    }

    private var notes: [String] {
        var lines: [String] = []
//        if hintsUsed > 0 {
//            lines.append("Includes −\(ProgressRules.hintPenaltyXP * hintsUsed) XP for \(hintsUsed) hint\(hintsUsed == 1 ? "" : "s").")
//        }
        // record gives 0 XP if the crossword was already finished today.
        if let outcome, outcome.xpAwarded == 0,
           ProgressRules.gameXP(score: score, hintsUsed: hintsUsed) > 0 {
            lines.append("Already finished today, so no XP this time.")
        }
        return lines
    }
}

/// One stat in the end card: a big value over a small label.
private struct MiniCrosswordStatBox: View {
    let label: String
    let value: Text
    var loading = false

    var body: some View {
        VStack(spacing: 2) {
            if loading {
                ProgressView().frame(height: 22)
            } else {
                value
                    .font(.jakarta(17, 800))
                    .foregroundStyle(Color.ink)
                    .contentTransition(.numericText())
            }
            Text(label.uppercased())
                .textStyle(.caption)
                .foregroundStyle(Color.inkMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color.raised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// A letter key with a darker 2pt bottom edge, pushed in when pressed.
private struct MiniCrosswordKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let depth: CGFloat = 2
        configuration.label
            .font(.jakarta(12, 800))
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 38 - depth)                  // same height as .tactile(size: .small)
            .background(Color.card, in: shape)
            .overlay(shape.strokeBorder(Color.ink.opacity(0.1)))
            .background { shape.fill(Color.ink.opacity(0.2)).offset(y: configuration.isPressed ? 0 : depth) }
            .offset(y: configuration.isPressed ? depth : 0)
            .padding(.bottom, depth)
            .contentShape(Rectangle())
    }
}

// MARK: - Previews (sample data lives here only; the app passes in today's puzzle)

extension MiniCrosswordBoard {
    /// The seeded puzzle: TARDE, COSTE, SUSTO across; TACOS, RISAS, ENERO down.
    /// Same data as the `crossword` map in the daily puzzle document.
    static let sample = MiniCrosswordBoard(
        rows: [
            "TARDE",
            "A#I#N",
            "COSTE",
            "O#A#R",
            "SUSTO",
        ],
        acrossClues: [
            1: "Parte del día después del mediodía",
            4: "Lo que cuesta algo",
            5: "Lo que sientes al ver un fantasma",
        ],
        downClues: [
            1: "Comida mexicana con tortilla",
            2: "Nunca faltan en la sobremesa",
            3: "Primer mes del año",
        ],
        acrossCluesEnglish: [
               1: "Part of the day after noon",
               4: "What something costs",
               5: "What you feel when you see a ghost",
           ],
           downCluesEnglish: [
               1: "Mexican food with a tortilla",
               2: "Never missing after a meal",
               3: "First month of the year",
           ])
}

#Preview("Empty grid") {
    MiniCrosswordView(puzzle: .sample)
}

#Preview("Part way, one hint") {
    MiniCrosswordView(puzzle: .sample, saved: GameResult(
        status: .inProgress, score: nil, mistakes: nil, solvedGroups: nil,
        guesses: nil,
        filledCells: ["TARDE", "A.I.N", "CO...", "O...R", "S...."],
        hintsUsed: 1, foundWords: nil, revealedLetters: nil))
}

#Preview("Solved") {
    MiniCrosswordView(puzzle: .sample, saved: GameResult(
        status: .completed, score: 1, mistakes: nil, solvedGroups: nil,
        guesses: nil,
        filledCells: ["TARDE", "A.I.N", "COSTE", "O.A.R", "SUSTO"],
        hintsUsed: 0, foundWords: nil, revealedLetters: nil))
}

#Preview("Dark mode") {
    MiniCrosswordView(puzzle: .sample)
        .preferredColorScheme(.dark)
}

/// "1 Across: Parte del día…": a bold label and the clue in one `Text`, so they
/// wrap together. It reads the text-size setting itself because a joined `Text`
/// can't use the `.font(.jakarta(…))` modifier.
private struct ClueLine: View {
    let label: String
    let text: String
    @ScaledMetric(relativeTo: .footnote) private var size: CGFloat = 13

    var body: some View {
        Text(label)
            .font(AppFont.jakarta(13, 800).font(at: size)).foregroundStyle(Color.flameText)
        + Text(text)
            .font(AppFont.jakarta(13, 600).font(at: size)).foregroundStyle(Color.ink)
    }
}
