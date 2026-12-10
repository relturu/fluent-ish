//
//  FriendListSheet.swift
//  FluentIsh
//
//  Who's behind the Following / Followers numbers on the Settings profile
//  card. Opens on whichever number was tapped; the switch at the top flips
//  between the two lists. Read-only (no Accept or Unfollow yet).
//

import SwiftUI

/// One person in the lists, read from `users/{id}` (FirestoreService.profiles).
struct FriendProfile: Identifiable, Equatable {
    let id: String
    let displayName: String
    let handle: String
    let initials: String?
    let avatarColor: String?

    var shownInitials: String {
        if let initials, !initials.isEmpty { return initials }
        return displayName.split(separator: " ").prefix(2).map { String($0.prefix(1)) }.joined().uppercased()
    }
}

struct FriendListSheet: View {
    enum Tab: String, CaseIterable, Identifiable {
        case following = "Following"
        case followers = "Followers"
        var id: String { rawValue }
    }

    @State var tab: Tab
    let followingIds: [String]
    let followerIds: [String]
    /// IDs with status "accepted": they appear in both lists, marked Friends.
    let friendIds: Set<String>
    let service: FirestoreService

    @Environment(\.dismiss) private var dismiss
    @State private var profiles: [FriendProfile] = []
    @State private var loading = true
    @State private var failed = false

    private var shown: [FriendProfile] {
        let ids = Set(tab == .following ? followingIds : followerIds)
        return profiles.filter { ids.contains($0.id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Friends").textStyle(.h2)
                Spacer()
                Button("Done") { dismiss() }
                    .font(.jakarta(14, 700))
                    .foregroundStyle(Color.flameText)
                    .frame(minHeight: 44)
            }

            tabSwitch

            ScrollView { listContent }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .background(Color.canvas)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .task { await load() }
    }

    // Same pill switch as the leaderboard's Friends / Global.
    private var tabSwitch: some View {
        HStack(spacing: 3) {
            ForEach(Tab.allCases) { option in
                Button {
                    Haptics.tap()
                    tab = option
                } label: {
                    Text("\(option.rawValue) · \(count(for: option))")
                        .font(.jakarta(12, 700))
                        .foregroundStyle(tab == option ? Color.white : Color.inkMuted)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 40)
                        .background {
                            if tab == option {
                                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.flameFill)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tab == option ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Color.segmentTrack, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func count(for option: Tab) -> Int {
        option == .following ? followingIds.count : followerIds.count
    }

    @ViewBuilder
    private var listContent: some View {
        if loading {
            ProgressView().tint(Color.flameText)
                .frame(maxWidth: .infinity, minHeight: 140)
        } else if failed {
            hint(icon: "exclamationmark.triangle", title: "Couldn't load your friends",
                 detail: "Check your connection and open this again.")
        } else if shown.isEmpty {
            switch tab {
            case .following:
                hint(icon: "person.badge.plus", title: "Not following anyone yet",
                     detail: "Use Add Friends to find people by username.")
            case .followers:
                hint(icon: "person.2", title: "No followers yet",
                     detail: "When someone adds you, they'll show up here.")
            }
        } else {
            TodayCard {
                ForEach(shown) { person in
                    FriendListRow(person: person, isFriend: friendIds.contains(person.id))
                    if person.id != shown.last?.id {
                        Rectangle().fill(Color.hairline).frame(height: 1)
                    }
                }
            }
            .padding(.bottom, 20)
        }
    }

    // Same empty/error hint as the Add Friends sheet.
    private func hint(icon: String, title: String, detail: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(Color.flameText)
            Text(title).font(.jakarta(16, 800)).foregroundStyle(Color.ink)
            Text(detail)
                .font(.jakarta(13, 500))
                .foregroundStyle(Color.inkMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .padding(.horizontal, 12)
    }

    /// Both lists' profiles in one go, so switching tabs is instant.
    private func load() async {
        let ids = Array(Set(followingIds + followerIds))
        do {
            profiles = try await service.profiles(ids: ids)
        } catch {
            failed = true
        }
        loading = false
    }
}

private struct FriendListRow: View {
    let person: FriendProfile
    let isFriend: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(person.shownInitials)
                .font(.jakarta(13, 800))
                .foregroundStyle(Color.white)
                .frame(width: 42, height: 42)
                .background(person.avatarColor.map { Color(hexString: $0) } ?? Color.connPurpleFill,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(person.displayName)
                    .font(.jakarta(14, 700))
                    .foregroundStyle(Color.ink)
                Text("@\(person.handle)")
                    .font(.jakarta(12, 500))
                    .foregroundStyle(Color.inkMuted)
            }
            .lineLimit(1)

            Spacer(minLength: 8)

            if isFriend {
                Label("Friends", systemImage: "person.2.fill")
                    .font(.jakarta(12, 700))
                    .foregroundStyle(Color.inkMuted)
            }
        }
        .frame(minHeight: 60)
        .accessibilityElement(children: .combine)
    }
}
