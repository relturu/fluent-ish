//
//  ProgressTabView.swift
//  FluentIsh
//
//  Progress tab: Player Stats, This Week (XP chart) and Word Log.
//  Ported from design/ai-studio/src/pages/Page01Progress.tsx (whole file);
//  design: docs/design_screenshots/progress-1.png, progress-2.png.
//  (Named ProgressTabView so it doesn't clash with SwiftUI's ProgressView.)
//
//  Where the data comes from:
//  - Player Stats: appState.progress (live), appState.level, appState.streak
//  - This Week:    service.recentLogs (last 8 weeks of dailyLogs), xpEarned per day
//  - Word Log:     service.allWordProgress + service.words
//
//  What changed from the mockup (plan.md wins):
//  - Levels count words you know: "12 / 15 words → Level 4" (changed Dec 4)
//  - Two stats only, Streak and Words (recall % removed Dec 4)
//  - The Quest Path heatmap became a weekly XP line chart you swipe through (Dec 4)
//  - The Word Log lists the user's own words, not a fixed vocab list
//

import SwiftUI
import Charts

struct ProgressTabView: View {
    @Environment(AppState.self) private var appState
    @State private var model = ProgressModel()

    @State private var showRules = false
    @State private var showLevel = false
    @State private var celebration: String?
    @State private var weekPage = ProgressTabRules.chartWeeks - 1   // this week
    @State private var selectedWeekday: String?
    @State private var category = ProgressTabRules.allCategory
    @State private var search = ""
    @State private var wordPage = 0

    var body: some View {
        TabPage(title: "Progress", spacing: 24) {
            HStack(spacing: 12) {
                PillButton(title: "Rules") { showRules = true }
                AppStreakIndicator { celebrateStreak() }
            }
        } content: {
            if let error = appState.errorMessage {
                Text(error).textStyle(.body).foregroundStyle(Color.coral)
            }
            playerStats
            weeklyChart
            wordLog
        }
        // A new search or chip starts again from the first page.
        .onChange(of: search) { wordPage = 0 }
        .onChange(of: category) { wordPage = 0 }
        .sheet(isPresented: $showRules) { ProgressRulesSheet() }
        .sheet(isPresented: $showLevel) {
            LevelProgressSheet(flag: appState.targetLanguage.flag, level: appState.level)
        }
        .overlay {
            if let celebration {
                CelebrationOverlay(message: celebration) { self.celebration = nil }
            }
        }
        // The logs and word list aren't live listeners, so reload them when
        // anything that changes them changes (XP, words learned, minutes).
        .task(id: reloadKey) { await load() }
    }

    private var reloadKey: String {
        "\(appState.uid ?? "")|\(appState.language)|\(appState.today)|\(appState.progress?.xp ?? -1)|\(appState.progress?.wordsLearned ?? -1)|\(appState.todayLog?.minutesSpent ?? 0)|\(appState.contentVersion)"
    }

    private func load() async {
        guard let uid = appState.uid else { return }
        await model.load(uid: uid, language: appState.language, today: appState.today, service: appState.service)
    }

    private func celebrateStreak() {
        let days = appState.streak
        guard days > 0 else { return }
        Haptics.success()
        celebration = appState.targetLanguage.streakMessage(days: days)
    }

    // MARK: 1. Player Stats  (Page01Progress.tsx lines 117–213)

