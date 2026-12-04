//
//  InfoSheet.swift
//  FluentIsh
//
//  Shared sheet pieces: the round close button and the level progress sheet.
//  (The per-game info sheet was removed: each game explains itself.)
//

import SwiftUI

/// Round "×" used on sheets and modals.
struct CloseButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.inkMuted)
                .frame(width: 32, height: 32)
                .overlay(Circle().strokeBorder(Color.hairline, lineWidth: 1.5))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
    }
}

// MARK: - Level progress

/// Tapping the 🇪🇸 B1 pill: how far to the next CEFR level.
struct LevelProgressSheet: View {
    let flag: String
    let level: ProgressRules.LevelInfo

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("\(flag) Level \(level.name)")
                    .font(.fraunces(20, 700))
                    .foregroundStyle(Color.ink)
                Spacer()
                CloseButton { dismiss() }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(level.nextName.map { "\(level.xpToNext.formatted()) XP to \($0)" } ?? "Top level reached. ¡Felicidades!")
                    .font(.jakarta(14, 800))
                    .foregroundStyle(Color.flame)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.segmentTrack)
                        Capsule()
                            .fill(LinearGradient(colors: [.aqua, .connPurple, .flame], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(8, geo.size.width * min(1, level.fraction)))
                    }
                }
                .frame(height: 9)
                HStack {
                    Text("\(level.xp.formatted()) XP")
                    Spacer()
                    if let next = level.nextFloor { Text("\(next.formatted()) XP") }
                }
                .font(.jakarta(11, 600))
                .foregroundStyle(Color.inkMuted)
            }
            .accessibilityElement(children: .combine)

            Button("Got it") { dismiss() }
                .buttonStyle(.tactile(.secondary, fullWidth: true))
        }
        .padding(24)
        .presentationDetents([.height(250)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.modal)
        .presentationCornerRadius(28)
    }
}
