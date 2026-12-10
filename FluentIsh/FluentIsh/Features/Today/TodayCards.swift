//
//  TodayCards.swift
//  FluentIsh
//
//  The building blocks of the Today tab (screenshots 12.11.08 / 12.11.14):
//  the white card, the small Play pill, and the three game
//  previews, which draw real progress from today's dailyLog.
//

import SwiftUI

// MARK: - Card container

struct TodayCard<Content: View>: View {
    /// Stretches to the row's height, so side-by-side cards line up.
    var fillsHeight = false
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: fillsHeight ? .infinity : nil,
                   alignment: fillsHeight ? .topLeading : .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.hairline))
            .shadow(color: Color.indigo.opacity(0.04), radius: 2, y: 1)
    }
}

/// The compact Play / Continue / Review button on each game card.
struct PlayPill: View {
    enum Kind { case play, resume, solved, done }

    let kind: Kind
    var style: Style = .indigo
    /// Orange instead of dark blue. Today turns it on for the games once the
    /// Daily Vocab lesson is done, to say "now play these". A finished game
    /// stays out of it: it's a light "Solved" pill that still opens the game.
    var highlighted = false

    /// `.soft` is the dark blue pill with light text on the game cards.
    enum Style { case indigo, orange, soft }

    var body: some View {
        HStack(spacing: 6) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .black))
                    .foregroundStyle(textColor)
            }
            Text(title).textStyle(style == .soft ? .h3 : .bodyMedium)
                .lineLimit(1)
        }
        // Always as wide as its label ("Continue" is the longest), never
        // squeezed onto two lines by a neighbour, such as the Word Cookies
        // card's title; the title gives way instead.
        .fixedSize(horizontal: true, vertical: false)
        .foregroundStyle(textColor)
        .padding(.horizontal, style == .soft ? 14 : 12)
        .frame(minHeight: style == .soft ? 36 : 30)
        .background(fill, in: RoundedRectangle(cornerRadius: style == .soft ? 12 : 9, style: .continuous))
        .animation(.easeInOut(duration: 0.8), value: highlighted)
    }

    /// Dark blue text on the light "Solved" pill, light text on the rest.
    private var textColor: Color {
        if isFinished { return Color.ink }
        return style == .soft ? .offWhite : .white
    }

    private var title: String {
        switch kind {
        case .play: style == .orange ? "Start" : "Play"
        case .resume: "Continue"
        case .solved, .done: "Solved"
        }
    }

    /// A finished game shows plain "Solved" text, no check mark.
    private var icon: String? {
        switch kind {
        case .play, .resume: "play.fill"
        case .solved, .done: nil
        }
    }

    private var isFinished: Bool { kind == .solved || kind == .done }

    private var fill: Color {
        if isFinished { return Color.segmentTrack }
        if highlighted { return Color.flameFill }
        switch style {
        case .orange: return Color.flameFill
        case .soft, .indigo: return Color(light: 0x1F1B4D, dark: 0x151238)
        }
    }
}

extension PlayPill.Kind {
    /// The pill for a game, from its saved result.
    init(_ result: GameResult?) {
        switch result?.status {
        case .completed: self = (result?.score ?? 0) > 0 ? .solved : .done
        case .inProgress: self = .resume
        default: self = .play
        }
    }
}

/// The Play pill of a game, as a link to its screen. A nil route means the
/// game isn't available yet: it shows a muted "Soon" pill instead.
struct GamePlayLink: View {
    let title: String
    let kind: PlayPill.Kind
    let route: TodayRoute?
    var highlighted = false

    var body: some View {
        if let route {
            NavigationLink(value: route) { PlayPill(kind: kind, style: .soft, highlighted: highlighted) }
                .buttonStyle(.plain)
                .accessibilityLabel("\(kindLabel) \(title)")
        } else {
            Text("Soon")
                .textStyle(.h3)
                .foregroundStyle(Color.offWhite.opacity(0.7))
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(Color(light: 0x1F1B4D, dark: 0x151238).opacity(0.6),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityLabel("\(title) coming soon")
        }
    }

    private var kindLabel: String {
        switch kind {
        case .play: "Play"
        case .resume: "Continue"
        case .solved, .done: "Review"
        }
    }
}

/// A half-width game tile: title on top, the preview, Play centred at the
/// bottom. Two sit side by side on Today.
struct GameCard<Preview: View>: View {
    let title: String
    let kind: PlayPill.Kind
    let route: TodayRoute?
    var highlighted = false
    @ViewBuilder var preview: Preview

    var body: some View {
        TodayCard(fillsHeight: true) {
            Text(title)
                .textStyle(.h3)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundStyle(Color.ink)
            // Centred, so the space left and right of a preview that doesn't
            // fill the card (the crossword grid) is the same on both sides.
            preview
                .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
            HStack {
                Spacer(minLength: 0)
                GamePlayLink(title: title, kind: kind, route: route, highlighted: highlighted)
                Spacer(minLength: 0)
            }
        }
    }
}

/// A full-width game row: the preview on the left, then the title and Play.
struct WideGameCard<Preview: View>: View {
    let title: String
    let kind: PlayPill.Kind
    let route: TodayRoute?
    var highlighted = false
    @ViewBuilder var preview: Preview

