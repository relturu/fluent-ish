//
//  DemoService.swift
//  FluentIsh
//
//  The Firestore side of demo mode (docs/plan.md "Demo mode"). Two things,
//  both on the signed-in user's own documents (the security rules allow
//  exactly that, so no backend change):
//
//  - `reset`: delete the user's profile, progress, Word Log, daily logs and
//    friends. The profile listener then sees no user and RootView goes back
//    to onboarding by itself.
//  - `loadDemo`: replace all of that with DemoData (Sofía, every language).
//    The old Word Log, logs and friends are cleared first, then the new data
//    goes in as ONE batch (all or nothing). The profile and progress
//    documents are only overwritten, never deleted, so the app never flashes
//    onboarding between the wipe and the write.
//
//  Firestore doesn't delete subcollections along with their parent, so each
//  one is listed and deleted in chunks (a batch holds at most 500 writes).
//
//  DEBUG: launch with `-demo reset`, `-demo full` or `-demo es|fr|it|pt`
//  (the active language) to run these without any UI. Results print with 🎭.
//

import Foundation
import FirebaseFirestore

final class DemoService {
    private let db = Firestore.firestore()

    /// Deleted in chunks of this many documents (Firestore's limit is 500).
    private let chunkSize = 400

    /// What a user owns under users/{uid}.
    private static let subcollections = ["wordProgress", "dailyLog", "friends", "progress"]

    // MARK: Reset

    /// Back to square one: nothing left, so the app shows onboarding.
    func reset(uid: String) async throws {
        for name in Self.subcollections {
            try await deleteAll(in: "users/\(uid)/\(name)")
        }
        try await db.document("users/\(uid)").delete()
    }

    // MARK: Demo

    /// Replaces the user's data with the demo, active in `language`.
    func loadDemo(uid: String, language: LearningLanguage, today: String) async throws {
        let demo = DemoData.fullDemo(active: language, wordsByLanguage: try await allWords(), today: today)

        // Old Word Log, logs and friends go first. Progress and the profile
        // stay, and are overwritten below, so the app stays on the tabs.
        for name in ["wordProgress", "dailyLog", "friends"] {
            try await deleteAll(in: "users/\(uid)/\(name)")
        }

        let batch = db.batch()
        try batch.setData(from: demo.user, forDocument: db.document("users/\(uid)"))
        for bundle in demo.bundles {
            try batch.setData(from: bundle.progress,
                              forDocument: db.document("users/\(uid)/progress/\(bundle.progress.language)"))
            for entry in bundle.wordProgress {
                try batch.setData(from: entry, forDocument: db.document("users/\(uid)/wordProgress/\(entry.wordId)"))
            }
            for log in bundle.dailyLogs {
                let id = FirestoreService.dayDocId(log.language, log.date)
                try batch.setData(from: log, forDocument: db.document("users/\(uid)/dailyLog/\(id)"))
            }
        }
        let now = Date()
        for friendId in demo.friendIds {
            try batch.setData(from: Friend(friendId: friendId, status: "accepted", since: now),
                              forDocument: db.document("users/\(uid)/friends/\(friendId)"))
        }
        try await batch.commit()
    }

    // MARK: Helpers

    /// Every word of every language, for the demo Word Logs.
    private func allWords() async throws -> [LearningLanguage: [Word]] {
        var result: [LearningLanguage: [Word]] = [:]
        for language in LearningLanguage.allCases {
            result[language] = try await db.collection("words")
                .whereField("language", isEqualTo: language.rawValue)
                .getDocuments()
                .documents.map { try $0.data(as: Word.self) }
        }
        return result
    }

    /// Deletes every document in a collection, a chunk at a time.
    private func deleteAll(in path: String) async throws {
        while true {
            let snapshot = try await db.collection(path).limit(to: chunkSize).getDocuments()
            if snapshot.documents.isEmpty { return }
            let batch = db.batch()
            snapshot.documents.forEach { batch.deleteDocument($0.reference) }
            try await batch.commit()
        }
    }
}

#if DEBUG
extension DemoService {
    /// `-demo reset | full | es | fr | it | pt` on the launch arguments.
    static func runLaunchFlag(uid: String?, today: String) async {
        guard let flag = UserDefaults.standard.string(forKey: "demo"), let uid else { return }
        let service = DemoService()
        do {
            if flag == "reset" {
                try await service.reset(uid: uid)
                print("🎭 -demo reset: deleted everything for \(uid); the app should show onboarding")
            } else {
                let language = LearningLanguage.supported(flag == "full" ? "es" : flag) ?? .spanish
                try await service.loadDemo(uid: uid, language: language, today: today)
                print("🎭 -demo \(flag): loaded the demo for \(uid), active language \(language.rawValue)")
            }
        } catch {
            print("🎭 -demo \(flag) failed: \(error)")
        }
    }
}
#endif
