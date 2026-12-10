//
//  FriendsView.swift
//  FluentIsh
//

import SwiftUI

struct FriendsView: View {
    @Environment(AppState.self) private var appState
    @State private var model = FriendsModel()
    @State private var showAddFriend = false

    private var currentName: String {
        appState.firstName.isEmpty ? "You" : appState.firstName
    }

    var body: some View {
        TabPage(title: "Friends", spacing: 24) {
            HStack(spacing: 10) {
                AddFriendButton { showAddFriend = true }
                AppStreakIndicator()
            }
        } content: {
            content
        }
        .sheet(isPresented: $showAddFriend) {
            if let uid = appState.uid {
                AddFriendSheet(
                    currentUid: uid,
                    friendIds: model.friendIds,
                    service: appState.service,
                    onRequestSent: { Task { await load(force: true) } }
                )
            }
        }
        .task(id: "\(appState.uid ?? "")|\(appState.language)|\(appState.today)|\(appState.contentVersion)") { await load() }
        .refreshable { await load(force: true) }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            ProgressView("Loading Friends…")
                .frame(maxWidth: .infinity, minHeight: 220)
                .tint(Color.flameText)
        case .failed(let message):
            TodayCard {
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.jakarta(14, 600))
                    .foregroundStyle(Color.inkMuted)
                Button("Try Again") { Task { await load(force: true) } }
                    .buttonStyle(.tactile(.primary, size: .small))
            }
        case .loaded:
            if let message = model.errorMessage {
                Text(message)
                    .font(.jakarta(12, 600))
                    .foregroundStyle(Color.coralText)
            }

            LeaderboardSection(
                entries: model.visibleLeaderboard(currentUserId: appState.uid ?? ""),
                currentUserId: appState.uid,
                scope: $model.leaderboardScope
            )

            FriendHighlightsSection(
                reactions: model.reactions,
                onLike: { model.toggleLike(reactionId: $0.id) },
                onComment: { reaction, text in
                    model.addComment(text, to: reaction.id, authorName: currentName)
                }
            )
        }
    }

    private func load(force: Bool = false) async {
        guard let uid = appState.uid else { return }
        await model.load(uid: uid, language: appState.language, today: appState.today,
                         service: appState.service, force: force,
                         demo: appState.user?.demo == true, contentVersion: appState.contentVersion)
    }
}

private struct LeaderboardSection: View {
    let entries: [LeaderboardEntry]
    let currentUserId: String?
    @Binding var scope: FriendsModel.LeaderboardScope

