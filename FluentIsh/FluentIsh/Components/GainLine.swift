//
//  GainLine.swift
//  FluentIsh
//
//  The one line at the end of an activity that says what went up:
//  "+30 XP · 3 new words · 🔥 15 days" (plan.md "Progress simplification").
//  Shown on every recap / end screen. Nothing shows when nothing went up,
//  e.g. a replay; losses are never shown.
//

import SwiftUI

struct GainLine: View {
    let outcome: ActivityOutcome?
    /// False where the screen already shows the XP in a bigger box.
    var showXP = true

    private var summary: String? {
        guard let outcome else { return nil }
        guard !showXP else { return outcome.gainSummary }
        return ProgressRules.gainSummary(xp: 0, newWords: outcome.newWords, strongerWords: outcome.strongerWords,
                                         streak: outcome.streakExtended ? outcome.progress.currentStreak : nil)
    }

    var body: some View {
        if let summary {
            Text(summary)
                .font(.jakarta(13, 800))
                .foregroundStyle(Color.flameText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(Color.flameFill.opacity(0.1), in: Capsule())
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(summary.replacingOccurrences(of: "🔥", with: "streak"))
        }
    }
}
