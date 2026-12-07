//
//  HowToPlaySheet.swift
//  FluentIsh
//
//  The How to Play popup for Word Cookies and the exercises. Same layout as
//  ConnectionsView's instructions sheet: a serif title, a one-line intro,
//  icon rows and a "Got it!" button, in a medium sheet with a drag indicator.
//
//  `.howToPlayOnFirstVisit` is the shared rule for when it opens by itself:
//  the first time each game is opened on this phone. After that only the "i"
//  button opens it. All six activities use it; Connections and Mini
//  Crossword draw their own popup, which has the same look. Settings' Reset
//  calls `forgetSeen()` so it shows again.
//

import SwiftUI

struct HowToPlaySheet: View {
    /// One rule: its text and an SF Symbol.
    struct Step: Hashable {
        let text: String
        let icon: String
    }

    let intro: String
    let steps: [Step]

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 18) {

            Text("How to Play")
                .textStyle(.serifTitle)
                .foregroundStyle(Color.ink)

            Text(intro)
                .textStyle(.body)
                .foregroundStyle(Color.inkMuted)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 12) {
                ForEach(steps, id: \.self) { step in
                    Label(step.text, systemImage: step.icon)
                }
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

    // MARK: Seen flags

    /// Every "seen" flag starts with this, e.g. "seenHowToPlay.wordCookies".
    static let seenKeyPrefix = "seenHowToPlay."

    /// Forgets which popups were seen, so each opens by itself again.
    /// Settings' Reset calls this (AppState.clearDeviceSettings).
    static func forgetSeen(in defaults: UserDefaults = .standard) {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(seenKeyPrefix) {
            defaults.removeObject(forKey: key)
        }
    }
}

extension View {
    /// Opens How to Play by itself the first time `game` is opened on this
    /// phone. `skip` holds it back for now (e.g. a finished board) without
    /// counting it as seen. `show` opens the screen's own popup.
    func howToPlayOnFirstVisit(_ game: String, skip: Bool = false,
                               show: @escaping @MainActor () -> Void) -> some View {
        task {
            let key = HowToPlaySheet.seenKeyPrefix + game
            guard !skip, !UserDefaults.standard.bool(forKey: key) else { return }
            // Let the screen finish sliding in: a sheet asked for during the
            // transition can get dropped. Saved only once it really shows.
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            UserDefaults.standard.set(true, forKey: key)
            show()
        }
    }
}

#Preview {
    Text("Game")
        .sheet(isPresented: .constant(true)) {
            HowToPlaySheet(intro: "Find every hidden word using the letters in the circle.",
                           steps: [.init(text: "Drag across the letters to spell a word.", icon: "hand.draw"),
                                   .init(text: "Find every word to win!", icon: "trophy")])
        }
}
