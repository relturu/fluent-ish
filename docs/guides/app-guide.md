# Building a screen in Fluent·ish

How to add your screen to the SwiftUI app. Arielle moved the AI Studio design into Xcode and connected Firebase; the screens marked "Coming soon" are yours to build. Who owns what: the handoff table in `docs/plan.md` ("V1 app build").

## 1. Run it

1. Get `GoogleService-Info.plist` from a teammate (privately, the repo is public) and drop it in `FluentIsh/FluentIsh/`. Never commit it.
2. Open `FluentIsh/FluentIsh.xcodeproj`, pick an **iOS 27** simulator (iPhone 17), press ⌘R.
3. ⌘U runs the unit tests. They should all pass before you push.

On first launch the app signs in anonymously and shows onboarding. Your simulator user starts with no history. To give it Sofía's seeded history (streak, words, logs), copy the uid printed after 🔥 in the Xcode console and run `node scripts/demo-user.js <uid>`.

Only one copy of the app can run per simulator: if Xcode says Firestore "Failed to open LevelDB", stop the old run (⌘.) first. A second simulator is the easy way to have a fresh user: Xcode › Window › Devices and Simulators › +.

## 2. Where things live

New files under `FluentIsh/FluentIsh/` are picked up by Xcode automatically (synchronized folders).

| Folder | What's in it |
|---|---|
| `App/` | `AppState` (who's signed in, their profile, progress and today's log), `RootView` (splash → onboarding → tabs), `MainTabView` (custom tab bar) |
| `DesignSystem/` | Colours, fonts, text styles, the 3D button, haptics |
| `Components/` | Shared pieces: top bar, Toto, confetti, speech bubble, option cards, info sheet, filler screens |
| `Features/<Screen>/` | One folder per screen. Put yours here |
| `Services/` | `FirestoreService` (all reads and writes), `ProgressRules` and `GameRules` (pure rules, unit tested), `AzureTranslator` |
| `Models/` | Codable structs that match the Firestore documents exactly |
| `Debug/` | DEBUG-only: style guide, smoke test |
| `FluentIshTests/` | Unit tests (Swift Testing) |

## 3. Replace your filler

| Your screen | File to edit | Reached from | Design |
|---|---|---|---|
| Daily Vocab deck + Session Review (Sean) | `Features/VocabDeck/VocabLessonView.swift`, wired through `TodayDestination` in `Features/Today/TodayView.swift` | Today › Start | the attached Daily Vocab Lesson reference |
| Connections (Jessica) | new `Features/Games/Connections/`, then `TodayDestination` | Today › Connections › Play | [1](../screenshots/design/connections-1-playing.png), [2](../screenshots/design/connections-2-group-solved.png) |
| Word Cookies (Sai, done; replaced Word Guess) | `Features/Games/WordCookies/` (`WordCookiesGame` rules, `WordCookiesBoard` layout math, `WordCookiesView` screen), wired through `TodayDestination` | Today › Word Cookies › Play | no AI Studio design: uses the app's own pieces (see "Word Cookies" in plan.md) |
| Exercises (Arielle, done) | `Features/Exercises/` | Today › Skill Exercises row | [info](../screenshots/design/exercise-info-sheet.png), [fill in the blank](../screenshots/design/fill-blank-playing.png) |
| Progress tab (Sai) | `Features/Progress/ProgressTabView.swift` | Tab bar | [1](../screenshots/design/progress-1.png), [2](../screenshots/design/progress-2.png) |
| Friends tab (Sean; V1 implementation) | `Features/Friends/FriendsView.swift` | Tab bar | [1](../screenshots/design/friends-1.png), [2](../screenshots/design/friends-2.png) |
| Settings tab (Jessica) | `Features/Settings/SettingsView.swift` | Tab bar | [1](../screenshots/design/settings-1.png), [2](../screenshots/design/settings-2.png) |

