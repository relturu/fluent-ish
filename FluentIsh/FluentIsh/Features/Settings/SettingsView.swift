//
//  SettingsView.swift
//  FluentIsh
//
//  Settings tab, translated from Page04Settings.tsx
//

import SwiftUI

struct SettingsView: View {

    @Environment(AppState.self) private var appState

    // MARK: - Preferences (persisted on device)

    @AppStorage("dailyGoalMinutes") private var dailyGoalMinutes = 10
    @AppStorage("darkMode") private var darkMode = false
    @AppStorage("spanishAudio") private var spanishAudio = true
    @AppStorage(CelebrationSounds.enabledKey) private var soundEffects = true
    @AppStorage("dailyReminder") private var dailyReminder = false
    @AppStorage("dailyReminderMinuteOfDay") private var reminderMinuteOfDay = DailyReminderService.defaultMinuteOfDay

    // MARK: - Local state

    @State private var pendingLanguage: LearningLanguage?
    @State private var savedNotice: String?
    @State private var savedNoticeIsError = false
    @State private var showOnboarding = false
    @State private var confirmDemo = false
    @State private var confirmReset = false
    @State private var demoBusy = false

    // MARK: - Data

    private let goalOptions = [5, 10, 15, 20]

    private var activeLanguage: LearningLanguage { appState.targetLanguage }

    // Darker bottom edges for the chunky buttons
    private let flameEdge = Color.flameFillEdge
    private let aquaEdge = Color.aquaFillEdge
    private let neutralEdge = Color(red: 0.78, green: 0.76, blue: 0.85)

    private var streakDays: Int { appState.streak }
    private var streakCountedToday: Bool { appState.streakCountedToday }
    private var levelLabel: String { appState.level.name }  // shown in the purple pill

    // MARK: - Body

    var body: some View {
        TabPage(title: "Settings", spacing: 16) {
            AppStreakIndicator()
        } content: {

            if let savedNotice {
                HStack {
                    Text(savedNotice)
                        .font(.jakarta(12, 700))
                    Spacer()
                    Image(systemName: savedNoticeIsError ? "exclamationmark.triangle.fill" : "checkmark")
                        .font(.system(size: 12, weight: .heavy))
                }
                .foregroundStyle(Color.white)
                .padding(12)
                .background(savedNoticeIsError ? Color.coralFill : Color.flameFill,
                            in: RoundedRectangle(cornerRadius: 16))
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            profileCard
            dailyGoalCard
            languageCard
            preferencesCard
            demoModeCard
        }
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView(isReplay: true, onClose: { showOnboarding = false })
        }
        .alert("Load demo data?", isPresented: $confirmDemo) {
            Button("Cancel", role: .cancel) {}
            Button("Load Demo", role: .destructive) { runDemo(reset: false) }
        } message: {
            Text("This erases your progress and replaces it with a pre-filled demo account (Sofía), in every language.")
        }
        .alert("Reset to square one?", isPresented: $confirmReset) {
            Button("Cancel", role: .cancel) {}
            Button("Reset Everything", role: .destructive) { runDemo(reset: true) }
        } message: {
            Text("This erases your progress, Word Log and friends, and takes you back to the start of onboarding. It can't be undone.")
        }
        .alert(
            "Switch to \(pendingLanguage?.name ?? "")?",
            isPresented: Binding(
                get: { pendingLanguage != nil },
                set: { if !$0 { pendingLanguage = nil } }
            )
        ) {
            Button("Keep \(activeLanguage.name)", role: .cancel) {
                pendingLanguage = nil
            }
            Button("Switch Language") {
                switchLanguage()
            }
        } message: {
            Text("Your \(activeLanguage.name) progress and streak will be kept. You can switch back any time.")
        }
        .task {
            if dailyReminder { await configureReminder() }
        }
        .onChange(of: reminderMinuteOfDay) { _, _ in
            guard dailyReminder else { return }
            Task { await configureReminder() }
        }
        .onChange(of: dailyGoalMinutes) { _, _ in
            guard dailyReminder else { return }
            Task { await configureReminder() }
        }
    }