    private var playerStats: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Player Stats").textStyle(.h2).foregroundStyle(Color.ink)
                Spacer()
                Button { showLevel = true } label: {
                    Text("Level \(appState.level.name)".uppercased())
                        .font(.jakarta(11, 800))
                        .tracking(0.6)
                        .foregroundStyle(Color.connPurple)
                        .padding(.horizontal, 10).padding(.vertical, 3)
                        .background(Color.connPurple.opacity(0.15), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.connPurple.opacity(0.3)))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Level \(appState.level.name). Show level progress")
            }

            // XP bar: tap for the level sheet, like the mockup.
            Button { showLevel = true } label: { xpBar }
                .buttonStyle(.plain)

            // Two numbers: am I showing up (streak), am I learning (words).
            HStack(spacing: 10) {
                Button { celebrateStreak() } label: {
                    StatCard(value: "\(appState.streak)", label: "Day streak", color: .flame, icon: "flame.fill")
                }
                .buttonStyle(.plain)
                Button { showLevel = true } label: {
                    StatCard(value: "\(appState.progress?.wordsLearned ?? 0)", label: "Words known",
                             color: .aqua, icon: "book.fill")
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
        }
    }

    private var xpBar: some View {
        let level = appState.level
        return VStack(spacing: 6) {
            HStack {
                Text("LEVEL").font(.jakarta(11, 700)).foregroundStyle(Color.ink.opacity(0.75))
                Spacer()
                Text(ProgressTabRules.levelLabel(level))
                    .font(.jakarta(11, 800))
                    .monospacedDigit()
                    .foregroundStyle(Color.connPurple)
                    .contentTransition(.numericText())
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.ink.opacity(0.1))
                    Capsule()
                        .fill(Color.flame)
                        .padding(2)
                        .frame(width: max(10, geo.size.width * min(1, max(0, level.fraction))))
                }
            }
            .frame(height: 10)
            .animation(.easeOut(duration: 0.3), value: level.words)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Level progress: \(ProgressTabRules.levelLabel(level))")
        .accessibilityHint("Shows level progress")
    }

    // MARK: 2. This Week (replaced the Quest Path, Dec 4)

    private var weeklyChart: some View {
        let weeks = ProgressTabRules.weeks(today: appState.today, logs: model.logs)
        let page = min(max(0, weekPage), weeks.count - 1)
        let week = weeks[page]
        return VStack(alignment: .leading, spacing: 12) {
            Text("This Week").textStyle(.h2).foregroundStyle(Color.ink)

            SectionCard {
                switch model.phase {
                case .loading:
                    loadingRow
                case .failed(let message):
                    failedRow(message)
                case .loaded:
                    HStack {
                        weekArrow("chevron.left", label: "Previous week", enabled: page > 0) { weekPage = page - 1 }
                        Spacer()
                        VStack(spacing: 2) {
                            Text(page == weeks.count - 1 ? "This week" : week.label)
                                .font(.jakarta(13, 800)).foregroundStyle(Color.ink)
                            Text("\(week.totalXP) XP")
                                .font(.jakarta(11, 700)).foregroundStyle(Color.flame)
                                .monospacedDigit()
                        }
                        Spacer()
                        weekArrow("chevron.right", label: "Next week", enabled: page < weeks.count - 1) { weekPage = page + 1 }
                    }

                    TabView(selection: $weekPage) {
                        ForEach(Array(weeks.enumerated()), id: \.element.id) { index, week in
                            WeekLine(week: week, selectedWeekday: $selectedWeekday)
                                .tag(index)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .frame(height: 170)
                    .onChange(of: weekPage) { selectedWeekday = nil }

                    Text(dayDetail(week))
                        .font(.jakarta(12, 600))
                        .foregroundStyle(Color.inkMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 8)
                        .overlay(alignment: .top) { Rectangle().fill(Color.hairline).frame(height: 1) }
                }
            }
        }
    }

    /// "Tue · 45 XP · Vocab lesson · 1 game". Today by default on this week;
    /// "Tap a day" on older weeks until a bar is tapped.
    private func dayDetail(_ week: WeekChart) -> String {
        let bar = week.bars.first { $0.weekday == selectedWeekday } ?? week.bars.first(where: \.isToday)
        guard let bar else { return "Swipe for other weeks · tap a day for details" }
        if bar.isFuture { return "\(bar.weekday) · not yet" }
        let name = bar.isToday ? "Today" : bar.weekday
        return "\(name) · \(bar.xp) XP · \(ProgressTabRules.activitySummary(bar.log))"
    }

    private func weekArrow(_ icon: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            withAnimation { action() }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(enabled ? Color.ink.opacity(0.7) : Color.ink.opacity(0.2))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    // MARK: 3. Word Log  (lines 287–364)

    private var wordLog: some View {
        let matches = ProgressTabRules.filter(model.words, category: category, query: search)
        let pages = ProgressTabRules.pageCount(matches.count)
        let page = min(wordPage, pages - 1)
        let shown = ProgressTabRules.page(matches, page: page)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Word Log").textStyle(.h2).foregroundStyle(Color.ink)
                Spacer()
                if model.phase == .loaded {
                    // "words seen", so it doesn't look like it contradicts
                    // "Words" above, which only counts familiar + mastered.
                    Text("\(model.words.count) words seen")
                        .font(.jakarta(11, 700))
                        .foregroundStyle(Color.inkMuted)
                }
            }

            SectionCard(spacing: 14) {
                switch model.phase {
                case .loading:
                    loadingRow
                case .failed(let message):
                    failedRow(message)
                case .loaded where model.words.isEmpty:
                    EmptyWordLog(mood: .encouraging,
                                 speech: "¡Tu primera lección te espera!",
                                 caption: "Finish a Daily Vocab lesson and your words will show up here.")
                case .loaded:
                    SearchField(text: $search)
                    CategoryChips(categories: ProgressTabRules.categories(in: model.words), selection: $category)
                    StrengthLegend()

                    VStack(spacing: 0) {
                        if shown.isEmpty {
                            EmptyWordLog(mood: .thinking,
                                         speech: "No encontré esa palabra... ¡prueba otra!",
                                         caption: "No matching vocabulary found")
                        } else {
                            ForEach(shown) { entry in
                                WordLogRow(entry: entry)
                                if entry.id != shown.last?.id {
                                    Rectangle().fill(Color.hairline).frame(height: 1)
                                }
                            }
                        }
                    }
                    .padding(.top, 4)
                    .overlay(alignment: .top) { Rectangle().fill(Color.hairline).frame(height: 1) }
                    .id(page)
                    .transition(.opacity)
                    // Swipe sideways for the next / previous page. Only mostly
                    // horizontal drags count, so scrolling the tab still works.
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 30)
                            .onEnded { drag in
                                let dx = drag.translation.width, dy = drag.translation.height
                                guard abs(dx) > 60, abs(dx) > abs(dy) * 2 else { return }
                                goToWordPage(dx < 0 ? page + 1 : page - 1, of: pages)
                            }
                    )

                    if pages > 1 {
                        WordPager(page: page, pages: pages) { goToWordPage($0, of: pages) }
                    }
                }
            }
        }
    }

    private func goToWordPage(_ target: Int, of pages: Int) {
        guard (0..<pages).contains(target) else { return }
        Haptics.tap()
        withAnimation(.easeInOut(duration: 0.2)) { wordPage = target }
    }

    // MARK: Loading / error

    private var loadingRow: some View {
        HStack {
            Spacer()
            ProgressView()   // SwiftUI's spinner (this is why the tab isn't named ProgressView)
            Spacer()
        }
        .frame(minHeight: 80)
    }

    private func failedRow(_ message: String) -> some View {
        VStack(spacing: 10) {
            Text(message).textStyle(.body).foregroundStyle(Color.coral).multilineTextAlignment(.center)
            Button("Try again") { Task { await load() } }
                .buttonStyle(.tactile(.outline, size: .small))
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Pieces

/// White rounded card used by This Week and Word Log (rounded-[22px] border).
private struct SectionCard<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.hairline))
            .shadow(color: Color.indigo.opacity(0.04), radius: 2, y: 1)
    }
}