**Design reference** (`docs/screenshots/design/`, from the AI Studio prototype):
- [design system 1](../screenshots/design/design-system-1.png) and [2](../screenshots/design/design-system-2.png): palette, type and buttons
- [mascot](../screenshots/design/mascot.png): Toto's moods
- onboarding [1](../screenshots/design/onboarding-1.png), [2](../screenshots/design/onboarding-2.png), [3](../screenshots/design/onboarding-3.png), [4](../screenshots/design/onboarding-4.png)
- today [1](../screenshots/design/today-1.png), [2](../screenshots/design/today-2.png)
- the tabs: in the table above

The full prototype code is in `design/ai-studio/src/`. **To port a screen from it (or have your AI agent do it), follow `docs/guides/porting-guide.md`**: it says which file and lines hold your screen, how to translate React/Tailwind to SwiftUI, what not to copy from the mockup, and has a prompt to paste into your agent. Where the mockup and plan.md disagree (XP numbers, "Lv.1", "Lumi", the pre-filled Word Guess board), follow plan.md.

For a Today screen, swap the `FillerScreen(...)` case in `TodayDestination` for your view. The filler's DEBUG "Finish (test)" button shows the exact `record(...)` call your screen should make when the player finishes, so copy that.

For a tab, keep the `TabPage(title:) { top-bar buttons } content: { ... }` wrapper. It gives you the pinned "Fluent•ish / Title" bar, the cream background and room for the tab bar. Replace the `FillerSection` cards with your content. Each tab file's header comment lists the data that already exists for it.

## 4. Styling

Match the mockups by using these instead of raw values. `Debug/StyleGuideView.swift` shows all of them (launch argument `-screen styleguide`, see section 7).

```swift
Text("Daily Vocab").textStyle(.serifCard)          // display, h1, h2, h3, body, bodyMedium, caption,
                                                   // serifHero, serifTitle, serifCard
.foregroundStyle(Color.ink)                        // ink, inkMuted, flame, connPurple, aqua, sunny, success, coral
.background(Color.card)                            // canvas (page), card, raised, modal, hairline, segmentTrack
.font(.jakarta(15, 800))                           // when no text style fits; .fraunces(...) for serif

Button("Continue") { }                             // the chunky 3D button
    .buttonStyle(.tactile(.primary, size: .large, fullWidth: true))
                                                   // .primary .secondary .purple .yellow .aqua .outline
Haptics.tap()   Haptics.success()   Haptics.error()
```

Every colour has a light and dark version already, so dark mode works if you use these names.

| Piece | Use it for |
|---|---|
| `MascotView(mood: .celebrating, size: .lg)` | Toto. Moods: waving, celebrating, quest, thinking, proud, encouraging |
| `GameHeaderBar(title:onHowToPlay:onHint:)` | The Back / title / i (how to play) / ? (hint) header on game and exercise screens |
| `.shake(count)`, `FlowLayout`, `HowToPlaySheet` | Wrong-answer wobble, wrapping tiles, the "?" sheet (see `Features/Exercises/`) |
| `AudioButton(text:)`, `Speech.speak(_:)` | Spanish pronunciation (on-device) |
| `SpeechBubble(text:style:pointer:)` | Toto's lines |
| `CelebrationOverlay(message:onDone:)` | Confetti and a dancing Toto when something is finished |
| `TodayCard { }` | The white rounded card used on Today |
| `OptionCard(title:isSelected:...)` | Chunky selectable rows (onboarding; good for Settings) |
| `InfoSheet(content:onAction:)` | The (i) / "About" explanation sheet |
| `PageTopBar`, `StreakIndicator`, `LevelPill`, `PillButton` | Top bar pieces |

## 5. Data

Read state from `AppState` in any view:

```swift
@Environment(AppState.self) private var appState

appState.user          // AppUser?: displayName, settings.dailyGoalMinutes, ...
appState.progress      // LanguageProgress?: xp, weeklyXP, wordsLearned, bestWords, ...
appState.language      // selected target-language code: es, fr, it or pt
appState.targetLanguage // selected language name, flag, and speech locale
appState.todayLog      // DailyLog?: what was done today (games, vocab, exercises, minutes)
appState.level         // level from words known: name "3", nextName "4", wordsToNext, fraction
appState.streak        // the streak to show (0 if a day was missed)
appState.today         // "2026-11-04"
appState.service       // FirestoreService: every other read and write
```

