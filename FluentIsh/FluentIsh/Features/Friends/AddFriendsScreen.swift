//
//  AddFriendSheet.swift
//  FluentIsh
//

import SwiftUI
import FirebaseFirestore

// MARK: - Model

struct UserSearchResult: Identifiable, Equatable {
    let id: String          // user uid
    let displayName: String
    let handle: String

    var initials: String {
        displayName.split(separator: " ").prefix(2).map { String($0.prefix(1)) }.joined().uppercased()
    }
}

@Observable
final class AddFriendModel {
    enum Phase {
        case idle
        case searching
        case results([UserSearchResult])
        case failed(String)
    }

    var query = ""
    private(set) var phase: Phase = .idle
    private(set) var requestedIds: Set<String> = []
    private(set) var sendingIds: Set<String> = []
    private(set) var errorMessage: String?
    /// friendId → status ("pending" | "incoming" | "accepted") for everyone
    /// already in my friends list, read fresh each time the sheet opens.
    private(set) var existingStatus: [String: String] = [:]

    /// The pages that open this sheet only know some of the list (Friends:
    /// accepted only; Settings: as of launch). Re-adding someone already in
    /// it is denied by the rules, so the sheet reads the list itself.
    func loadExisting(currentUid: String, service: FirestoreService) async {
        guard let friends = try? await service.friends(uid: currentUid) else { return }
        existingStatus = Dictionary(friends.map { ($0.friendId, $0.status) },
                                    uniquingKeysWith: { first, _ in first })
    }

    /// Strips whitespace and a leading "@" so "@Jess" and "jess" search the same.
    var normalizedQuery: String {
        var q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.hasPrefix("@") { q.removeFirst() }
        return q
    }

    func search(currentUid: String, service: FirestoreService) async {
        let q = normalizedQuery
        guard !q.isEmpty else { phase = .idle; return }

        // Debounce: the view's .task(id:) cancels this when the query changes.
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }

        phase = .searching
        do {
            let found = try await service.searchUsers(handlePrefix: q)
            guard !Task.isCancelled else { return }
            phase = .results(found.filter { $0.id != currentUid })
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failed("Couldn't search: \(error.localizedDescription)")
        }
    }

    func sendRequest(to user: UserSearchResult, currentUid: String, service: FirestoreService) async -> Bool {
        guard !sendingIds.contains(user.id) else { return false }
        sendingIds.insert(user.id)
        errorMessage = nil
        defer { sendingIds.remove(user.id) }
        do {
            try await service.sendFriendRequest(from: currentUid, to: user.id)
            requestedIds.insert(user.id)
            return true
        } catch {
            errorMessage = "Couldn't send request: \(error.localizedDescription)"
            return false
        }
    }
}

// MARK: - Header button

struct AddFriendButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "person.badge.plus")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color.flameText)
                .frame(width: 44, height: 44)
                .background(Color.flameFill.opacity(0.1), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add friends")
    }
}

// MARK: - Sheet

struct AddFriendSheet: View {
    let currentUid: String
    let friendIds: Set<String>
    let service: FirestoreService
    let onRequestSent: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @State private var model = AddFriendModel()
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Add Friends").textStyle(.h2)
                Spacer()
                Button("Done") { dismiss() }
                    .font(.jakarta(14, 700))
                    .foregroundStyle(Color.flameText)
                    .frame(minHeight: 44)
            }

            searchField

            if let message = model.errorMessage {
                Text(message)
                    .font(.jakarta(12, 600))
                    .foregroundStyle(Color.coralText)
            }

            ScrollView { resultsContent }
                .scrollDismissesKeyboard(.interactively)
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .background(Color.canvas)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .task(id: model.query) {
            await model.search(currentUid: currentUid, service: service)
        }
        .task {
            await model.loadExisting(currentUid: currentUid, service: service)
        }
        .onAppear { searchFocused = true }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.inkMuted)
            TextField("Search by username", text: $model.query)
                .font(.jakarta(15, 500))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($searchFocused)
            if !model.query.isEmpty {
                Button {
                    model.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Color.inkMuted)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, model.query.isEmpty ? 14 : 0)
        .frame(minHeight: 48)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.hairline))
    }

    @ViewBuilder
    private var resultsContent: some View {
        switch model.phase {
        case .idle:
            hint(icon: "at", title: "Find your people",
                 detail: "Type a friend's username to send them a request.")
        case .searching:
            ProgressView().tint(Color.flameText)
                .frame(maxWidth: .infinity, minHeight: 140)
        case .failed(let message):
            hint(icon: "exclamationmark.triangle", title: "Something went wrong", detail: message)
        case .results(let users):
            if users.isEmpty {
                hint(icon: "person.slash", title: "No one found",
                     detail: "Check the spelling of \u{201C}\(model.normalizedQuery)\u{201D} and try again.")
            } else {
                TodayCard {
                    ForEach(users) { user in
                        UserResultRow(
                            user: user,
                            state: rowState(for: user),
                            onAdd: { add(user) }
                        )
                        if user.id != users.last?.id {
                            Rectangle().fill(Color.hairline).frame(height: 1)
                        }
                    }
                }
            }
        }
    }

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

    private func rowState(for user: UserSearchResult) -> UserResultRow.RowState {
        let existing = model.existingStatus[user.id]
        if model.requestedIds.contains(user.id) || existing == "pending" { return .requested }
        // "incoming" shows Friends too until there's an Accept button.
        if friendIds.contains(user.id) || existing != nil { return .friends }
        if model.sendingIds.contains(user.id) { return .sending }
        return .available
    }

    private func add(_ user: UserSearchResult) {
        Task {
            if await model.sendRequest(to: user, currentUid: currentUid, service: service) {
                appState.friendRequestSent()
                onRequestSent()
            }
        }
    }
}

