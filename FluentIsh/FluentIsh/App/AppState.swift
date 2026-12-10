//
//  AppState.swift
//  FluentIsh
//
//  The app-wide state every screen can read: who's signed in, their profile
//  and their progress in the current language. Created once in FluentIshApp
//  and passed down with `.environment(appState)`; a view reads it with
//  `@Environment(AppState.self) private var appState`.
//
//  @Observable means SwiftUI redraws any view that read a property when that
//  property changes. Profile and progress use Firestore *snapshot listeners*,
//  so when a game writes new XP (step 5+), the top bar's streak and level
//  update by themselves, on every tab.
//

import Foundation
import Observation
import FirebaseAuth
import FirebaseFirestore

@Observable
final class AppState {
    private(set) var uid: String?
    private(set) var user: AppUser?
    private(set) var progress: LanguageProgress?
    /// Today's `dailyLog/{lang}_{today}`; nil until the first activity today.
    private(set) var todayLog: DailyLog?
    /// Set when sign-in or a listener fails, so the UI can say so.
    private(set) var errorMessage: String?
    /// Goes up after demo mode replaces or deletes the user's data. Tabs that
    /// load their content once (Today, Progress, Friends) reload when it changes.
    private(set) var contentVersion = 0
    /// Goes up after a friend request is sent from either Add Friends sheet,
    /// so Settings (loaded once, since tabs stay alive) refreshes its counts.
    private(set) var friendsVersion = 0

    func friendRequestSent() { friendsVersion += 1 }

    /// True once the first profile and progress snapshots have arrived
    /// (even if the documents don't exist). Until then RootView shows a
    /// splash, so a returning user never sees onboarding flash by.
    var loaded: Bool { userLoaded && progressLoaded }
    /// A signed-in user with no profile or progress yet → onboarding.
    var needsOnboarding: Bool { loaded && (user == nil || progress == nil) }
    private var userLoaded = false
    private var progressLoaded = false

    /// Target language code (es · fr · it · pt).
    var language = "es"
    var targetLanguage: LearningLanguage {
        LearningLanguage.supported(language) ?? .spanish
    }

    @ObservationIgnored private var profileListener: ListenerRegistration?
    @ObservationIgnored private var languageListeners: [ListenerRegistration] = []
    @ObservationIgnored private var observedLanguage: String?
    @ObservationIgnored private var requestedLanguage: String?
    @ObservationIgnored private let db = Firestore.firestore()
    /// All reads and writes go through here (Services/FirestoreService.swift).
    @ObservationIgnored let service = FirestoreService()
    /// Demo mode: reset and pre-filled demo account (Services/DemoService.swift).
    @ObservationIgnored private let demo = DemoService()

    // MARK: Derived values for the top bar

    var today: String { ProgressRules.dayKey() }

    var streak: Int {
        guard let progress else { return 0 }
        return ProgressRules.displayedStreak(current: progress.currentStreak,
                                             lastActiveDate: progress.lastActiveDate, today: today)
    }

    var streakCountedToday: Bool {
        guard let progress else { return false }
        return ProgressRules.countedToday(lastActiveDate: progress.lastActiveDate, today: today)
    }

    var level: ProgressRules.LevelInfo { progress.map(ProgressRules.level(for:)) ?? ProgressRules.level(forWords: 0) }

    /// First name for greetings ("¡Hola, Sofía!").
    var firstName: String {
        user?.displayName.split(separator: " ").first.map(String.init) ?? ""
    }

    // MARK: Startup

    /// Signs in (anonymously, V1) and starts listening to the user's data.
    func start() async {
        #if DEBUG
        // `-freshStart YES`: sign out first, so this launch gets a brand-new
        // anonymous user and onboarding. The old uid's data stays in
        // Firestore, but this device can't get back to it.
        if UserDefaults.standard.bool(forKey: "freshStart") {
            try? Auth.auth().signOut()
            print("🔥 -freshStart: signed out")
        }
        #endif
        do {
            let uid: String
            if let current = Auth.auth().currentUser {
                uid = current.uid
                #if DEBUG
                print("🔥 Already signed in, uid: \(uid)")
                #endif
            } else {
                uid = try await Auth.auth().signInAnonymously().user.uid
                #if DEBUG
                print("🔥 Signed in anonymously, uid: \(uid)")
                #endif
            }
            self.uid = uid
            listen(uid: uid)
        } catch {
            errorMessage = "Couldn't sign in: \(error.localizedDescription)"
            print("🔥 Anonymous sign-in failed: \(error)")
        }
    }

    private func listen(uid: String) {
        profileListener?.remove()
        languageListeners.forEach { $0.remove() }
        observedLanguage = nil
        profileListener = db.document("users/\(uid)").addSnapshotListener { [weak self] snapshot, error in
            guard let self else { return }
            self.handle(snapshot, error, label: "profile") { [weak self] (user: AppUser?) in
                guard let self else { return }
                self.user = user
                self.userLoaded = true
                guard let user else { return }
                guard let targetLanguage = LearningLanguage.supported(user.targetLanguage) else {
                    self.errorMessage = "This account has an unsupported learning language: \(user.targetLanguage)."
                    return
                }
                if let requestedLanguage = self.requestedLanguage {
                    guard targetLanguage.rawValue == requestedLanguage else { return }
                    self.requestedLanguage = nil
                }
                self.listenForLanguage(uid: uid, language: targetLanguage.rawValue)
            }
        }
        listenForLanguage(uid: uid, language: language)
    }