`user`, `progress` and `todayLog` are **live**: when anything writes to them, every screen updates by itself. You don't need to refresh.

The selected language is stored on `users/{uid}.targetLanguage`. `appState.switchLanguage(to:)` updates that field, creates an A1 progress document only if that language has never been used, and reattaches the progress and daily-log listeners. XP and word progress stay separate per language; the latest current streak and longest streak carry across languages. French, Italian and Portuguese currently have one curated day each in `firebase/seed/`; seed it to the Firebase project before testing those languages against live Firestore.

**Demo mode.** Settings → Demo Mode (Load / Reset) and the first onboarding page ("Use demo instead": with data or empty) replace or erase the signed-in user's data for demos. Details, what the demo contains and the fake friend XP are in `docs/plan.md` → "Demo mode".

Daily reminders are device-local. The Settings toggle requests notification permission, and the time picker schedules one repeating reminder per day (noon by default). Its message includes the configured daily-goal minutes and is refreshed when the goal changes. Turning the toggle off removes the pending reminder.

**Finishing an activity: always use `record`.** One Firestore transaction updates today's log, XP, weekly XP, streak and level. It also stops replays from earning XP twice.

```swift
// A game (also call this with status: .inProgress to save halfway)
try await appState.record(.game(key: "connections", result: GameResult(
    status: .completed, score: ProgressRules.connectionsScore(mistakes: mistakes),
    mistakes: mistakes, solvedGroups: solved, guesses: nil, filledCells: nil, hintsUsed: nil)),
    minutes: minutesSpent)

// An exercise
try await appState.record(.exercise(id: exercise.id!), minutes: minutesSpent)
// Any activity can also update the word bank: one right/wrong result per word, once, when it finishes
try await appState.record(.exercise(id: exercise.id!), minutes: minutesSpent,
                          words: [VocabAnswer(wordId: "w_acera", correct: true)])

// The vocab lesson: awards 30 XP once per day and updates each word's
// spaced-repetition status. The recap's 100 points are derived from vocabScore.
try await appState.service.completeVocabLesson(answers, minutes: minutesSpent,
    uid: appState.uid!, language: appState.language)
```

`record` returns an `ActivityOutcome`: `xpAwarded` (0 on a replay) and `leveledUp`. Use them for the end-of-session screen.

**Reading content:**

| Need | Call |
|---|---|
| Which seeded day to show today | `service.contentDay(language:today:)`. It rotates through the seeded days, so add a week of puzzles in `firebase/seed/` and they're used automatically |
| Today's puzzles / lesson / prompt | `service.dailyPuzzle(language:day:)`, `vocabLesson`, `dailyPrompt` |
| Today's deck (the day's 10 themed words) | `service.lessonDeck(uid:language:lesson:)`, then `service.words(ids:)` |
| Exercises | Built from the word bank by `ExerciseBuilder` in `TodayModel`; seeded fallback: `service.exercises(language:)` |
| This user's Connections (personal group mixed in) | `model.connections(saved:)` → `ConnectionsView(puzzle:saved:personalGroup:tileWordIds:)` |
| Last 28 days of logs | `service.recentLogs(uid:language:today:)` |
| Every word seen | `service.allWordProgress(uid:language:)` |

`Features/Today/TodayModel.swift` is a working example of loading all of this.
Each seeded lesson provides the day's ten themed word IDs (each word is in one deck only); `words` records provide the IPA transcription, definitions and example pairs used by the lesson. Re-run `node scripts/seed.js` with the private service account to update Firestore after changing the seed data.