// MARK: - Row

private struct UserResultRow: View {
    enum RowState { case available, sending, requested, friends }

    let user: UserSearchResult
    let state: RowState
    let onAdd: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(user.initials)
                .font(.jakarta(13, 800))
                .foregroundStyle(Color.white)
                .frame(width: 42, height: 42)
                .background(Color.connPurpleFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(user.displayName)
                    .font(.jakarta(14, 700))
                    .foregroundStyle(Color.ink)
                Text("@\(user.handle)")
                    .font(.jakarta(12, 500))
                    .foregroundStyle(Color.inkMuted)
            }
            .lineLimit(1)

            Spacer(minLength: 8)

            switch state {
            case .available:
                Button(action: onAdd) { Label("Add", systemImage: "plus") }
                    .buttonStyle(.tactile(.primary, size: .small))
            case .sending:
                ProgressView().tint(Color.flameText).frame(width: 64)
            case .requested:
                Label("Following", systemImage: "checkmark")
            case .friends:
                Label("Friends", systemImage: "person.2.fill")
                    .font(.jakarta(12, 700))
                    .foregroundStyle(Color.inkMuted)
            }
        }
        .frame(minHeight: 60)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Firestore
// ASSUMPTIONS (adjust to your schema):
//  - users/{uid} documents have lowercase `handle` and `displayName` fields
//  - friends live at users/{uid}/friends/{friendId} with `friendId` and `status`
//    ("accepted" is what FriendsModel already filters on)

extension FirestoreService {
    func searchUsers(handlePrefix: String, limit: Int = 10) async throws -> [UserSearchResult] {
        let snapshot = try await Firestore.firestore().collection("users")
            .whereField("username", isGreaterThanOrEqualTo: handlePrefix)
            .whereField("username", isLessThan: handlePrefix + "\u{f8ff}")
            .order(by: "username")
            .limit(to: limit)
            .getDocuments()

        return snapshot.documents.compactMap { doc in
            let data = doc.data()
            guard let username = data["username"] as? String else { return nil }
            let name = (data["displayName"] as? String) ?? username
            return UserSearchResult(id: doc.documentID, displayName: name, handle: username)
        }
    }

    func sendFriendRequest(from uid: String, to friendId: String) async throws {
        let db = Firestore.firestore()
        let now = FieldValue.serverTimestamp()
        // Two separate writes, not one batch. The rules only let me *create*
        // my "incoming" doc in their list, so if it's already there (e.g. I
        // reset my account, which only clears my own `friends`), writing it
        // again is denied. That means they already have my request: carry on.
        do {
            try await db.document("users/\(friendId)/friends/\(uid)")
                .setData(["friendId": uid, "status": "incoming", "since": now])
        } catch let error as FirestoreErrorCode where error.code == .permissionDenied {
            // Already requested before; their side is fine as it is.
        }
        // `since` matches the Friend model (docs/plan.md); `createdAt` made Friends fail to load.
        try await db.document("users/\(uid)/friends/\(friendId)")
            .setData(["friendId": friendId, "status": "pending", "since": now])
    }
}
