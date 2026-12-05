//
//  Celebrations.swift
//  FluentIsh
//
//  The shared celebrations for every game and exercise (docs/plan.md
//  "Celebrations"). A screen keeps one `Celebrations`, tells it what
//  happened, and adds `.celebrations(_:)` to draw and play it:
//
//      @State private var celebrations = Celebrations()
//      …
//      celebrations.correct()              // a word, a group, a pair…
//      celebrations.wrong()                // resets the streak, soft "bloop"
//      celebrations.finish(perfect: true)  // confetti + dancing Churro
//      …
//      .celebrations(celebrations)
//
//  Level 1 and 2 show a praise pop-up (learning language big, English small)
//  and say the word aloud. Level 3 uses CelebrationOverlay (ConfettiView.swift).
//  The rules (streak of 3, which word) are in Services/CelebrationRules.swift.
//
//  Sounds are made in code (short sine tones), so there are no audio files
//  to license. `CelebrationSounds.isOn` turns all of it off: the Settings
//  switch for it is still to do.
//

import SwiftUI
import AVFoundation

// MARK: - State

/// What one screen is celebrating. The view reads `popup` and `finale`;
/// each new one has a new `id`, so it animates and plays again.
@Observable
final class Celebrations {
    struct Shown: Identifiable, Equatable {
        let id: Int
        let celebration: Celebration
        /// An extra line under the finish's praise, if any.
        var detail: String? = nil
    }

    /// How long the level 1 / 2 pop-ups and the finish stay on screen.
    /// Long enough to read on a slow simulator too.
    static let correctSeconds = 1.5
    static let streakSeconds = 1.8
    static let finishSeconds = 3.8

    /// The level 1 or 2 pop-up on screen, nil once it has gone. It must be
    /// cleared, not just hidden: a hidden one would be rebuilt (and play
    /// again) the next time the screen redraws, e.g. on the next question.
    private(set) var popup: Shown?
    /// The level 3 finish, until its overlay is dismissed.
    private(set) var finale: Shown?
    /// Goes up on every wrong answer, to play the miss sound.
    private(set) var misses = 0

    /// Starts at a random point in the word lists, so games don't all open
    /// with the same praise.
    @ObservationIgnored private var streak = CelebrationStreak(start: Int.random(in: 0..<100))
    @ObservationIgnored private var nextID = 0

    func correct() {
        popup = Shown(id: newID(), celebration: streak.correct())
    }

    func wrong() {
        streak.wrong()
        misses += 1
    }

    /// The activity is done. `perfect` is decided by each game (e.g. Word
    /// Cookies with no hints) and picks "¡Perfecto!" over "¡Lo lograste!".
    /// `detail` is an extra line shown under the praise.
    func finish(perfect: Bool, detail: String? = nil) {
        finale = Shown(id: newID(), celebration: .finish(perfect: perfect), detail: detail)
    }

    func finaleDone() {
        finale = nil
    }

    /// The pop-up `id` has finished. Ignored if a newer one replaced it.
    func popupDone(_ id: Int) {
        if popup?.id == id { popup = nil }
    }

    /// Removes the pop-up straight away, e.g. when the next question opens,
    /// so praise only belongs to the question it was for.
    func clearPopup() {
        popup = nil
    }

    private func newID() -> Int {
        nextID += 1
        return nextID
    }
}

// MARK: - Modifier

extension View {
    /// Draws and plays `celebrations`. `popupHeight` is where the pop-up
    /// sits, as a fraction of the screen's height from the top.
    /// `onFinaleDone` runs when the finish closes (Continue, a tap, or by
    /// itself), e.g. to move on to the results.
    func celebrations(_ celebrations: Celebrations, popupHeight: CGFloat = 0.42,
                      onFinaleDone: @escaping () -> Void = {}) -> some View {
        modifier(CelebrationsModifier(celebrations: celebrations, popupHeight: popupHeight,
                                      onFinaleDone: onFinaleDone))
    }
}

private struct CelebrationsModifier: ViewModifier {
    let celebrations: Celebrations
    let popupHeight: CGFloat
    let onFinaleDone: () -> Void

