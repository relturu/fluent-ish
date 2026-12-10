# Testing & known issues

How Fluent·ish is tested, what user testing taught us, and the problems and limitations we know about.

## Testing layers

| Layer | What it covers | How to run |
|---|---|---|
| **Unit tests** (`FluentIsh/FluentIshTests/`) | All pure rules: scoring, XP, streaks, levels, the word bank, exercise generation, game logic, demo data | Xcode **⌘U**, or `xcodebuild test` on an iOS 27 simulator |
| **Seed checker** | Over 11,000 checks that the handwritten content matches the Swift models and game rules | `cd scripts && npm run check` |
| **Security rules** | 12 allow/deny cases against the deployed Firestore rules | `npm run test:rules` |
| **Live database** | Every collection is populated and decodes; the 3 indexed queries work | `node verify.js` |
| **In-app smoke test** | DEBUG builds decode one document of each type on launch (🧪 lines in the console). `-smokeWrite YES` also tests a write and a word-bank update | Run a DEBUG build |
| **Azure models** | Real Translator responses decode into the Swift structs | see `Playgrounds/azure-checks/` in [getting started](guides/getting-started.md) |
| **Manual + usability** | Playing each activity on a simulator and device; usability sessions | [Demo mode](design-decisions.md#demo-mode) and the DEBUG launch arguments in the [app guide](guides/app-guide.md#7-debug-launch-arguments) |

### Unit tests

426 tests: 390 in Swift Testing and 36 in one XCTest file. They need no network, Firebase or UI, because the logic lives in pure `nonisolated enum`s ([tech decisions](tech-decisions.md#architecture-at-a-glance)).

| File | Tests | Covers |
|---|---|---|
| `ProgressRulesTests` | 66 | day keys, ISO weeks, streak updates and carry-over, scores, word status, daily deck, word bank ranking, content-day loop, levels, the "what went up" summary |
| `ConnectionsTests` | 58 | start, selection, submit, "one away", end game, reveal, difficulty, hints |
| `ExerciseBuilderTests` | 37 | blanks, distractors from other categories, item counts, different words per level, same order all day |
| `MiniCrosswordTests` (XCTest) | 36 | grid and clues, typing (accents, Ñ), navigation, checking, hints, saving and restoring |
| `DemoDataTests` | 35 | demo profiles, logs, Word Log mix, fake friend XP, the demo flag |
| `WordCookiesGameTests` | 24 | submitting words, hints, restore, scoring, word-bank answers |
| `ExerciseRulesTests` | 23 | Fill in the Blank, Sentence Builder, scoring, once-a-day results |
| `TodayModelTests` | 23 | which exercise or Connections a row opens, the games counter, Toto's greeting |
| `ProgressTabRulesTests` | 18 | weekly XP chart, player stats, Word Log |
| `SettingsTests` | 16 | goal, language switching, profile |
| `ExerciseSettingsTests` | 14 | exercise IDs, per-difficulty limits, seeded shuffles |
| `GameMixTests` | 12 | the personal Connections group, mixed puzzles, per-word results |
| `ReviewScheduleTests` | 11 | review intervals, accuracy, date arithmetic incl. leap day |
| `WordCookiesBoardTests` | 11 | board layout maths |
| `LearningLanguageTests` | 8 | languages, daily reminder |
| `CelebrationRulesTests` / `CelebrationsTests` | 7 / 6 | praise words per language, combos, pop-up timing |
| `FluentIshTests` | 6 | SVG path parser, mascot animation |
| `MiniCrosswordGameTests` | 6 | which words count as newly solved (for celebrations) |
| `OnboardingTests` | 6 | onboarding steps and answers |
| `HowToPlayTests` | 2 | first-visit flags |
| `GameRulesTests` | 1 | crossword black squares |

Tests run in parallel, so never share mutable `static var` state between them (use a `Mutex`, as `Components/SVGPath.swift` does). A few views expose `internal(set)` properties as a test seam (e.g. `TodayModel`), so tests can fill them without Firestore.

## What isn't automated

- **Firestore writes** (`record(...)`, `completeVocabLesson`, demo load/reset) need a live project. They're covered by the DEBUG `-smokeWrite YES` run and by hand.
- **SwiftUI screens** have no UI tests. They're checked by hand, with DEBUG launch arguments such as `-todayOpen connections` or `-tab progress` to jump straight to a screen.
- **VoiceOver**: the Definition Match announcement and the Word Cookies tap fallback are built but haven't been tried with VoiceOver.

## User testing

- **V1 user testing** was due Nov 16, and **V2 usability tests** of the new features ran in early December. Since Dec 4, [Demo mode](design-decisions.md#demo-mode) lets every session start from the same account.
- The main findings: **too many numbers on Progress**, which led to the [progress simplification](design-decisions.md#progress-simplified-dec-4), and **too many pop-ups in Definition Match**, which led to quieter feedback. The full list, including changes from our own playtesting, is in [design decisions](design-decisions.md#changes-from-testing).

## Known issues & limitations

### Open

| Issue | Impact | Status / workaround |
|---|---|---|
| **The test target doesn't compile on `main`.** PR #42 made `acrossCluesEnglish`/`downCluesEnglish` required on `MiniCrosswordBoard`, and the crossword tests don't pass them | ⌘U fails to build | Fixed by PR #48 (makes both optional); run the full suite after it merges |
| **Anonymous accounts are lost** if the app is deleted | progress can't move to a new phone | planned: link to Sign in with Apple |
| **Seeded friends' XP is stuck in October** (the app can't write other users' data) | the leaderboard looks empty for normal accounts | demo accounts show generated weekly XP; otherwise edit the friends' `progress` docs in the console |
| **French, Italian and Portuguese have one content day each** (Spanish has seven) | the same day repeats | more seed content |
| **Remaining Azure steps**: enriching the real seed, wiring the key into Xcode, running the playground | no live translation in the app yet | see "Remaining Azure steps" in [plan.md](plan.md) |
| **`wordGuess` is still in the live database** (removed from the seed files Dec 10, not re-seeded yet) | none (the app ignores it) | re-seed `dailyPuzzles` and `dailyLog` |
| **Posts and likes survive a demo reset** (they live outside the user's document) | old posts stay in the feed | delete them in the console |
| **Light-mode contrast** in places is below WCAG AA | readability | PR #49 |

### Development gotchas

- **"Failed to open LevelDB"**: only one copy of the app can run per simulator. Stop the old run (⌘.) first.
- **Xcode stages gitignored files** (like `GoogleService-Info.plist`) when "Add and remove files automatically" is on. Turn it off in Settings → Source Control.
- **`-demo` launch arguments write to Firebase on every launch** until you remove them.
- **`-screen onboarding` previews onboarding.** Finishing it overwrites your progress.
- **Simulators must run iOS 27**, the app's deployment target.

### Fixed, but worth remembering

- **A required field broke Today for everyone** (PR #45). An English crossword clue (`clue_en`) was added as required, so puzzles seeded without it failed to decode and Today wouldn't load. Lesson: **new Firestore fields must be optional** (see [tech decisions](tech-decisions.md#data-model-rules)).
- **`GoogleService-Info.plist` was tracked by accident** and then untracked again (PR #44). Always check `git status` before committing.
- **Pop-ups came back on the next question.** A praise pop-up could reappear after moving to the next exercise item. Pop-ups are now cleared when they fade and when the question changes.
- **The first sound froze the screen.** The audio engine is now prepared when a screen opens.