    var body: some View {
        TodayCard {
            // The same gap between the preview, the title and Play (the two
            // spacers share what's left), instead of all of it before Play.
            HStack(spacing: 0) {
                preview
                Spacer(minLength: 12)
                Text(title)
                    .textStyle(.h3)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .foregroundStyle(Color.ink)
                Spacer(minLength: 12)
                GamePlayLink(title: title, kind: kind, route: route, highlighted: highlighted)
            }
        }
    }
}

// MARK: - Connections preview

/// 4×4 pills. Solved groups fill whole rows in their colour, in the order
/// they were solved; the rest stay grey.
struct ConnectionsPreview: View {
    let groups: [ConnectionsGroup]
    let solvedGroups: [Int]

    var body: some View {
        VStack(spacing: 5) {
            ForEach(0..<4, id: \.self) { row in
                HStack(spacing: 5) {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(color(row: row) ?? Color.segmentTrack)
                            .frame(maxWidth: .infinity)
                            .frame(height: 16)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(solvedGroups.count) of 4 groups solved")
    }

    private func color(row: Int) -> Color? {
        guard row < solvedGroups.count, solvedGroups[row] < groups.count else { return nil }
        return ConnectionsPalette.color(difficulty: groups[solvedGroups[row]].difficulty)
    }
}

enum ConnectionsPalette {
    /// Difficulty 1 (easiest) … 4 (trickiest).
    static func color(difficulty: Int) -> Color {
        switch difficulty {
        case 1: .sunny
        case 2: .success
        case 3: .aqua
        default: .connPurple
        }
    }
}

// MARK: - Word Cookies preview

/// The game's tile pan in miniature: one empty box per letter, spaced evenly
/// round a circle with the first at the top, like `center(of:)` in
/// WordCookiesView. No letters, so it never spoils a word.
struct WordCookiesPreview: View {
    let puzzle: WordCookiesPuzzle
    let saved: GameResult?
    /// Width and height of the circle the boxes sit on.
    var side: CGFloat = 92

    var body: some View {
        let count = max(1, puzzle.letters.count)
        // Boxes shrink a little when there are many letters, so neighbours never touch.
        let box = min(24, side * 0.26)
        let radius = (side - box) / 2
        ZStack {
            ForEach(0..<count, id: \.self) { index in
                let angle = 2 * Double.pi * Double(index) / Double(count) - Double.pi / 2
                RoundedRectangle(cornerRadius: box * 0.28, style: .continuous)
                    .fill(Color.segmentTrack)
                    .frame(width: box, height: box)
                    .offset(x: radius * cos(angle), y: radius * sin(angle))
            }
        }
        .frame(width: side, height: side)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(foundLabel)
    }

    /// Progress for VoiceOver, from the saved game.
    private var foundLabel: String {
        let game = WordCookiesGame(puzzle: puzzle, restoring: saved)
        return "\(game.foundWords.count) of \(game.rows.count) words found"
    }
}

// MARK: - Crossword preview

/// The real 5×5 grid shape. White squares turn aqua once it's solved.
struct CrosswordPreview: View {
    let solution: [String]
    let completed: Bool
    /// Side of one square.
    var cell: CGFloat = 19

    var body: some View {
        let black = GameRules.blackSquares(solution)
        VStack(spacing: 0) {
            ForEach(black.indices, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(black[r].indices, id: \.self) { c in
                        Rectangle()
                            .fill(black[r][c] ? Color(light: 0x1F1B4D, dark: 0x120F32)
                                              : (completed ? Color.aqua.opacity(0.35) : Color(light: 0xFFFFFF, dark: 0x2A2566)))
                            .frame(width: cell, height: cell)
                            .overlay(Rectangle().strokeBorder(Color(light: 0xD1C9BC, dark: 0x3E3880), lineWidth: 0.5))
                    }
                }
            }
        }
        .overlay(Rectangle().strokeBorder(Color(light: 0xC7C0B2, dark: 0x3E3880)))
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(completed ? "Crossword solved" : "5 by 5 crossword")
    }
}

// MARK: - Vocab chips

struct VocabChip: View {
    let term: String
    let isReview: Bool

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(isReview ? Color.aquaText : Color.flameText)
                .frame(width: 6, height: 6)
            Text(term).textStyle(.bodyMedium)
        }
        .foregroundStyle(isReview ? Color.chipReviewText : Color.chipNewText)
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(isReview ? Color.chipReviewBg : Color.chipNewBg,
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder((isReview ? Color.aqua : Color.flame).opacity(0.35))
        }
        .accessibilityLabel("\(term), \(isReview ? "review" : "new")")
    }
}