    // MARK: - Profile

    private var initials: String {
        let name = appState.firstName
        return name.isEmpty ? "?" : String(name.prefix(2)).uppercased()
    }

    private var profileCard: some View {
        HStack(spacing: 14) {

            Text(initials)
                .font(.jakarta(18, 800))
                .foregroundStyle(Color.white)
                .frame(width: 56, height: 56)
                .background(Color.flameFill, in: RoundedRectangle(cornerRadius: 16))

            VStack(alignment: .leading, spacing: 3) {
                Text(appState.firstName.isEmpty ? "Player" : appState.firstName)
                    .font(.jakarta(18, 800))
                    .foregroundStyle(Color.ink)

                Text("\(activeLanguage.name) · \(streakDays)d streak (\(streakCountedToday ? "Counted Today ✓" : "Pending"))")
                    .font(.jakarta(13, 500))
                    .foregroundStyle(Color.inkMuted)
            }

            Spacer(minLength: 0)

            Text("LEVEL \(levelLabel)".uppercased())
                .font(.jakarta(11, 800))
                .tracking(0.6)
                .foregroundStyle(Color.purpleText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.connPurple.opacity(0.08), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.connPurple.opacity(0.3)))
        }
        .settingsCard()
    }

    // MARK: - Demo mode

    private var demoModeCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Demo Mode")
                .font(.jakarta(22, 800))
                .foregroundStyle(Color.ink)
                .padding(.bottom, 8)

            preferenceRow(
                title: "Demo Account",
                subtitle: "Fill in a streak, Word Log and friends"
            ) {
                demoButton("Load") { confirmDemo = true }
            }

            Divider().overlay(Color.hairline)

            preferenceRow(
                title: "Start From Scratch",
                subtitle: "Erase everything and replay onboarding"
            ) {
                demoButton("Reset") { confirmReset = true }
            }
        }
        .settingsCard()
    }

    private func demoButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if demoBusy {
                    ProgressView()
                } else {
                    Text(title)
                        .font(.jakarta(14, 800))
                        .foregroundStyle(Color.ink)
                }
            }
            .padding(.horizontal, 18)
            .frame(height: 38)
        }
        .buttonStyle(
            ChunkyButtonStyle(
                face: Color.card,
                edge: neutralEdge,
                border: Color.hairline,
                cornerRadius: 14,
                depth: 3
            )
        )
        .disabled(demoBusy)
    }

    /// Resets the account (back to onboarding) or loads the demo (the tabs
    /// update by themselves). Only a failure needs a message here.
    private func runDemo(reset: Bool) {
        demoBusy = true
        Task {
            do {
                if reset { try await appState.resetAccount() } else { try await appState.loadDemo() }
                Haptics.success()
                if !reset { showNotice("Demo account loaded.") }
            } catch {
                Haptics.error()
                showNotice("Couldn't \(reset ? "reset" : "load the demo"): \(error.localizedDescription)", isError: true)
            }
            demoBusy = false
        }
    }

    // MARK: - Daily Goal

    private var dailyGoalCard: some View {
        VStack(alignment: .leading, spacing: 14) {

            HStack(alignment: .firstTextBaseline) {
                Text("Daily Goal")
                    .font(.jakarta(22, 800))
                    .foregroundStyle(Color.ink)
                Spacer()
                Text("\(dailyGoalMinutes) min")
                    .font(.jakarta(13, 800))
                    .foregroundStyle(Color.flameText)
            }

            HStack(spacing: 10) {
                ForEach(goalOptions, id: \.self) { mins in
                    let selected = dailyGoalMinutes == mins
                    Button {
                        Haptics.tap()
                        dailyGoalMinutes = mins
                    } label: {
                        Text("\(mins)m")
                            .font(.jakarta(15, 800))
                            .foregroundStyle(selected ? Color.white : Color.inkMuted)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                    .buttonStyle(
                        ChunkyButtonStyle(
                            face: selected ? Color.flameFill : Color.card,
                            edge: selected ? flameEdge : Color.clear,
                            border: selected ? nil : Color.hairline,
                            cornerRadius: 14,
                            depth: selected ? 4 : 0
                        )
                    )
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .settingsCard()
    }

    // MARK: - Language

    private var languageCard: some View {
        VStack(alignment: .leading, spacing: 14) {

            Text("Language")
                .font(.jakarta(22, 800))
                .foregroundStyle(Color.ink)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2),
                spacing: 10
            ) {
                ForEach(LearningLanguage.allCases) { language in
                    let isCurrent = activeLanguage == language
                    Button {
                        if !isCurrent { pendingLanguage = language }
                    } label: {
                        HStack {
                            Text(language.name)
                                .font(.jakarta(15, isCurrent ? 800 : 600))
                                .foregroundStyle(isCurrent ? Color.ink : Color.inkMuted)
                            Spacer(minLength: 4)
                            Text(isCurrent ? "Active" : language.rawValue.uppercased())
                                .font(.jakarta(12, 800))
                                .foregroundStyle(Color.flameText)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 52)
                        .background(
                            isCurrent ? Color.flameFill.opacity(0.1) : Color.card,
                            in: RoundedRectangle(cornerRadius: 14)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 14)
                                .strokeBorder(isCurrent ? Color.flameFill : Color.hairline, lineWidth: 1)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isCurrent ? .isSelected : [])
                }
            }
        }
        .settingsCard()
    }

    // MARK: - Preferences

    private var preferencesCard: some View {
        VStack(alignment: .leading, spacing: 4) {

            Text("Preferences")
                .font(.jakarta(22, 800))
                .foregroundStyle(Color.ink)
                .padding(.bottom, 8)

            preferenceRow(
                title: "Dark Mode",
                icon: darkMode ? "moon" : "sun.max",
                iconColor: darkMode ? Color.purpleText : Color.flameText
            ) {
                toggleButton(isOn: $darkMode)
            }

            Divider().overlay(Color.hairline)

            preferenceRow(title: "Word Audio") {
                toggleButton(isOn: $spanishAudio, onColor: Color.aquaFill, onEdge: aquaEdge)
            }

            Divider().overlay(Color.hairline)

            preferenceRow(title: "Sound Effects", subtitle: "Chimes in games and exercises") {
                toggleButton(isOn: $soundEffects, onColor: Color.aquaFill, onEdge: aquaEdge)
            }

            Divider().overlay(Color.hairline)

            preferenceRow(
                title: "Daily Reminder",
                subtitle: dailyReminder ? "Daily at \(formattedReminderTime)" : "Choose a time for a daily practice reminder"
            ) {
                reminderToggle
            }
            if dailyReminder {
                DatePicker("Remind me at", selection: reminderTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.compact)
                    .font(.jakarta(14, 600))
                    .tint(Color.aquaText)
                    .padding(.vertical, 8)
            }

            Divider().overlay(Color.hairline)

            preferenceRow(
                title: "Onboarding Tour",
                subtitle: "Revisit setup questions & mascot welcome"
            ) {
                Button {
                    showOnboarding = true
                } label: {
                    Text("Replay")
                        .font(.jakarta(14, 800))
                        .foregroundStyle(Color.ink)
                        .padding(.horizontal, 18)
                        .frame(height: 38)
                }
                .buttonStyle(
                    ChunkyButtonStyle(
                        face: Color.card,
                        edge: neutralEdge,
                        border: Color.hairline,
                        cornerRadius: 14,
                        depth: 3
                    )
                )
            }
        }
        .settingsCard()
    }

    // MARK: - Row helpers

    private func preferenceRow<Trailing: View>(
        title: String,
        subtitle: String? = nil,
        icon: String? = nil,
        iconColor: Color = .flameText,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(spacing: 10) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(iconColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.jakarta(16, 700))
                    .foregroundStyle(Color.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(.jakarta(12, 500))
                        .foregroundStyle(Color.inkMuted)
                }
            }

            Spacer(minLength: 8)

            trailing()
        }
        .padding(.vertical, 12)
    }

    private func toggleButton(
        isOn: Binding<Bool>,
        onColor: Color = Color.flameFill,
        onEdge: Color? = nil
    ) -> some View {
        let on = isOn.wrappedValue
        let edge = onEdge ?? flameEdge

        return Button {
            Haptics.tap()
            isOn.wrappedValue.toggle()
        } label: {
            Text(on ? "On" : "Off")
                .font(.jakarta(14, 800))
                .foregroundStyle(on ? Color.white : Color.ink)
                .frame(minWidth: 52)
                .padding(.horizontal, 10)
                .frame(height: 38)
        }
        .buttonStyle(
            ChunkyButtonStyle(
                face: on ? onColor : Color.card,
                edge: on ? edge : neutralEdge,
                border: on ? nil : Color.hairline,
                cornerRadius: 14,
                depth: 3
            )
        )
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: - Actions

    private var reminderTime: Binding<Date> {
        Binding {
            var components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
            components.hour = reminderMinuteOfDay / 60
            components.minute = reminderMinuteOfDay % 60
            return Calendar.current.date(from: components) ?? Date()
        } set: { date in
            let components = Calendar.current.dateComponents([.hour, .minute], from: date)
            guard let hour = components.hour, let minute = components.minute else { return }
            reminderMinuteOfDay = hour * 60 + minute
        }
    }

    private var formattedReminderTime: String {
        let date = reminderTime.wrappedValue
        return date.formatted(date: .omitted, time: .shortened)
    }

    private var reminderToggle: some View {
        Button {
            Haptics.tap()
            if dailyReminder {
                dailyReminder = false
                DailyReminderService.cancel()
                showNotice("Daily reminder turned off.")
            } else {
                Task { await configureReminder() }
            }
        } label: {
            Text(dailyReminder ? "On" : "Off")
                .font(.jakarta(14, 800))
                .foregroundStyle(dailyReminder ? Color.white : Color.ink)
                .frame(minWidth: 52)
                .padding(.horizontal, 10)
                .frame(height: 38)
        }
        .buttonStyle(
            ChunkyButtonStyle(
                face: dailyReminder ? Color.aquaFill : Color.card,
                edge: dailyReminder ? aquaEdge : neutralEdge,
                border: dailyReminder ? nil : Color.hairline,
                cornerRadius: 14,
                depth: 3
            )
        )
        .accessibilityAddTraits(dailyReminder ? .isSelected : [])
    }

    private func configureReminder() async {
        do {
            try await DailyReminderService.schedule(
                hour: reminderMinuteOfDay / 60,
                minute: reminderMinuteOfDay % 60,
                dailyGoalMinutes: dailyGoalMinutes
            )
            dailyReminder = true
            showNotice("Daily reminder set for \(formattedReminderTime).")
        } catch {
            DailyReminderService.cancel()
            dailyReminder = false
            showNotice("Couldn't enable daily reminder: \(error.localizedDescription)", isError: true)
        }
    }

    private func switchLanguage() {
        guard let language = pendingLanguage else { return }
        pendingLanguage = nil
        Task {
            do {
                try await appState.switchLanguage(to: language.rawValue)
                showNotice(SettingsChoices.switchNotice(language: language.name))
            } catch {
                showNotice("Couldn't switch languages: \(error.localizedDescription)", isError: true)
            }
        }
    }

    private func showNotice(_ message: String, isError: Bool = false) {
        withAnimation {
            savedNotice = message
            savedNoticeIsError = isError
        }
        Task {
            try? await Task.sleep(for: .seconds(3))
            withAnimation {
                if savedNotice == message {
                    savedNotice = nil
                    savedNoticeIsError = false
                }
            }
        }
    }
}

// MARK: - Card styling

private extension View {
    func settingsCard() -> some View {
        self
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.hairline, lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.04), radius: 8, y: 2)
    }
}