/// "312 WORDS": one of the three stat boxes.
private struct StatCard: View {
    let value: String
    let label: String
    let color: Color
    var icon: String? = nil

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                if let icon {
                    Image(systemName: icon).font(.system(size: 15, weight: .bold))
                        .shadow(color: color.opacity(0.5), radius: 4)
                }
                Text(value)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .textStyle(.h2)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)

            Text(label.uppercased())
                .font(.jakarta(11, 700))
                .tracking(0.8)
                .foregroundStyle(Color.ink.opacity(0.65))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.hairline))
        .shadow(color: Color.indigo.opacity(0.04), radius: 2, y: 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value)")
    }
}

/// One week as a line, Monday to Sunday: one dot per day, joined so it goes
/// up and down with each day's XP. It stops at today (later days stay empty on
/// the axis). Today's dot is solid orange; tapping a day picks it (purple) for
/// the line of text under the chart.
private struct WeekLine: View {
    let week: WeekChart
    @Binding var selectedWeekday: String?

    /// Days that have happened. A line through the future would claim 0 XP.
    private var visible: [DayBar] { week.bars.filter { !$0.isFuture } }

    var body: some View {
        Chart {
            ForEach(visible) { bar in
                AreaMark(x: .value("Day", bar.weekday), y: .value("XP", bar.xp))
                    .interpolationMethod(.monotone)
                    .foregroundStyle(LinearGradient(colors: [Color.flame.opacity(0.22), Color.flame.opacity(0)],
                                                    startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Day", bar.weekday), y: .value("XP", bar.xp))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(Color.flame)
                PointMark(x: .value("Day", bar.weekday), y: .value("XP", bar.xp))
                    .symbolSize(bar.isToday || bar.weekday == selectedWeekday ? 90 : 45)
                    .foregroundStyle(color(bar))
                    .annotation(position: .top, spacing: 4) {
                        if bar.xp > 0 {
                            Text("\(bar.xp)")
                                .font(.jakarta(9, 700))
                                .foregroundStyle(Color.ink.opacity(0.6))
                        }
                    }
            }
        }
        // All seven days on the axis, even though the line only covers the past ones.
        .chartXScale(domain: week.bars.map(\.weekday))
        .chartYScale(domain: 0...Double(ProgressTabRules.chartMaxXP(week)) * 1.15)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let day = value.as(String.self) {
                        Text(day)
                            .font(.jakarta(10, isToday(day) ? 800 : 600))
                            .foregroundStyle(isToday(day) ? Color.flame : Color.inkMuted)
                    }
                }
            }
        }
        .chartXSelection(value: $selectedWeekday)
        .padding(.horizontal, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(week.label): \(week.totalXP) XP. " +
            visible.map { "\($0.weekday) \($0.xp)" }.joined(separator: ", "))
    }

    private func isToday(_ weekday: String) -> Bool {
        week.bars.first { $0.weekday == weekday }?.isToday ?? false
    }

    private func color(_ bar: DayBar) -> Color {
        if bar.weekday == selectedWeekday { return Color.connPurple }
        return bar.isToday ? Color.flame : Color.flame.opacity(0.7)
    }
}