    private var podiumEntries: [LeaderboardEntry] { Array(entries.prefix(3)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Leaderboard").textStyle(.h2)
                Spacer()
                Text("WEEKLY CUP")
                    .font(.jakarta(10, 800))
                    .foregroundStyle(Color.flameText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.flameFill.opacity(0.1), in: Capsule())
            }

            HStack(spacing: 3) {
                ForEach(FriendsModel.LeaderboardScope.allCases, id: \.self) { option in
                    Button {
                        scope = option
                    } label: {
                        Text(option.rawValue)
                            .font(.jakarta(12, 700))
                            .foregroundStyle(scope == option ? Color.white : Color.inkMuted)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 40)
                            .background {
                                if scope == option {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.flameFill)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(scope == option ? .isSelected : [])
                }
            }
            .padding(4)
            .background(Color.segmentTrack, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            TodayCard {
                if entries.isEmpty {
                    ContentUnavailableView(
                        "No scores this week",
                        systemImage: "trophy",
                        description: Text("Finish a game or lesson to join the Weekly Cup.")
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                } else {
                    if podiumEntries.count == 1 {
                        PodiumPlayer(entry: podiumEntries[0], rank: 1, isCurrentUser: podiumEntries[0].userId == currentUserId)
                            .frame(maxWidth: .infinity)
                    } else {
                        HStack(alignment: .bottom, spacing: 6) {
                            ForEach(podiumOrder, id: \.self) { rankIndex in
                                let entry = podiumEntries[rankIndex]
                                PodiumPlayer(entry: entry, rank: rankIndex + 1, isCurrentUser: entry.userId == currentUserId)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                    }

                    if entries.count > 3 {
                        Rectangle().fill(Color.hairline).frame(height: 1).padding(.top, 4)
                        ForEach(entries.dropFirst(3)) { entry in
                            let rank = (entries.firstIndex(where: { $0.id == entry.id }) ?? 3) + 1
                            LeaderboardRow(entry: entry, rank: rank, isCurrentUser: entry.userId == currentUserId)
                            if entry.id != entries.last?.id {
                                Rectangle().fill(Color.hairline).frame(height: 1)
                            }
                        }
                    }
                }
            }
        }
    }

    private var podiumOrder: [Int] {
        podiumEntries.count == 3 ? [1, 0, 2] : Array(podiumEntries.indices)
    }
}

private struct PodiumPlayer: View {
    let entry: LeaderboardEntry
    let rank: Int
    let isCurrentUser: Bool

    private var accent: Color {
        switch rank {
        case 1: .sunny
        case 2: Color(light: 0xDCE3EA, dark: 0x49465F)
        default: .flameFill
        }
    }

    private var podiumHeight: CGFloat {
        switch rank {
        case 1: 108
        case 2: 78
        default: 64
        }
    }

    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: "crown.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Color.sunnyText)
                .frame(height: 22)
                .opacity(rank == 1 ? 1 : 0)

            Text(entry.progress.avatarInitials)
                .font(.jakarta(17, 800))
                .foregroundStyle(rank == 2 ? Color.ink : Color.white)
                .frame(width: 56, height: 56)
                .background(accent, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            Text(entry.progress.displayName + (isCurrentUser ? " (You)" : ""))
                .font(.jakarta(12, 700))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity)

            Text("\(entry.progress.weeklyXP) XP")
                .font(.jakarta(12, 700))
                .foregroundStyle(rank == 1 ? Color.flameText : Color.purpleText)
                .lineLimit(1)

            VStack(spacing: 2) {
                Text("\(rank)").font(.jakarta(22, 800))
                Text(rankTitle).font(.jakarta(10, 800))
            }
            .foregroundStyle(rank == 2 ? Color.inkMuted : Color.ink)
            .frame(maxWidth: .infinity)
            .frame(height: podiumHeight)
            .background(accent.opacity(rank == 1 ? 0.9 : 0.7),
                        in: UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Rank \(rank), \(entry.progress.displayName), \(entry.progress.weeklyXP) XP")
    }

    private var rankTitle: String {
        switch rank {
        case 1: "GOLD"
        case 2: "SILVER"
        default: "BRONZE"
        }
    }
}

private struct LeaderboardRow: View {
    let entry: LeaderboardEntry
    let rank: Int
    let isCurrentUser: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.jakarta(13, 800))
                .foregroundStyle(Color.inkMuted)
                .frame(width: 20)
            Text(entry.progress.avatarInitials)
                .font(.jakarta(11, 800))
                .foregroundStyle(Color.ink)
                .frame(width: 36, height: 36)
                .background(Color.segmentTrack, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.progress.displayName + (isCurrentUser ? " (You)" : ""))
                    .font(.jakarta(13, 700))
                    .foregroundStyle(Color.ink)
                Text("Level \(entry.progress.level)")
                    .font(.jakarta(11, 500))
                    .foregroundStyle(Color.inkMuted)
            }
            Spacer(minLength: 4)
            Text("\(entry.progress.weeklyXP) XP")
                .font(.jakarta(13, 800))
                .foregroundStyle(Color.ink)
                .monospacedDigit()
        }
        .frame(minHeight: 52)
    }
}

// MARK: - Friend highlights (reactions to today's puzzles)

private struct FriendHighlightsSection: View {
    let reactions: [PuzzleReaction]
    let onLike: (PuzzleReaction) -> Void
    let onComment: (PuzzleReaction, String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Friend Highlights").textStyle(.h2)
                Text("How your friends rated today's puzzles")
                    .font(.jakarta(13, 500))
                    .foregroundStyle(Color.inkMuted)
            }

            if reactions.isEmpty {
                TodayCard {
                    Text("Your friends' puzzle reactions will show up here.")
                        .font(.jakarta(14, 500))
                        .foregroundStyle(Color.inkMuted)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 12)
                }
            } else {
                ForEach(reactions) { reaction in
                    PuzzleReactionCard(
                        reaction: reaction,
                        onLike: { onLike(reaction) },
                        onComment: { text in onComment(reaction, text) }
                    )
                }
            }
        }
    }
}

private struct PuzzleReactionCard: View {
    let reaction: PuzzleReaction
    let onLike: () -> Void
    let onComment: (String) -> Void

    @State private var showComments = false
    @State private var draft = ""

    private var initials: String {
        reaction.authorName.split(separator: " ").prefix(2).map { String($0.prefix(1)) }.joined()
    }

    private var avatarIndex: Int {
        reaction.authorId.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 3
    }