**Rules** (all unit tested, so don't re-implement them):
- `ProgressRules.connectionsScore(mistakes:)`, `gameXP(score:hintsUsed:)`
- `GameRules.blackSquares(_:)` gives the Crossword preview's black squares.
- Word Cookies: `WordCookiesGame` (submit, hints, restore, `result()`), `ProgressRules.wordCookiesScore()` (always 1.0; hints cost XP through `gameXP`), `GameMix.wordCookiesAnswers(rows:foundWords:hintedWords:)` for the word bank. It has its own accent handling.

**Word Cookies data.** The puzzle is `dailyPuzzles.wordCookies` (`baseWordId`, `letters`, `words: [{ word, en, wordId? }]`). It's optional: a day without it just hides the Today card. The game saves to `dailyLog.games.wordCookies` with `foundWords` (e.g. `"TAREA"`) and `revealedLetters` (e.g. `"TAREA:0"`). Its `record` call is in `TodayDestination`: it sends `words:` only on the first finish. To add or change a day: edit `firebase/seed/dailyPuzzles.json` (the base word must be a 6–9 letter word from that day's deck; 5–6 words in total, each 3+ letters and spelled from the base word's letters), run `node scripts/check-seed.js`, then `cd scripts && npm run seed:dry` and `npm run seed`.

**What Word Cookies changes for other screens** (read before merging `add-word-cookie`):
- **Today (Arielle):** a new Word Cookies card, shown only when the day has `wordCookies`. `"wordCookies"` is in `V1Games.keys`. Word Guess has since been removed (plan.md "Word Guess removal"), so the counter is x/2: Connections and Word Cookies.
- **Word bank (Arielle):** on the first finish, every found word with a `wordId` (always including the day's deck word) is sent through `record(..., words:)`. It counts as right if none of its letters were hinted.
- **Seed (relturu):** every day in `dailyPuzzles.json` now needs `wordCookies` (`check-seed.js` enforces it). The 7 days were re-seeded on Nov 27 with 6 words each. Only those 7 docs changed.
- **Models:** `GameResult` has two new optional fields (`foundWords`, `revealedLetters`) and `DailyPuzzle` has an optional `wordCookies`. All of them are optional, so older data still loads, and Connections doesn't read them.
- The XP values and level floors are in `ProgressRules` and in plan.md "Defaults to implement".

Firestore rules: the app reads content, and writes only to the signed-in user's own documents (plus posts and likes). A write anywhere else fails with "permission denied". Don't rename fields without updating `docs/plan.md` and `Models/FirestoreModels.swift` together.

## 6. Tests

Put pure logic (scoring, parsing, anything without UI or Firebase) in a `nonisolated enum` like `GameRules`, and test it in `FluentIshTests/`:

```swift
import Testing
@testable import FluentIsh

struct MyRulesTests {
    @Test func scoresAPerfectGame() {
        #expect(ProgressRules.connectionsScore(mistakes: 0) == 1)
    }
}
```

Tests run in parallel. Don't share mutable `static var` state between them: use a `Mutex`, as `Components/SVGPath.swift` does.

## 7. DEBUG launch arguments

Add these in Xcode › Product › Scheme › Edit Scheme › Run › Arguments, one per line. Untick them when you're done.

| Argument | Does |
|---|---|
| `-tab progress` (`friends`, `settings`) | Opens on that tab |
| `-todayOpen connections` (`vocab`, `wordCookies`) | Opens that screen from Today |
| `-todayOpen fillBlank` (`sentenceBuilder`, `definitionMatch`) + `-exerciseDifficulty easy` | Opens that exercise at that difficulty |
| `-todaySheet connections|wordCookies|crossword|fillBlank|level` | Opens a sheet on Today |
| `-darkMode YES` | Dark mode |
| `-screen styleguide` | The design-system screen |
| `-screen onboarding` | Previews onboarding. Don't finish it: that overwrites your progress |
| `-freshStart YES` | Signs out, so you get a brand-new user and onboarding. Your old uid's data stays in Firestore, but this simulator can't get back to it |
| `-smokeWrite YES` | The smoke test (always on in DEBUG, results in the console with 🧪) also tests a write |
| `-demo reset` (`full`, `es`, `fr`, `it`, `pt`) | Demo mode without the UI: `reset` deletes this user's data (the app returns to onboarding); `full` or a language code loads the demo with data, active in that language. Prints with 🎭. **Writes to Firebase**, and runs on every launch until you remove it |