/// The "Search words..." box.
private struct SearchField: View {
    @Binding var text: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.ink.opacity(0.4))
            TextField("Search words...", text: $text)
                .font(.jakarta(13, 500))
                .foregroundStyle(Color.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($focused)
                .onSubmit { focused = false }           // Search / Return closes the keyboard
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Color.ink.opacity(0.35))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
        .background(Color.canvas, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.ink.opacity(0.15)))
    }
}

/// All · Connector · Café & Dining · … (scrolls sideways).
private struct CategoryChips: View {
    let categories: [String]
    @Binding var selection: String

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(categories, id: \.self) { category in
                    let active = category == selection
                    Button {
                        Haptics.tap()
                        selection = category
                    } label: {
                        Text(category)
                            .font(.jakarta(11, 800))
                            .lineLimit(1)
                            .foregroundStyle(active ? Color.white : Color.ink.opacity(0.75))
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(active ? Color.flame : Color.ink.opacity(0.08),
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .frame(minHeight: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

/// One word: term, category, how well it's known, definition, and 🔊.
private struct WordLogRow: View {
    let entry: WordLogEntry

    var body: some View {
        HStack(spacing: 12) {
            // How well you know it, at a glance: the colour of this bar.
            Capsule()
                .fill(StatusColor.color(entry.status))
                .frame(width: 4)
                .padding(.vertical, 2)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(entry.word.term)
                        .font(.jakarta(14, 800))
                        .foregroundStyle(Color.flame)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(entry.word.category)
                        .font(.jakarta(10, 700))
                        .foregroundStyle(Color.ink.opacity(0.5))
                        .lineLimit(1)
                }
                Text(entry.word.definitionEn)
                    .font(.jakarta(12, 500))
                    .foregroundStyle(Color.ink.opacity(0.75))
                    .lineLimit(1)
            }
            AudioButton(text: entry.word.term)
        }
        .padding(.vertical, 6)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .contain)
    }
}

/// "‹  Page 2 of 4  ›" under the Word Log, plus dots; swiping the list does the same.
private struct WordPager: View {
    let page: Int
    let pages: Int
    let go: (Int) -> Void

    var body: some View {
        HStack {
            arrow("chevron.left", label: "Previous page", target: page - 1)
            Spacer()
            VStack(spacing: 6) {
                Text("Page \(page + 1) of \(pages)")
                    .font(.jakarta(12, 700))
                    .foregroundStyle(Color.ink.opacity(0.75))
                    .monospacedDigit()
                // Dots only while there are few pages; beyond that the text is enough.
                if pages <= 8 {
                    HStack(spacing: 5) {
                        ForEach(0..<pages, id: \.self) { index in
                            Circle()
                                .fill(index == page ? Color.flame : Color.ink.opacity(0.15))
                                .frame(width: 6, height: 6)
                        }
                    }
                    .accessibilityHidden(true)
                }
            }
            Spacer()
            arrow("chevron.right", label: "Next page", target: page + 1)
        }
    }

    private func arrow(_ icon: String, label: String, target: Int) -> some View {
        let enabled = (0..<pages).contains(target)
        return Button { go(target) } label: {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(enabled ? Color.ink.opacity(0.7) : Color.ink.opacity(0.2))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }
}

/// One colour per status: yellow learning, blue familiar, green mastered.
private enum StatusColor {
    static func color(_ status: WordStatus) -> Color {
        switch status {
        case .mastered: .success
        case .familiar: .aqua
        case .learning: .sunny
        case .new: .inkMuted
        }
    }
}

/// The key above the Word Log: one dot per status, in the colour of the bar
/// next to each word.
private struct StrengthLegend: View {
    var body: some View {
        HStack(spacing: 16) {
            ForEach([WordStatus.learning, .familiar, .mastered], id: \.self) { status in
                HStack(spacing: 6) {
                    Circle()
                        .fill(StatusColor.color(status))
                        .frame(width: 10, height: 10)
                    Text(status.rawValue.capitalized)
                        .font(.jakarta(12, 700))
                        .foregroundStyle(Color.ink.opacity(0.85))
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Word colours: yellow is learning, blue is familiar, green is mastered")
    }
}

/// Churro with a speech bubble, for an empty Word Log or a search with no hits.
private struct EmptyWordLog: View {
    let mood: MascotMood
    let speech: String
    let caption: String

    var body: some View {
        VStack(spacing: 6) {
            SpeechBubble(text: speech, style: .light, maxWidth: 240, fontSize: 12)
            MascotView(mood: mood, size: .sm)
            Text(caption)
                .font(.jakarta(12, 600))
                .foregroundStyle(Color.inkMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }
}

// MARK: - Rules sheet

/// The "Rules" pill: the whole system in three lines (simplified Dec 4).
struct ProgressRulesSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("How progress works").font(.fraunces(21, 700)).foregroundStyle(Color.ink)
                    Spacer()
                    CloseButton { dismiss() }
                }

                VStack(alignment: .leading, spacing: 14) {
                    rule("🔥", "Play every day to keep your streak.")
                    rule("📚", "Get a word right 3 times to know it. Words you know raise your level.")
                    rule("⭐", "Every activity earns XP for this week's leaderboard.")
                }

                Button("Got it") { dismiss() }
                    .buttonStyle(.tactile(.secondary, fullWidth: true))
            }
            .padding(24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.modal)
        .presentationCornerRadius(28)
    }

    private func rule(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(icon).font(.system(size: 18))
            Text(text)
                .font(.jakarta(15, 600))
                .foregroundStyle(Color.ink.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