    private var avatarColor: Color {
        [Color.aqua, .connPurple, .flameFill][avatarIndex]
    }

    private var hintsText: String {
        switch reaction.hintsUsed {
        case 0: "No hints"
        case 1: "1 hint"
        default: "\(reaction.hintsUsed) hints"
        }
    }

    private var trimmedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        TodayCard {
            header
            ratingRow

            if let note = reaction.note, !note.isEmpty {
                Text(note)
                    .font(.jakarta(15, 500))
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Rectangle().fill(Color.hairline).frame(height: 1)
            actions

            if showComments {
                commentsSection
            }
        }
    }

    // MARK: Pieces

    private var header: some View {
        HStack(spacing: 10) {
            Text(initials)
                .font(.jakarta(13, 800))
                .foregroundStyle(avatarIndex == 0 ? Color.ink : Color.white)
                .frame(width: 42, height: 42)
                .background(avatarColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(reaction.authorName)
                    .font(.jakarta(14, 700))
                    .foregroundStyle(Color.ink)
                Text("@\(reaction.authorHandle) · \(puzzleTimeAgo(reaction.minutesAgo))")
                    .font(.jakarta(12, 500))
                    .foregroundStyle(Color.inkMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Label(reaction.game.title, systemImage: reaction.game.icon)
                .font(.jakarta(10, 800))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color.segmentTrack, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private var ratingRow: some View {
        HStack(spacing: 14) {
            HStack(spacing: 6) {
                HStack(spacing: 4) {
                    ForEach(1...5, id: \.self) { step in
                        Circle()
                            .fill(step <= reaction.difficulty ? Color.flameFill : Color.segmentTrack)
                            .frame(width: 9, height: 9)
                    }
                }
                Text("\(reaction.difficulty)/5 difficulty")
                    .font(.jakarta(12, 700))
                    .foregroundStyle(Color.ink)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Difficulty \(reaction.difficulty) out of 5")

            Label(hintsText, systemImage: reaction.hintsUsed == 0 ? "checkmark.circle" : "lightbulb")
                .font(.jakarta(12, 700))
                .foregroundStyle(reaction.hintsUsed == 0 ? Color.purpleText : Color.inkMuted)

            Spacer(minLength: 0)
        }
    }

    private var actions: some View {
        HStack {
            Button(action: onLike) {
                Label("\(reaction.likes)", systemImage: reaction.likedByMe ? "heart.fill" : "heart")
                    .font(.jakarta(13, 700))
                    .foregroundStyle(reaction.likedByMe ? Color.coralText : Color.inkMuted)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(reaction.likedByMe
                                ? "Unlike, \(reaction.likes) likes"
                                : "Like, \(reaction.likes) likes")

            Spacer()

            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showComments.toggle() }
            } label: {
                Label(reaction.comments.isEmpty ? "Comment" : "\(reaction.comments.count)",
                      systemImage: "bubble.left")
                    .font(.jakarta(13, 700))
                    .foregroundStyle(showComments ? Color.flameText : Color.inkMuted)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(showComments ? "Hide comments" : "Show comments")
        }
    }

    private var commentsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(reaction.comments) { comment in
                commentRow(comment)
            }

            HStack(spacing: 8) {
                TextField("Add a comment…", text: $draft)
                    .font(.jakarta(13, 500))
                    .submitLabel(.send)
                    .onSubmit(send)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color.canvas, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.hairline))

                Button(action: send) {
                    Image(systemName: "paperplane.fill")
                }
                .buttonStyle(.tactile(.primary, size: .small))
                .disabled(trimmedDraft.isEmpty)
                .accessibilityLabel("Send comment")
            }
        }
    }

    private func commentRow(_ comment: PuzzleComment) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(String(comment.authorName.prefix(1)))
                .font(.jakarta(11, 800))
                .foregroundStyle(comment.isMe ? Color.white : Color.ink)
                .frame(width: 30, height: 30)
                .background(comment.isMe ? Color.flameFill : Color.segmentTrack,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(comment.isMe ? "You" : comment.authorName)
                        .font(.jakarta(12, 700))
                        .foregroundStyle(Color.ink)
                    Text(puzzleTimeAgo(comment.minutesAgo))
                        .font(.jakarta(11, 500))
                        .foregroundStyle(Color.inkMuted)
                }
                Text(comment.text)
                    .font(.jakarta(13, 500))
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func send() {
        let text = trimmedDraft
        guard !text.isEmpty else { return }
        onComment(text)
        draft = ""
    }
}