    /// Optional so previews work without AppState (like AudioButton).
    @Environment(AppState.self) private var appState: AppState?

    private var language: LearningLanguage { appState?.targetLanguage ?? .spanish }

    func body(content: Content) -> some View {
        content
            .overlay {
                if let popup = celebrations.popup {
                    GeometryReader { proxy in
                        PraisePopup(praise: popup.celebration.praise(in: language),
                                    isStreak: popup.celebration.isStreak) {
                            celebrations.popupDone(popup.id)
                        }
                        .id(popup.id)       // a new pop-up starts its animation again
                            .position(x: proxy.size.width / 2, y: proxy.size.height * popupHeight)
                    }
                    .allowsHitTesting(false)
                }
            }
            .overlay {
                if let finale = celebrations.finale {
                    let praise = finale.celebration.praise(in: language)
                    CelebrationOverlay(message: "\(praise.text) · \(praise.en)", detail: finale.detail,
                                       duration: Celebrations.finishSeconds) {
                        celebrations.finaleDone()
                        onFinaleDone()
                    }
                }
            }
            .onChange(of: celebrations.popup) { _, shown in
                guard let shown else { return }
                CelebrationSounds.play(shown.celebration.isStreak ? .streak : .correct)
                CelebrationSounds.say(shown.celebration.praise(in: language), language: language)
            }
            .onChange(of: celebrations.finale) { _, shown in
                guard let shown else { return }
                CelebrationSounds.play(.finish)
                CelebrationSounds.say(shown.celebration.praise(in: language), language: language)
            }
            .onChange(of: celebrations.misses) {
                CelebrationSounds.play(.miss)
            }
            .task { CelebrationSounds.prepare() }
            // A stronger tap for a streak (the games already tap on each answer).
            .sensoryFeedback(.impact(weight: .heavy), trigger: celebrations.popup) { _, shown in
                shown?.celebration.isStreak ?? false
            }
    }
}

private extension Celebration {
    var isStreak: Bool {
        if case .streak = self { true } else { false }
    }
}

// MARK: - Praise pop-up

/// The level 1 / 2 pop-up: the word pops in, holds, then floats up and fades.
/// A streak is bigger and yellow, with sparkles. With Reduce Motion it only
/// fades. Hidden from VoiceOver: the word is said aloud anyway.
struct PraisePopup: View {
    let praise: Praise
    var isStreak = false
    /// Called once it has faded out.
    var onDone: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stage = Stage.hidden

    private enum Stage { case hidden, shown, gone }

    var body: some View {
        let shape = Capsule()
        HStack(spacing: 8) {
            if isStreak { sparkle }
            VStack(spacing: 1) {
                Text(praise.text)
                    .font(.fraunces(isStreak ? 30 : 24, 700))
                    .foregroundStyle(isStreak ? Color.indigo : Color.ink)
                Text(praise.en)
                    .font(.jakarta(isStreak ? 13 : 12, 700))
                    .foregroundStyle(isStreak ? Color.indigo.opacity(0.7) : Color.inkMuted)
            }
            if isStreak { sparkle }
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, isStreak ? 24 : 20)
        .padding(.vertical, isStreak ? 12 : 9)
        .background(isStreak ? Color.sunny : Color.card, in: shape)
        .overlay(shape.strokeBorder(isStreak ? Color.sunnyEdge : Color.flame, lineWidth: 2))
        .shadow(color: (isStreak ? Color.sunny : Color.flame).opacity(0.35), radius: 14, y: 8)
        .scaleEffect(reduceMotion ? 1 : scale)
        .offset(y: reduceMotion ? 0 : offset)
        .opacity(stage == .shown ? 1 : 0)
        .accessibilityHidden(true)
        .task {
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.32, dampingFraction: 0.55)) {
                stage = .shown
            }
            try? await Task.sleep(for: .seconds(isStreak ? Celebrations.streakSeconds : Celebrations.correctSeconds))
            // Removed with the screen (e.g. cleared for the next question):
            // nothing left to do.
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.3)) { stage = .gone } completion: { onDone() }
        }
    }

    private var sparkle: some View {
        Image(systemName: "sparkles")
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(Color.flame)
    }

    private var scale: CGFloat {
        switch stage {
        case .hidden: 0.4
        case .shown: 1
        case .gone: 0.9
        }
    }

    private var offset: CGFloat {
        switch stage {
        case .hidden: 16
        case .shown: 0
        case .gone: -28
        }
    }
}