    private func listenForLanguage(uid: String, language: String) {
        guard observedLanguage != language else { return }
        observedLanguage = language
        self.language = language
        progress = nil
        todayLog = nil
        progressLoaded = false
        languageListeners.forEach { $0.remove() }
        languageListeners = [
            db.document("users/\(uid)/progress/\(language)").addSnapshotListener { [weak self] snapshot, error in
                guard let self, self.language == language else { return }
                self.handle(snapshot, error, label: "progress") { [weak self] (progress: LanguageProgress?) in
                    guard let self, self.language == language else { return }
                    self.progress = progress
                    self.progressLoaded = true
                }
            },
            service.dailyLogRef(uid: uid, language: language, day: today).addSnapshotListener { [weak self] snapshot, error in
                guard let self, self.language == language else { return }
                self.handle(snapshot, error, label: "daily log") { [weak self] (log: DailyLog?) in
                    guard let self, self.language == language else { return }
                    self.todayLog = log
                }
            },
        ]
    }

    // MARK: Writes

    /// Saves onboarding answers. The listeners then see the new profile and
    /// RootView switches to the tabs by itself.
    func completeOnboarding(_ choices: OnboardingChoices) async throws {
        guard let uid else { throw FirestoreServiceError.noProgress }
        language = choices.language
        try await service.createProfile(uid: uid,
                                        user: choices.makeUser(uid: uid),
                                        progress: choices.makeProgress(weekId: ProgressRules.weekId()),
                                        friendIds: OnboardingChoices.starterFriends)
        listenForLanguage(uid: uid, language: choices.language)
    }

    // MARK: Demo mode

    /// Device-only answers from onboarding (see OnboardingChoices).
    static let deviceAnswerKeys = ["motivation", "weeklyFrequency", "preferredGames"]

    /// Back to square one: deletes this user's profile, progress, Word Log,
    /// daily logs and friends. The listeners then see no profile and RootView
    /// shows onboarding. Also forgets the onboarding answers kept on the
    /// device and which How to Play popups were seen, and turns the daily
    /// reminder off.
    func resetAccount() async throws {
        guard let uid else { throw FirestoreServiceError.noProgress }
        try await demo.reset(uid: uid)
        clearDeviceSettings()
        contentVersion += 1
    }

    /// Replaces this user's data with the pre-filled demo (every language),
    /// active in the language they're using now. The tabs update by themselves.
    func loadDemo() async throws {
        guard let uid else { throw FirestoreServiceError.noProgress }
        try await demo.loadDemo(uid: uid, language: targetLanguage, today: today)
        errorMessage = nil
        contentVersion += 1
    }

    /// The empty demo: a ready-made account at A1 with no progress, so the
    /// first-launch questions are skipped. Same write as finishing onboarding.
    func startEmptyDemo() async throws {
        try await completeOnboarding(DemoData.emptyChoices)
    }

    private func clearDeviceSettings() {
        Self.deviceAnswerKeys.forEach { UserDefaults.standard.removeObject(forKey: $0) }
        HowToPlaySheet.forgetSeen()
        UserDefaults.standard.set(false, forKey: "dailyReminder")
        DailyReminderService.cancel()
    }

    /// Switches the active target while retaining progress in every language.
    func switchLanguage(to code: String) async throws {
        guard let language = LearningLanguage.supported(code) else {
            throw FirestoreServiceError.unsupportedLanguage(code)
        }
        guard let uid, let user else { throw FirestoreServiceError.noProgress }
        guard language.rawValue != self.language else { return }

        requestedLanguage = language.rawValue
        do {
            try await service.activateLanguage(uid: uid, user: user, language: language.rawValue)
        } catch {
            requestedLanguage = nil
            throw error
        }
        listenForLanguage(uid: uid, language: language.rawValue)
        errorMessage = nil
    }

    /// Finish (or save part of) an activity as the signed-in user. The
    /// listeners above pick up the new XP and streak by themselves. Pass
    /// `words` (right/wrong per word) when finishing, to update the user's
    /// word bank; see FirestoreService.record.
    @discardableResult
    func record(_ activity: ProgressRules.Activity, minutes: Int,
                words: [VocabAnswer] = []) async throws -> ActivityOutcome {
        guard let uid else { throw FirestoreServiceError.noProgress }
        return try await service.record(activity, minutes: minutes, uid: uid, language: language,
                                        today: today, words: words)
    }

    /// Decodes a listener update. A missing document isn't an error: a brand
    /// new user has no profile until onboarding (step 6) creates it.
    private func handle<T: Decodable>(_ snapshot: DocumentSnapshot?, _ error: Error?, label: String,
                                      assign: (T?) -> Void) {
        if let error {
            errorMessage = "Couldn't load your \(label): \(error.localizedDescription)"
            return
        }
        guard let snapshot, snapshot.exists else { assign(nil); return }
        do {
            assign(try snapshot.data(as: T.self))
        } catch {
            errorMessage = "Your \(label) data doesn't match the app: \(error.localizedDescription)"
            print("🔥 Decode \(label) failed: \(error)")
        }
    }
}
