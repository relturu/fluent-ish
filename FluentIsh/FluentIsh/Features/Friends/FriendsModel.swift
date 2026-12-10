//
//  FriendsModel.swift
//  FluentIsh
//

import Foundation
import Observation

// MARK: - Sample puzzle reactions (local only, nothing is saved yet)

enum PuzzleGame: String, CaseIterable {
    case crossword, connections, wordGuess, wordCookies

    var title: String {
        switch self {
        case .crossword: "Mini Crossword"
        case .connections: "Connections"
        case .wordGuess: "Word Guess"
        case .wordCookies: "Word Cookies"
        }
    }

    var icon: String {
        switch self {
        case .crossword: "square.grid.3x3"
        case .connections: "square.grid.2x2"
        case .wordGuess: "textformat.abc"
        case .wordCookies: "a.circle"
        }
    }
}

struct PuzzleComment: Identifiable, Equatable {
    let id: String
    let authorName: String
    let text: String
    let minutesAgo: Int
    let isMe: Bool

    init(id: String = UUID().uuidString, authorName: String, text: String,
         minutesAgo: Int, isMe: Bool = false) {
        self.id = id
        self.authorName = authorName
        self.text = text
        self.minutesAgo = minutesAgo
        self.isMe = isMe
    }
}

struct PuzzleReaction: Identifiable, Equatable {
    let id: String
    let authorId: String
    let authorName: String
    let authorHandle: String
    let game: PuzzleGame
    /// 1 (easy) to 5 (very hard), as rated by the friend.
    let difficulty: Int
    let hintsUsed: Int
    let note: String?
    let minutesAgo: Int
    var likes: Int
    var likedByMe = false
    var comments: [PuzzleComment]
}

/// "now", "12m", "3h"
func puzzleTimeAgo(_ minutes: Int) -> String {
    if minutes < 1 { return "now" }
    if minutes < 60 { return "\(minutes)m" }
    return "\(minutes / 60)h"
}

extension PuzzleReaction {
    static let samples: [PuzzleReaction] = [
        PuzzleReaction(
            id: "r_elena_crossword",
            authorId: "u_elena", authorName: "Elena Rossi", authorHandle: "elena",
            game: .crossword, difficulty: 3, hintsUsed: 2,
            note: "Spent ages on the down clues 😅",
            minutesAgo: 6, likes: 3,
            comments: [
                PuzzleComment(authorName: "Maya Lin", text: "Same, the down clues were rough!", minutesAgo: 4),
                PuzzleComment(authorName: "Lucas Ferreira", text: "Two hints is still a win 💪", minutesAgo: 2),
            ]),
        PuzzleReaction(
            id: "r_maya_connections",
            authorId: "u_maya", authorName: "Maya Lin", authorHandle: "maya",
            game: .connections, difficulty: 4, hintsUsed: 0,
            note: "That last group tricked me. Finished with one mistake.",
            minutesAgo: 25, likes: 5,
            comments: [
                PuzzleComment(authorName: "Elena Rossi", text: "I haven't dared try this one yet 😬", minutesAgo: 18),
            ]),
        PuzzleReaction(
            id: "r_lucas_cookies",
            authorId: "u_lucas", authorName: "Lucas Ferreira", authorHandle: "lucas",
            game: .wordCookies, difficulty: 2, hintsUsed: 0,
            note: "Found the long word on my first try!",
            minutesAgo: 70, likes: 2,
            comments: []),
        PuzzleReaction(
            id: "r_maya_wordguess",
            authorId: "u_maya", authorName: "Maya Lin", authorHandle: "maya",
            game: .wordGuess, difficulty: 5, hintsUsed: 1,
            note: nil,
            minutesAgo: 130, likes: 1,
            comments: []),
    ]
}

// MARK: - Model

@Observable
final class FriendsModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    enum LeaderboardScope: String, CaseIterable {
        case friends = "Friends"
        case global = "Global"
    }

    private(set) var phase: Phase = .loading
    private(set) var friendIds: Set<String> = []
    private(set) var leaderboardFriendIds: Set<String> = []
    private(set) var leaderboard: [LeaderboardEntry] = []
    private(set) var errorMessage: String?
    /// Sample data for now. Likes and comments only live in memory.
    private(set) var reactions: [PuzzleReaction] = PuzzleReaction.samples
    var leaderboardScope: LeaderboardScope = .friends

    private var loadedKey: String?

    /// `demo` (the user's `demo` flag) swaps the three seeded friends' stale
    /// October XP for believable XP this week (DemoData.fakeFriendEntries).
    /// `contentVersion` goes up when demo mode replaces the user's data.
    func load(uid: String, language: String, today: String, service: FirestoreService, force: Bool = false,
              demo: Bool = false, contentVersion: Int = 0) async {
        let key = "\(uid)|\(language)|\(today)|\(demo)|\(contentVersion)"
        guard force || loadedKey != key else { return }
        phase = .loading
        errorMessage = nil

        do {
            async let friendRequest = service.friends(uid: uid)
            async let leaderboardRequest = service.leaderboard(
                language: language,
                weekId: ProgressRules.weekId(forKey: today) ?? ProgressRules.weekId()
            )

            let fetchedFriends = try await friendRequest
            let leaderboard = try await leaderboardRequest

            let friends = fetchedFriends.filter { $0.status == "accepted" }
            self.friendIds = Set(friends.map(\.friendId))
            self.leaderboardFriendIds = Set(fetchedFriends.map(\.friendId))
            if demo, let learning = LearningLanguage.supported(language) {
                let week = ProgressRules.weekId(forKey: today) ?? ProgressRules.weekId()
                self.leaderboard = DemoData.mergedLeaderboard(
                    real: leaderboard, fake: DemoData.fakeFriendEntries(language: learning, weekId: week))
            } else {
                self.leaderboard = leaderboard
            }
            loadedKey = key
            phase = .loaded
        } catch {
            phase = .failed("Couldn't load Friends: \(error.localizedDescription)")
        }
    }

    func visibleLeaderboard(currentUserId: String) -> [LeaderboardEntry] {
        guard leaderboardScope == .friends else { return leaderboard }
        return leaderboard.filter { $0.userId == currentUserId || leaderboardFriendIds.contains($0.userId) }
    }

    // MARK: Puzzle reactions

    func toggleLike(reactionId: String) {
        guard let index = reactions.firstIndex(where: { $0.id == reactionId }) else { return }
        reactions[index].likedByMe.toggle()
        reactions[index].likes += reactions[index].likedByMe ? 1 : -1
    }

    func addComment(_ text: String, to reactionId: String, authorName: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = reactions.firstIndex(where: { $0.id == reactionId }) else { return }
        reactions[index].comments.append(
            PuzzleComment(authorName: authorName, text: trimmed, minutesAgo: 0, isMe: true))
    }
}