// MARK: - Sounds

/// Short tones for celebrations, plus the praise word read aloud.
/// Everything here checks `isOn` first.
enum CelebrationSounds {
    /// UserDefaults key. Missing means on. The Settings switch for it is
    /// still to do; until then, `-soundEffectsOn NO` turns it off in DEBUG.
    static let enabledKey = "soundEffectsOn"

    static var isOn: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
    }

    enum Cue: CaseIterable {
        case correct   // two rising notes
        case streak    // three quick rising notes
        case finish    // an arpeggio up to a held chord
        case miss      // two soft falling notes
    }

    /// Starts the audio engine and builds every tone ahead of time. Starting
    /// it on the first right answer can freeze a slow device for a moment,
    /// which used to swallow the first pop-up. Called when a screen opens.
    static func prepare() {
        guard isOn, start() else { return }
        for cue in Cue.allCases { _ = buffer(for: cue) }
    }

    static func play(_ cue: Cue) {
        guard isOn, start(), let buffer = buffer(for: cue) else { return }
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        // The app supports iOS 26 (set with the crossword merge), where the
        // throwing playAudio() doesn't exist yet.
        if !player.isPlaying {
            if #available(iOS 27, *) { try? player.playAudio() } else { player.play() }
        }
    }

    /// Reads the praise word in the learning language's voice, straight away,
    /// so it's heard as the pop-up appears (with the chime underneath).
    static func say(_ praise: Praise, language: LearningLanguage) {
        guard isOn else { return }
        Speech.speak(praise.text, language: language.speechLocale)
    }

    // MARK: Engine

    private static let engine = AVAudioEngine()
    private static let player = AVAudioPlayerNode()
    private static let sampleRate = 44_100.0
    private static let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)
    private static var buffers: [Cue: AVAudioPCMBuffer] = [:]

    /// Starts the engine the first time. false if audio isn't available.
    private static func start() -> Bool {
        if engine.isRunning { return true }
        guard let format else { return false }
        let session = AVAudioSession.sharedInstance()
        // Only if nobody has picked a category yet: `.ambient` mixes with the
        // user's music instead of stopping it, and follows the ringer switch.
        // (plan.md's "Sound in silent mode" item may set `.playback` later;
        // this leaves that alone.)
        if session.category == .soloAmbient {
            try? session.setCategory(.ambient)
        }
        do {
            if !engine.attachedNodes.contains(player) {
                engine.attach(player)
                if #available(iOS 27, *) {
                    try engine.connectNode(player, to: engine.mainMixerNode, format: format)
                } else {
                    engine.connect(player, to: engine.mainMixerNode, format: format)
                }
            }
            try engine.start()
            return true
        } catch {
            return false
        }
    }

    // MARK: Tones

    /// A note: frequency in Hz, when it starts and how long it rings (seconds).
    private struct Note {
        let hz: Double
        let at: Double
        let length: Double
    }

    private static func notes(for cue: Cue) -> (notes: [Note], volume: Double) {
        // C6 1046.5, E6 1318.5, G6 1568, C7 2093; G5 784; C5 523.3, E5 659.3, G5 784
        switch cue {
        case .correct:
            ([Note(hz: 784, at: 0, length: 0.18), Note(hz: 1046.5, at: 0.08, length: 0.3)], 0.22)
        case .streak:
            ([Note(hz: 1046.5, at: 0, length: 0.2), Note(hz: 1318.5, at: 0.07, length: 0.22),
              Note(hz: 1568, at: 0.14, length: 0.4)], 0.22)
        case .finish:
            ([Note(hz: 523.3, at: 0, length: 0.25), Note(hz: 659.3, at: 0.1, length: 0.25),
              Note(hz: 784, at: 0.2, length: 0.25), Note(hz: 1046.5, at: 0.3, length: 0.9),
              Note(hz: 659.3, at: 0.3, length: 0.9), Note(hz: 784, at: 0.3, length: 0.9)], 0.16)
        case .miss:
            ([Note(hz: 330, at: 0, length: 0.14), Note(hz: 247, at: 0.1, length: 0.22)], 0.14)
        }
    }

    /// Mixes the cue's notes into one buffer: a sine with a little of its
    /// octave for a bell-like sound, a 5ms fade-in and an exponential fade-out.
    private static func buffer(for cue: Cue) -> AVAudioPCMBuffer? {
        if let cached = buffers[cue] { return cached }
        guard let format else { return nil }
        let (notes, volume) = notes(for: cue)
        let duration = notes.map { $0.at + $0.length }.max() ?? 0
        let frames = AVAudioFrameCount(duration * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let samples = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        for i in 0..<Int(frames) { samples[i] = 0 }

        for note in notes {
            let first = Int(note.at * sampleRate)
            let count = Int(note.length * sampleRate)
            for j in 0..<count where first + j < Int(frames) {
                let t = Double(j) / sampleRate
                let attack = min(1, t / 0.005)
                let decay = exp(-5 * t / note.length)
                let wave = sin(2 * .pi * note.hz * t) + 0.25 * sin(4 * .pi * note.hz * t)
                samples[first + j] += Float(wave * attack * decay * volume)
            }
        }
        buffers[cue] = buffer
        return buffer
    }
}

// MARK: - Churro peek (preview only)

/// Churro pops up from the bottom corner with the praise, then ducks down.
/// **Not used in any game yet:** it's here to try in the preview first.
struct ChurroPeek: View {
    let praise: Praise
    /// Bump this to make Churro peek.
    let trigger: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var up = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            SpeechBubble(text: praise.text, maxWidth: 140, fontSize: 13)
                .opacity(up ? 1 : 0)
            MascotView(mood: .celebrating, size: .md, idle: false)
        }
        .offset(y: up || reduceMotion ? 0 : 140)
        .opacity(reduceMotion && !up ? 0 : 1)
        .accessibilityHidden(true)
        .task(id: trigger) {
            guard trigger > 0 else { return }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { up = true }
            try? await Task.sleep(for: .seconds(1.4))
            withAnimation(.easeIn(duration: 0.3)) { up = false }
        }
    }
}

// MARK: - Previews

/// Tap the buttons to try every level. "Correct" three times in a row
/// gives a streak; "Wrong" starts the count again.
private struct CelebrationsDemo: View {
    @State private var celebrations = Celebrations()

    var body: some View {
        VStack(spacing: 12) {
            Spacer()
            Button("Correct") { Haptics.success(); celebrations.correct() }
                .buttonStyle(.tactile(.primary, fullWidth: true))
            Button("Wrong") { Haptics.error(); celebrations.wrong() }
                .buttonStyle(.tactile(.outline, fullWidth: true))
            Button("Finish (perfect)") { celebrations.finish(perfect: true) }
                .buttonStyle(.tactile(.secondary, fullWidth: true))
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.canvas)
        .celebrations(celebrations)
    }
}

#Preview("Try it") {
    CelebrationsDemo()
}

#Preview("Pop-ups") {
    VStack(spacing: 40) {
        PraisePopup(praise: Celebration.correct(0).praise(in: .spanish))
        PraisePopup(praise: Celebration.streak(1).praise(in: .spanish), isStreak: true)
        PraisePopup(praise: Celebration.correct(2).praise(in: .french))
        PraisePopup(praise: Celebration.streak(0).praise(in: .portuguese), isStreak: true)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.canvas)
}

/// Churro peek, to decide whether it goes into the games. Tap "Peek".
private struct ChurroPeekDemo: View {
    @State private var peeks = 0

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.canvas.ignoresSafeArea()
            Button("Peek") { peeks += 1 }
                .buttonStyle(.tactile(.primary))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            ChurroPeek(praise: Celebration.streak(peeks).praise(in: .spanish), trigger: peeks)
                .padding(.trailing, 12)
        }
        .clipped()
    }
}

#Preview("Churro peek") {
    ChurroPeekDemo()
}
