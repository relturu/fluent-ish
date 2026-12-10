# Fluent·ish: Firestore Setup & Azure Translator Plan

_Created Oct 23, 2026. This doc is the source of truth. If a field name changes, update this doc and the Swift models together._

---

## Team decisions & progress

**Read this first.** It records decisions made after the original plan was written and where the team is now.

### Decisions
- **The repo is PUBLIC** (`github.com/relturu/fluent-ish`). Never commit `firebase/serviceAccount.json`, `GoogleService-Info.plist`, `.env`, `Secrets.xcconfig` or any key. `.gitignore` covers these, but check `git status` before every commit anyway. The playground with the real Azure key is submitted on **Canvas only**.
- **Ownership:** Firebase/Firestore (build tasks 1–4, 6, 7, 9): **relturu**. Azure Translator / API (build tasks 5, 8): **Sean** (code on `feature/azure-translator`, merged into `feature/firebase-setup`; usage in README.md).
- **Seed data works without Azure.** `definitionEn`, `example`, `exampleEn` and `textEn` are written by hand, so the app has complete data before enrichment. Azure enrichment adds the `azure` field and fills gaps, then `seed.js` is re-run. It's idempotent, so re-running is safe.
- **Firebase project:** ID `fluent-ish-9d543` (display name `fluent-ish`). Firestore `(default)` database, Standard edition, location `nam7` (US). Anonymous auth is enabled. The iOS app is registered with bundle ID **`edu.cmu.relturu.FluentIsh`**; the Xcode project must use exactly this ID. Teammates: ask relturu to add you under Project settings → Users and permissions, and to send you `serviceAccount.json` and `GoogleService-Info.plist` privately.
- **The mascot is named Toto** (renamed from Churro on Dec 9, 2026). Swift names changed with it (`TotoMascot`, `TotoGreetings`, `totoBreathe`…), as did the prototype under `design/ai-studio/` and the seed's `quests.json` title ("Toto's Quest": re-run `seed.js` to update Firestore). "churros" the food in the prototype's sample vocabulary is unchanged.
- **Accessible colours (Dec 9, 2026):** the bright brand colours fail WCAG AA for text on light surfaces (white on `flame` was 2.8:1). `DesignSystem/Colors.swift` now has **fills for white text** (`flameFill` #C45222 with edge `flameFillEdge`, `aquaFill`, `connPurpleFill`, `coralFill`; white on each ≥ 4.5:1) and **text variants** (`flameText`, `aquaText`, `successText`, `coralText`, `sunnyText`, `purpleText`; in light mode a darker shade, in dark mode the brand colour itself). Use `flameFill` etc. behind white text or icons and `…Text` for coloured text; **the bright `flame` is now only the dot in the "Fluent•ish" title** (header and onboarding welcome); every other orange (borders, glows, gradients, icons, the mascot, confetti, chart) uses the deeper `flameFill`. `inkMuted` (light) is #66647A and the light "NEW" chip text is #BF4210. Faded text (`ink.opacity(<0.6)`) is not used for text any more.
- **Layout:** Xcode creates `FluentIsh/FluentIsh.xcodeproj` with sources in `FluentIsh/FluentIsh/`. Swift files go in `FluentIsh/FluentIsh/Models/` and `FluentIsh/FluentIsh/Services/`. Firebase config lives in lowercase `firebase/`.

### Progress — Firebase (relturu)
- [x] 0. Repo hygiene: `.gitignore`, `CLAUDE.md`, this doc, `.env.example`
- [x] 1. Xcode project `FluentIsh` + firebase-ios-sdk (FirebaseAuth, FirebaseFirestore). Uses synchronized folders, so files added under `FluentIsh/FluentIsh/` are compiled automatically. **Turn off Xcode → Settings → Source Control → "Add and remove files automatically"**: it stages gitignored files like `GoogleService-Info.plist`.
- [x] 2. Firebase project, `GoogleService-Info.plist`, Firestore DB, Anonymous auth, `FirebaseApp.configure()`. The app signs in anonymously on launch (`FluentIshApp.swift`) and keeps the same uid across launches.
- [x] 3. `FirestoreModels.swift` + `AzureModels.swift` compile (`FluentIsh/FluentIsh/Models/`)
- [x] 4. Firebase CLI, `firestore.rules` + `firestore.indexes.json` deployed. Deploy with `cd firebase && firebase deploy --only firestore:rules,firestore:indexes`. Check with `node scripts/test-rules.js` (12 allow/deny checks, all pass)
- [x] 5. Seed JSON for every collection + `scripts/check-seed.js` passes (≈4,300 checks; see "Seed data format" below)
- [x] 6. `scripts/seed.js` writes everything; second run changes nothing (114 docs). Setup: `cd scripts && npm install`. Run: `node seed.js --dry-run`, then `node seed.js`. It runs `check-seed.js` first, writes only changed docs and never deletes.
- [x] 7. `scripts/verify.js` + in-app DEBUG smoke test pass. `node scripts/verify.js` checks the live DB and the 3 indexed queries. `node scripts/demo-user.js <uid>` copies Sofía's data to your simulator's anonymous uid, then run the app and look for 🧪 lines (`Debug/DataSmokeTest.swift`, 16 checks). Models use `nonisolated Codable` because the project defaults to MainActor isolation.
- [x] 8. `docs/sample-data.json` (regenerate with `node scripts/export-sample.js`) + console screenshots in `docs/screenshots/firestore/` (collections list, `users/u_sofia`, progress, dailyLog, dailyPuzzles, posts, rules, indexes). The TA doesn't need Viewer access to the Firebase project; the screenshots are the deliverable.

### Seed data format (`firebase/seed/`)
- **One JSON array per collection; the file name is the collection name** (e.g. `words.json`, `dailyLog.json`). `scripts/enrich-azure.js` reads `words.json` and `dailyPrompts.json` in this format.
- Every record has **`id`**, the document ID. Subcollection records (`progress`, `wordProgress`, `dailyLog`, `friends`, `likes`) also have **`parent`**, e.g. `"users/u_sofia"` or `"posts/p_001"`. `seed.js` removes both before writing. (A stored field named `id` would clash with `@DocumentID`.)
- Timestamps (`createdAt`, `since`, `lastReviewed`, `likedAt`, `azure.fetchedAt`) are ISO strings in JSON, and `seed.js` converts them to Firestore Timestamps. Calendar days (`date`, `nextReview`, `lastActiveDate`…) stay `yyyy-MM-dd` strings.
- Crossword `filledCells`: one string per row; `"#"` = black square, `"."` = empty cell.
- **Run `node scripts/check-seed.js` after any edit to seed data.** It checks fields against the Swift models, every ID reference, crossword grids vs. clues, Connections (4×4, unique tiles), and that scores, XP, levels and review dates follow the defaults in this doc.
- Decisions made while seeding:
  - `words` contains every word **referenced by ID** (lesson words, `wordProgress`): 35 words. Connections tiles are plain strings and don't need a `words` doc.
  - Demo scores follow the scoring defaults exactly, so they differ from the illustrative sample above (e.g. Connections with 1 mistake = 0.75, not 0.96). `likesCount` equals the number of `likes` docs.
  - Demo users are `u_sofia`, `u_maya`, `u_lucas`, `u_elena`. The app's own anonymous uid has no seeded data yet.

### Progress — Azure (Sean)
- [x] Azure for Students + Translator F0 resource
- [x] `scripts/enrich-azure.js` written and tested on sample files
- [x] `FluentIsh/FluentIsh/Services/AzureTranslator.swift` + public `AzureModels.swift` (compiles in the app)
- [x] `Playgrounds/AzureTranslator.playground` written (keys read from the environment, not hardcoded)

**Remaining Azure steps** (these needed the real seed data or a Mac with Xcode):
- [ ] **Enrich the real seed:** put `AZURE_KEY`/`AZURE_REGION` in `scripts/.env`, run `node scripts/enrich-azure.js`, then `node scripts/check-seed.js` and `node scripts/seed.js` (needs `firebase/serviceAccount.json`; only enriched words/prompts show as "updated"). Commit the changed `firebase/seed/*.json`.
- [ ] **Wire the key into Xcode** per README "Azure Translator service": create gitignored `FluentIsh/Secrets.xcconfig`, set it as the target's Base Configuration, add the `INFOPLIST_KEY_AZURE_*` build settings, then make one real call in a DEBUG build.
- [ ] **Run the playground in Xcode**, confirm all 4 calls print parsed values plus one `from=fr`/`it` call, and save a real response per endpoint for the deliverable.
- [ ] **Canvas copy** of the playground with the free-tier key filled in. Never commit it (the repo is public).
- [ ] If Azure responses are decoded off the main actor and Xcode warns about "main actor-isolated conformance", mark the Azure model conformances `nonisolated Codable` like `FirestoreModels.swift`.

### V1 app build (Sprint 4, started Nov 4, 2026)
The UI is rebuilt in SwiftUI from the Google AI Studio prototype (React/Vite, kept outside the repo; its screenshots and handoff docs are the visual reference). Steps 1–7 built the shared foundation and the onboarding and Today screens; the other screens are owned by teammates (see "Scope change" below).

**Decisions (Nov 4):**
- **Same Firestore schema as above.** The AI Studio handoff proposed `users/{uid}/stats/current`, `game_sessions` and `user_vocab`. We are **not** adopting those. The UI maps onto `progress/{lang}`, `dailyLog`, `wordProgress` and the content collections.
- ~~**Levels are CEFR**~~ _(changed Dec 4: levels are numbers based on words you know, see "Progress simplification")_. The pill shows "🇪🇸 Lv 3" and Progress shows "12 / 15 words → Level 4".
- **XP, scoring and streak follow "Defaults to implement"**, not the prototype's numbers (it used +30/+40 XP and a level every 1,500 XP).
- **Content date fallback.** If `{lang}_{today}` doesn't exist, the app uses the seeded day with the same weekday, so a 7-day seed loops weekly (changed Nov 22, see "Word bank restructure"). If no seeded day has today's weekday, it rotates through the seeded days by day number, so Today always has content.
- **Today game cards match the mockup**, including the (i) info buttons and mini preview grids. The grids show real progress.
- **Onboarding** writes `users/{uid}`, `progress/{selectedLanguage}`, and `friends/{u_maya,u_lucas,u_elena}`, so a new anonymous user has a leaderboard and a feed.
- **The mascot is "Toto el Ajolote"** (the prototype also calls it "Lumi" in places).
- **Not copied from the prototype:**
  - Pre-filled Crossword boards
  - Connections with no game-over
  - Exercises that never check answers
  - A streak that never resets

**Progress:**
- [x] 1. Checklist + decisions here, unit test target `FluentIshTests` (Swift Testing, hosted by the app; synchronized folder `FluentIsh/FluentIshTests/`). Run with ⌘U or `xcodebuild test`. Simulators must be on iOS 27 (the deployment target).
- [x] 2. Design system (`DesignSystem/`): colors (light/dark), fonts (Plus Jakarta Sans + Fraunces variable fonts in `Resources/Fonts`, OFL, registered at launch), type scale (`.textStyle(.h1)`), `.tactile(...)` 3D button, haptics. DEBUG `Debug/StyleGuideView.swift` mirrors the design doc; launch with `-scrollTo type|buttons`.
- [x] 3. Mascot + confetti (`Components/`): `MascotView` draws Toto from the prototype's SVG path strings (`SVGPath` parser), 6 moods, idle blink/breathe/tilt/gill flutter, dance, nod, tap bounce, still under Reduce Motion. `CelebrationOverlay` (3-wave confetti + cheer + dancing Toto), `MascotToast`, `SpeechBubble`. Style guide `-scrollTo mascot`, `-celebrate YES`. Celebration sound deferred to step 9.
- [x] 4. App shell: `App/AppState.swift` (anonymous sign-in + live listeners on `users/{uid}` and `progress/{selectedLanguage}`), `RootView`, `MainTabView` with custom tab bar, `PageTopBar` / `StreakIndicator` / `LevelPill`, `TabPage` layout, stub tabs. `Services/ProgressRules.swift` has day keys, CEFR level from XP, and displayed streak (shows 0 once a day is missed). DEBUG launch args: `-tab progress|friends|settings`, `-screen styleguide`, `-darkMode YES`.
- [x] 5. Data layer: `Services/FirestoreService.swift` (content-day lookup, lesson/puzzle/prompt/exercise/word reads, due reviews, 70/30 deck IDs, recent logs; `record(...)` and `completeVocabLesson(...)` write progress + dailyLog (+ wordProgress) in one transaction). `ProgressRules` adds ISO week ID, streak update, game scores, XP (replays earn 0; minutes still count), word status + review intervals, lesson mix, content-day rotation. `AppState` now also listens to today's dailyLog. Recall % counts only words seen before. DEBUG `-smokeWrite YES` records a test exercise `smoke_test` twice (+10 XP, then +0).
- [x] 6. Onboarding (`Features/Onboarding/`): 7 steps from the prototype (welcome, language, why, pace, games, level, plan ready) with a name field on the last step. Writes `users/{uid}`, `progress/{selectedLanguage}` (starting XP = the chosen CEFR floor: A1 0, A2 300, B1 800, B2 1500) and `friends/{u_maya,u_lucas,u_elena}` in one batch. Motivation, weekly frequency and favourite games stay on the device (`@AppStorage`). `RootView`: splash → onboarding (no profile) → tabs. DEBUG: `-freshStart YES` (new anonymous user), `-screen onboarding` (preview), `-onboardingStep N`, `-onboardingName X`, `-onboardingAutoFinish YES`.
- [x] 7. Today (`Features/Today/`): greeting with a daily Toto line, Daily Vocab card (deck from `lessonDeck`: aqua review / orange new chips), Today's Games with live previews from `todayLog` (solved Connections rows in group colours, last Word Guess colours with letters hidden, real crossword grid), Skill Exercises with Easy/Medium/Hard (`@AppStorage("exerciseDifficulty")`, falls back to the one seeded exercise per type). Game and exercise (i)/About buttons open `InfoSheet`; the vocab card starts the lesson directly. The level pill opens `LevelProgressSheet`. `Services/GameRules.swift`: Word Guess colouring (repeated letters, accents ignored, Ñ kept) + crossword black squares. Play buttons push placeholders until steps 8, 10–13. DEBUG: `-todaySheet …`, `-scrollBottom YES`.
**Scope change (Nov 4):** Arielle's part is the styling integration (AI Studio → Xcode) and Firebase. The remaining screens belong to teammates (see the sprint timeline), so steps 8–10 only leave styled filler and a handoff for them.
- [x] 8. Filler screens (`Components/FillerScreen.swift`): Play/Start on Today opens a `FillerScreen` naming the owner (vocab Sean, Connections Jessica, Word Guess Sai, exercises Arielle). Its DEBUG "Finish (test)" button makes the same `appState.record(...)` call the real screen should make, then shows the celebration (+XP, or +0 on a replay). Progress, Friends and Settings tabs show `FillerSection` cards per section; Settings keeps the dark mode switch. Crossword card shows "Soon" and the games counter is x/2 (`V1Games`). The top bar never squeezes its right-hand actions. DEBUG: `-todayOpen vocab|connections|wordGuess|exercise`.
- [x] 9. Teammate handoff: `docs/guides/app-guide.md` (linked from the README) covers running the app, folders, replacing each filler, styling, `AppState` / `record` / `FirestoreService` / rules, tests and DEBUG launch arguments.
- [x] 10. Wrap-up: 77 unit tests pass; PR #3 opens `feature/firebase-setup` → `main` (merges cleanly with the Azure PRs).
- [x] 11. Skill Exercises, easy mode (Sprint 2): `Features/Exercises/` plays Fill in the Blank, Sentence Builder and Definition Match from the `exercises` collection (`ExerciseView` + `ExerciseItemViews`), then saves with `record(.exercise(id:))` and shows a simple recap (Sean's Session Review can replace it). Easy content: `ex_fill_easy_001`, `ex_build_easy_001`, plus the existing `ex_match_001`. New optional `promptEn` on exercise items (English line under a Fill in the Blank sentence). Rules in `Services/ExerciseRules.swift` (unit tested). Shared `ShakeEffect` and `FlowLayout` in `Components/`. The tab bar now sits below the pages instead of in a safe-area inset, so pushed screens' bottom buttons aren't hidden. DEBUG: `-todayOpen fillBlank|sentenceBuilder|definitionMatch` (with `-exerciseDifficulty easy`).
- [x] 12. Daily Vocab Lesson (Sean): `Features/VocabDeck/VocabLessonView.swift` presents ten curated words in Card and List modes, with IPA, part of speech, definitions, examples and native audio. Completion saves every word through `completeVocabLesson`, awards 30 XP, and shows a Session Review (the XP earned and the words practiced) plus a level-up sheet when the level changes. The Today vocab card starts the lesson directly and has no info button.
  - **Flip cards (Dec 9):** Cards mode is now a swipeable pager (`ScrollView` + `.paging`, `index` stays the source of truth) of `VocabFlipCard`s. The front shows the term; tapping flips (3D, Reduce Motion cross-fades) to the definition and example. Flipping is optional. Words may have an optional `symbol` (an SF Symbol name, `words.symbol` in `schemas.js` and the Swift `Word`): a photo button on the front swaps the term for the symbol for 2 seconds. 75 Spanish words have one; abstract words have none and show no button. **Run `node scripts/seed.js` to push the symbols to Firestore** (the app just hides the button until then). List mode is unchanged.

**Handed off to teammates** (from the sprint timeline):

| Screen | Owner | Notes from steps 1–7 |
|---|---|---|
| Vocab deck + Session Review | Sean | Built in `Features/VocabDeck/`; uses `lessonDeck` + `completeVocabLesson`, with pronunciation, Card/List modes and a level-up sheet. |
| Connections | Jessica (content) | Score with `ProgressRules.connectionsScore`; save partial state with `record(.game(...))` |
| Word Cookies (replaced Word Guess, Nov 28) | Sai | Done. See "Word Cookies" and "Word Guess removal" below |
| Mini Crossword | Jessica (V2, by Nov 20) | Today shows the grid with a "Soon" pill. `GameRules.blackSquares` exists; `filledCells` format not decided |
| Exercises (easy mode) | Arielle (Sprint 2 content) | Done (step 11). Medium/hard content: Sai in V2 |
| Progress tab | Sai | Built (`Features/Progress/`): Player Stats from live `progress`, Quest Path from the last 28 `dailyLog`s (shade = activities finished that day, capped at 3) + `quests/es_28day` _(Dec 4: replaced by a weekly XP chart, see "Progress simplification")_, Word Log from `allWordProgress` + `words` with search and category chips. Rules in `ProgressTabRules`, tested |
| Friends tab | Sean | V1 leaderboard, daily prompt responses, friend feed and likes are implemented; friend discovery/management remains V2. |
| Settings tab | Jessica | Must not call `createProfile` for "replay onboarding" |
| Polish (dark mode Toto outline, minutes tracking, date change at midnight) | V2 (see below) | |

### V2 (due Dec 4, 2026)
User testing of V1 is due **Nov 16**. Break: Nov 25–29. Items marked _(added Nov 9)_ came from a review of known gaps in V1.

| Due | Item | Owner | Notes |
|---|---|---|---|
| Nov 20 | Mini Crossword | Jessica | Replace the "Soon" pill and add `.crossword` back to `TodayRoute` and `V1Games`. Score with `ProgressRules.crosswordScore`; decide the `filledCells` format |
| Nov 20 | Medium and hard practice: Sentence Builder and Definition Match | Sai | Add docs to `firebase/seed/exercises.json`, then `check-seed.js` and `seed.js`. The screens already handle every difficulty. _(Done Nov 29: since Phase 3 of the word bank restructure, the exercises people play are built from their own words, and medium and hard already work there (Definition Match 5/6 pairs, Sentence Builder 1/2 decoys). The seeded docs are only the fallback. Added `ex_match_medium_001` (5 pairs), `ex_match_hard_001` (6 pairs) and `ex_build_medium_001` (4 sentences, 1 decoy each), and gave `ex_build_001` a second decoy per item. `check-seed.js` passes; seeded Nov 29.)_ |
| Nov 20 | Daily exercise rotation _(added Nov 9)_ | Jessica | Today only one exercise exists per type and difficulty, so it repeats daily. Pick by day, like `ProgressRules.contentDay`, with a unit test |
| Nov 20 | Daily reminder with a chosen time | Sean | Done Nov 29: opt-in repeating local notification, Settings time picker defaults to noon, and permission errors are surfaced. |
| Nov 20 | Session Review, Level-up and Rules modals _(added Nov 9)_ | Sean | Confirm what was finished in V1. Replace `ExerciseRecap` and add an end screen to the games |
| Nov 20 | Design changes from user feedback | Arielle | |
| Nov 20 | Swipe-back on game and exercise screens _(added Nov 9)_ | Arielle | Hiding the navigation bar for `GameHeaderBar` turns off the swipe-back gesture; only the Back button works |
| Nov 24 | Progress: recent activity list, word search and filters, quest map colours | Arielle | |
| Nov 24 | Info buttons and animations | Arielle | |
| Nov 24 | Minutes tracking and date change at midnight _(added Nov 9)_ | Arielle | Today should reset if the app stays open past midnight. Check minutes are recorded on every screen |
| Nov 24 | Other languages (French, Italian, Portuguese) + switching between them | Sean | Done Nov 29: Settings and onboarding switch between `es`, `fr`, `it`, `pt` without resetting per-language progress; language-specific audio/greetings and curated core seed packs are included. Each new language currently has one daily content pack. |
| Nov 24 | Animations: Toto, sounds, confetti on finishing a level | Sai | In progress Dec 1: see "Celebrations" below. Word Cookies, Connections, Exercises, the vocab Session Review and (Dec 3) Mini Crossword are done |
| Nov 24 | Toto's outline in dark mode _(added Nov 9)_ | Jessica | `Components/MascotView.swift` |
| Nov 24 | Sound in silent mode _(added Nov 9)_ | Jessica | Set the `AVAudioSession` category to `.playback` so the speaker button and sounds play with the ringer off (`Components/AudioButton.swift`) |
| Nov 24 | Azure Translator in the app _(added Nov 9)_ | Sean | The unticked "Remaining Azure steps" above: key in `Secrets.xcconfig`, then hints and "translate" on posts |
| Dec 8 | Exercises once a day + tap for English | Sai | Done Dec 8 (branch `feature/exercise-results`): a finished exercise opens on its results (✓/✗ per question, saved in `dailyLog.exerciseResults`); Today shows "Results" on done rows. Each difficulty is separate. Fill in the Blank: "Tap to see English translation" reveals the English, free; it stays on Easy/Medium, and on Hard opens as a pop-up that must be closed before answering (`ExerciseRules.englishStaysOpen`). Tests: `ExerciseOnceADayTests`, `FillBlankRulesTests`. Wrong choices now come from other categories, so only one fits (`ExerciseItemBuilderTests`) |
| Dec 9 | Exercises: different words per difficulty | Sai | Done Dec 9 (branch `feature/exercise-results`): easy/medium/hard of a type no longer share words; levels take turns down the ranked list, and the day's order is kept after a relaunch (see "Word bank restructure" step 3). Tests: `ExerciseLevelsTests`, `ExerciseDayOrderTests` |
| Dec 8 | Definition Match: quieter right answers | Sai | From user testing: no pop-up per pair (chime only), and matched pairs move to the top in green instead (see "Definition Match feedback" under Celebrations). Steps: [x] 1. plan.md [x] 2. no mid-game pop-ups [x] 3. pairs move to the top [x] 4. VoiceOver announcement (built, not tested with VoiceOver) |
| Dec 3 | Stretch: Sign in with Apple (link the anonymous account) _(added Nov 9)_ | Jessica | Anonymous accounts are lost if the app is deleted |
| Dec 3 | Stretch: adding friends, achievement posts, reporting posts _(added Nov 9)_ | Sean | Adding friends needs a rules change (see "Security rules") |
| Dec 3 | ~~Stretch: Word Guess real-word check~~ _(added Nov 9; dropped Nov 28, Word Guess was removed)_ | Jessica | |
| Dec 3 | Usability tests of the new features, manual testing, submission | Everyone | |

### Word bank restructure (started Nov 22, 2026, Arielle)
How words are picked across the app. There are two word banks:
- **All-time bank:** every word the user has come across, i.e. their `wordProgress` docs. Every activity (lesson, games, exercises) updates it with right/wrong results, which drives a familiarity ranking.
- **Daily bank:** the day's `vocabLessons` doc: 10 words on one theme (`title`, e.g. "¡A Celebrar!").

**Decisions (Nov 22):**
- **The daily theme is the same for everyone**, by date. Games can differ slightly between users, because part of each game comes from the user's own all-time bank.
- **7 seeded days that loop weekly.** Today uses the seeded day with the same weekday (Monday Nov 23 = Monday Oct 26). Seeded days are Sat Oct 24 to Wed Oct 28; Thu Oct 29 and Fri Oct 30 still need content (lesson, puzzle, prompt). A word appears in only one daily deck.
- Because of the loop, a deck is all new words only in a user's first week. After that it acts as review. That's fine for the demo.
- **Today's Games:** about ⅔ of the words from the daily deck and ⅓ from the user's all-time bank. New users get **starter words** instead (hola, gracias, amigo…; `starter: true` on `words`).
- **Skill Exercises:** built from the all-time bank, least familiar words first.

**Phases** (each one is tested before the next):
- [x] 0. Weekly loop: `ProgressRules.contentDay` matches by weekday (tests in `ContentDayTests`).
- [x] 0b. All 7 decks rebuilt with 10 words each that appear in no other deck (70 deck words, 83 words in total). Added Thu Oct 29 "En el Trabajo" and Fri Oct 30 "¡Por Fin Viernes!" (lesson, puzzle, prompt). Each Word Guess answer is a word from that day's deck. New word categories, one per theme: Shopping, Around Town, Home, Celebrations, Work, Free Time (in `schemas.js` and `ProgressTabRules.knownCategories`). Verbs stay "Daily Verb" and expressions stay "Culture & Idioms". `check-seed.js` now fails if a word is in two decks or a Word Guess answer isn't from that day's deck. Old words that left the decks (taza, además…) are kept, because demo progress and exercises still use them.
- [x] 1. Word tracking plumbing:
  - `record(_:minutes:words:)` (FirestoreService and AppState) takes per-word results (`[VocabAnswer]`) and updates `wordProgress` in the same transaction as XP. `ProgressRules.mergedAnswers` keeps one answer per word: a word is correct only if every answer about it was. Send results once, when an activity finishes.
  - `ProgressRules.leastFamiliarFirst` orders the bank: due words first, then lower status, lower accuracy, seen fewer times, longest since last review, then word ID.
  - 24 starter words (`starter: true`, category "Basics", A1) and `FirestoreService.starterWords`. `check-seed.js` keeps starter words out of the daily decks.
  - **Word reads are parallel and cached (Dec 9):** `FirestoreService.words(ids:)` sends its 30-ID chunks together (it used to wait for each in turn: about 5 round trips for 149 words, on every Progress reload and Today load) and keeps the words it has read in `wordCache`, since word content only changes when the seed script runs. After re-seeding `words`, relaunch the app. `lessonDeck` sends its chunks together too.
  - Tests are in `WordBankTests`. DEBUG `-smokeWrite YES` also records a right answer for `w_hola` and checks that it reaches the word bank.
  - **Not wired into screens yet:** each game and exercise starts sending `words:` when it's reworked in Phases 3–4.
- [x] 2. Daily deck = the day's 10 themed words, the same for everyone (`ProgressRules.dailyDeck`, tests in `DailyDeckTests`). There's no review mix any more; reviewing moves to exercises (Phase 3). Deck words the user has seen before (the same weekday last week) still show the aqua "Review" chip. `lessonDeck(uid:language:lesson:)` no longer takes `today`. `reviewRatio` is removed from `VocabLesson`, `schemas.js` and the seed. `dueReviews` stays for Phase 3. **Seed only after this branch is merged:** the app on `main` still expects `reviewRatio`, so Today would fail to load for teammates.
- [x] 3. Exercises built from the least familiar words: `Services/ExerciseBuilder.swift`, with tests in `ExerciseBuilderTests.swift`.
  - **Where the words come from:** `TodayModel` ranks the user's `wordProgress` with `leastFamiliarFirst`, then adds starter words, and builds all 9 exercises (3 types × easy/medium/hard).
  - **Definition Match:** `term` ↔ `definitionEn`.
  - **Fill in the Blank:** the word is blanked out of its `example`, with `exampleEn` as the English line. Words that only appear conjugated in their example are skipped. Wrong choices use the same part of speech, and the same gender for nouns, but always come from a **different `category`** than the answer, so only one choice makes sense even with the English hidden (Dec 8). If there aren't enough, any single word from another category is used. If there still aren't enough, the word is skipped.
  - **Sentence Builder:** build `example` from shuffled tiles. Medium adds 1 decoy tile and hard adds 2. Decoys are close wrong words, closest first: a swapped article or pronoun ("la" for "el", "tú" for "yo"), then the item's word swapped for one of the same part of speech (same gender for nouns), then any word. They keep the punctuation of the tile they copy ("¿Dónde" → "¿Cuándo") and never repeat a word in the sentence. Tiles have no end marks (". ! ? …"), so the full stop doesn't give away the last word; opening "¿ ¡" and commas stay.
  - **Size by difficulty:** easy/medium/hard have 3/4/5 items (Definition Match: 4/5/6 pairs). Fill in the Blank has 3 choices on easy and 4 otherwise. Sentence Builder sentences are 3–5 / 4–7 / 6–9 words (the ranges overlap so every level has enough sentences, and hard never gets a 3-word sentence).
  - **Different words per difficulty (Dec 9):** easy, medium and hard of a type never share a word, so playing one doesn't give away the answers of the next (`ExerciseBuilder.buildLevels`). The levels take turns down the ranked list (easy, medium, hard, easy, …), each taking its next unused word that fits it (e.g. a sentence of the right length), so every level gets one of the 3 least familiar words. If a level runs out of unused words (a small bank, like a new user's starter words), it reuses words from the other levels rather than falling back to the seeded exercise. Different *types* can still share a word (it tests a different skill). Wrong choices and decoys still come from the whole pool.
  - **Same order all day (Dec 9):** answers change `wordProgress`, so re-ranking after a relaunch could move words between levels. The first load of the day saves the order on the device (`UserDefaults` `exerciseOrderDay` / `exerciseOrderIds`); later loads that day keep it, with words new since then added last (`ProgressRules.keepingEarlierOrder`). DEBUG: `-printWordRanking YES` prints the order with each word's status and accuracy to the Xcode console.
  - **Same all day:** shuffles are seeded by day, type and difficulty.
  - **IDs:** `gen_{type}_{difficulty}` (e.g. `gen_fillBlank_easy`); these go into `dailyLog.exercisesCompleted`.
  - **Word bank:** `ExerciseView` sends each item's first-try result through `record(..., words:)`. Hinted items count as wrong. Definition Match now reports per pair.
  - **Fallback:** if building fails or too few words fit, Today shows the seeded `exercises`.
- [x] 4. Games mix the daily theme with the user's words: `Services/GameMix.swift`, with tests in `GameMixTests.swift`.
  - **Connections:** keeps the day's 3 themed groups and swaps the easiest (yellow) group for a **personal group**: 4 words from one category of the user's bank, with a Spanish label such as "En casa" or "De compras". New users get starter words ("Palabras básicas"). 12 daily + 4 known tiles is the closest whole-group split to ⅔ / ⅓.
  - **What the personal group avoids:** today's deck words, categories in today's deck, and tiles already in the other groups. It's seeded by day.
  - **Saved with the game:** `GameResult.personalGroup`, so a game in progress never changes. Games saved before this keep the seeded puzzle.
  - **Word Cookies** is the same for everyone.
  - **Word bank:** both games send results when they first finish. In Connections, a tile counts as right if its group was found without a hint; only tiles with a word doc are tracked. Word Cookies sends found words too (see "Word Cookies").
  - **Not changed:** Crossword stays handwritten. It's Jessica's V2 game.

Touches teammates' screens (vocab lesson: Sean, Connections: Jessica, Word Guess: Sai). Tell them before merging.

**Tests for the word bank logic (Dec 4, Arielle).** All pure Swift, no Firebase, no UI:

| File | What it covers |
|---|---|
| `ProgressRulesTests.swift` | `WordBankTests` (merging answers, `leastFamiliarFirst`), `WordStatusTests`, `DailyDeckTests`, `ContentDayTests` |
| `ReviewScheduleTests.swift` | Review interval per status (1/1/3/7 days), status earned by right answers (3 → familiar, 6 → mastered), demotion, `isLearned`, `accuracy` (0 when never answered), `dayKey(adding:to:)` incl. leap day |
| `ExerciseBuilderTests.swift` | Blanks, decoys, item counts, least-familiar-first, same exercise all day |
| `ExerciseSettingsTests.swift` | IDs `gen_{type}_{difficulty}` are unique (they go into `dailyLog.exercisesCompleted`), choice and sentence limits per difficulty, `bareForm`, `core` / `replacingCore`, seeded shuffles |
| `GameMixTests.swift` | Personal Connections group, swapping it into the puzzle, results both games send |
| `TodayModelTests.swift` | Which exercise a row opens (built from the bank, else seeded of that difficulty, else any of that type), which Connections a user gets (today's personal group for a new game; the **saved** group for a game in progress or finished; the seeded puzzle for a game saved before personal groups), the x/3 games counter, Toto's greeting |

- **Test seam:** `TodayModel`'s content properties (`deck`, `puzzle`, `exercises`, `built`, `personalGroup`, `bankAndStarters`, `lesson`) are `internal(set)` instead of `private(set)`, so `TodayModelTests` can fill a model without Firestore. `load` is still the only writer in the app. `load` and `FirestoreService.lessonDeck` / `starterWords` / `record(..., words:)` need Firestore, so they are only covered by the DEBUG `-smokeWrite YES` run.
- **No logic changed.** Writing these tests found no bugs; all 341 tests pass.

### Demo mode (Dec 4, 2026, Arielle)
For demos and testing: reset an account to square one, or fill it with a ready-made account. Everything runs in the app on the signed-in user's own documents (the rules already allow that), so there is no backend change.

**Where it is**
- **Onboarding, first page:** a quiet "Use demo instead" under GET STARTED asks for **Demo with data** or **Empty demo**. Hidden during Settings' "Replay".
- **Settings → Demo Mode:** **Load** (demo with data) and **Reset** (back to onboarding), each behind a confirm alert. Both erase the current progress.

**What each one does** (`Services/DemoService.swift`, `AppState.resetAccount / loadDemo / startEmptyDemo`)
| Action | Result |
|---|---|
| Reset | Deletes `users/{uid}` and its `progress`, `wordProgress`, `dailyLog` and `friends`. The profile listener sees no user, so `RootView` shows onboarding. Also forgets the onboarding answers kept on the device and turns the daily reminder off |
| Demo with data | Clears the Word Log, logs and friends, then writes the demo in **one batch** (all or nothing). The profile and progress documents are overwritten, never deleted, so the app doesn't flash onboarding |
| Empty demo | The normal "finish onboarding" write with default answers: name "Demo", Spanish, A1, 0 XP, the starter friends |

**The demo with data** (`Services/DemoData.swift`, pure and tested in `DemoDataTests`)
- **Sofía's profile in all four languages**, so switching language in Settings still shows demo data. Spanish is B1, 1,245 XP, 14-day streak; fr / it / pt are A2, 420 XP, 6-day streak.
- **Word Log:** up to 75 words per language, id-sorted, with a repeating mix of 2 mastered / 3 familiar / 4 learning / 1 barely seen per 10. Each word's counts earn exactly its status (`ProgressRules.status(forCorrect:)`), it was last reviewed 1–12 days ago and comes back after its interval, so some are due. French, Italian and Portuguese only have 14 seeded words each, so their logs are short. More words need more seed content.
- **Daily logs:** one per day for the streak, ending **yesterday**, then every other day back to 28 days. Today is left free to play.
- **Dates are relative to today**, not copied from the October seed, so the demo is always current.
- **Friends:** Maya, Lucas and Elena (accepted).

**Fake friend XP.** The seeded friends' progress documents are stuck in last October's week and the app can't write another user's data, so the leaderboard would only show you. Accounts with `users/{uid}.demo == true` (both demo kinds set it; a normal account never has it) show those three friends with made-up XP for the current week: each has a base (Maya ≈385, Elena ≈270, Lucas ≈150) ±30 from a seeded generator keyed on the week, so it's stable all week and changes the next. Reset deletes the user doc, so the flag goes with it. Normal accounts still see the stale seeded XP; refresh it by editing the friends' `progress` docs in the console if you need real data.

**Reloading.** `AppState.contentVersion` goes up after a reset or demo load. Today, Progress and Friends include it in their load key, so they reload instead of showing old data.

**DEBUG:** `-demo reset | full | es | fr | it | pt` runs the same code from the launch arguments (results print with 🎭). Remove the argument afterwards or it fires on every launch.

**Not covered:** the Firestore writes themselves (they need a live project); try them with the buttons or `-demo`. Posts and likes the account created are outside the user document and stay after a reset.

### Word Cookies (started Nov 24, 2026, Sai)
A new daily game on branch `add-word-cookie`. It replaced Word Guess (see "Word Guess removal").

**How it plays:**
- The day's letter tiles sit in a circle. The player drags across them to spell Spanish words.
- A grid of blank slots shows how many words there are and how long each one is.
- A found word fills its slots and shows its English translation.
- The game ends when every word is found. Shuffle rearranges the tiles.

**Decisions (Nov 24):**
- **Base word:** each day's seed picks one word from that day's deck. It must be a single word (no phrases) with 6–9 letters. It's picked by hand in `dailyPuzzles.json`, not "the longest", so **everyone gets the same puzzle**.
- **Word list:**
  - Hand-picked in the seed, with English written by hand: 5–6 words of 3+ letters, including the base word. (Was 5–8; cut to 6 per day on Nov 27 because 8 felt like too much for one daily game. Kept every base word and every word with a `wordId`.)
  - Only the base word has to come from the deck. The other words are everyday words (A1–A2) spelled from its letters, so B1 learners already know most of them.
  - **Dictionary forms only:** singular nouns, infinitive verbs, masculine singular adjectives (*rosa*, not *rosas*; *ser*, not *eres*). `check-seed.js` can't tell a plural from a dictionary form, so whoever writes the list has to keep to this.
  - Spanish stays neutral between Spain and Latin America (e.g. no *mesero*).
  - The app has no dictionary, so a real word that isn't on the list just shakes.
- **Letters:**
  - Tiles are uppercase with every accent dropped (á→A, è→E, ç→C), except letters that are their own letter, i.e. Ñ. This works for any language, so new languages need puzzles, not code.
  - Each tile is used at most once per word.
- **Base words (Nov 27):** Sat sobremesa · Sun regatear · Mon atardecer · Tue ascensor · Wed sorpresa · Thu compañero · Fri descansar.
- **Hints:**
  - A hint reveals the leftmost hidden letter of the first unfound word that still has 2+ hidden letters, so a hint never gives a whole word away.
  - There are at most 5 per puzzle (was 3; raised Dec 6 to make the game easier), and each costs the usual −5 XP (`ProgressRules.gameXP`).
- **Clues (Dec 6):** tapping an unfound word's slots pops up a card under the board with its length and English (e.g. "Clue · 4 letters" / "kiss"), never the Spanish; it closes on tap, when a new word is started, or when a found word is tapped. (Was a line in the pill above the letters; made a popup on Dec 6 so it's easier to notice.) Clues are free and unlimited: they don't count as hints, cost no XP, and don't change whether the word counts as correct in the word bank.
- **Score:** always 1.0, since you can't lose. XP is 30 − 5 × hints.
- **Word bank:** found words with a `wordId` (always including the base deck word) go to `record(..., words:)` the first time the game finishes. A word counts as correct if none of its letters were revealed by a hint.
- **Doesn't use Word Guess code:** Word Cookies has its own normalization, preview, info text and save code. (`GameRules.normalize` was deleted with Word Guess; nothing else used it.)

**Data:**
- `dailyPuzzles.wordCookies` = `{ baseWordId, letters, words: [{ word, en, wordId? }] }`. It's optional, so days seeded before it still load.
- Saved as `dailyLog.games.wordCookies`, with two new optional `GameResult` fields:
  - `foundWords`: normalized words, e.g. `"TAREA"`
  - `revealedLetters`: hint cells as `"WORD:index"`, e.g. `"TAREA:0"`, one string each, since Firestore doesn't allow arrays inside arrays
- `hintsUsed` is reused.

**Steps:**
- [x] 1. Data model: `WordCookiesPuzzle` / `WordCookiesWord`, `DailyPuzzle.wordCookies`, `GameResult.foundWords` / `revealedLetters` in Swift, `schemas.js` and this doc. `check-seed.js` accepts the `wordCookies` game key, with score 1.0.
- [x] 2. Seed: base words and lists approved and seeded to Firestore (Nov 27). `dailyPuzzles.json` has 42 words (6 per day, trimmed from 52 and re-seeded on Nov 27); 10 link to a `words` doc. `check-seed.js` now requires `wordCookies` on every day and checks:
  - the base word is in that day's deck, is one word, and has 6–9 letters
  - `letters` is the base word's tiles, and the base word is in `words` with its `wordId`
  - there are 5–6 words; each fits in the base word's letters (counting repeats), has 3+ letters, isn't repeated, and has a non-empty `en`
  - every `wordId` exists and is the same word
- [x] 3. Rules: `Features/Games/WordCookies/WordCookiesGame.swift`, `ProgressRules.wordCookiesScore`, `GameMix.wordCookiesAnswers(rows:foundWords:hintedWords:)`, 23 tests in `WordCookiesGameTests.swift` (Nov 27, 286/286 pass).
- [x] 4. Screen (Nov 27): `WordCookiesView.swift` + `WordCookiesBoard.swift` (layout math, 11 tests in `WordCookiesBoardTests.swift`). Laid out like the real game: the base word alone on top, the other words in two columns below, same-size slots sized to fit so the board never scrolls. An indigo pan of 3D tiles with drag, round Shuffle (bottom-left) and Hint with hints-left badge (bottom-right). A found word's English shows in the pill above the pan (tap a found row to see it again); the end card lists every word with its English. Animations: found slots pop left to right, a rejected word shakes in coral and fades, a re-spelled row flashes; Reduce Motion drops the movement. Tap fallback for VoiceOver. It saves through an `onSave` closure.
- [x] 5. Today (Nov 27): `TodayRoute.wordCookies`, a card with `WordCookiesPreview` (the same top + two-column layout, letterless), `TodayInfo.wordCookies`, `"wordCookies"` added to `V1Games.keys` (counter x/3), DEBUG `-todayOpen` / `-todaySheet wordCookies`.
- [ ] 6. Docs: `docs/guides/app-guide.md` (done Nov 27: screens table, data + seeding, DEBUG arguments). Still to do: tell Arielle (Today, word bank) and relturu (seed) before merging.
- [ ] 7. Easier (Dec 6, branch `feature/word-cookies-clues-hints`): tap an unfound row for its English clue, and 5 hints instead of 3. Screen and rules only, no seed change.

### Word Guess removal (Nov 28, 2026, Sai)
Word Cookies replaced Word Guess, so Word Guess is removed from the app on branch `remove-word-guess` (made from `add-word-cookie`). Code only: **`dailyPuzzles.wordGuess` stays in Firestore, `firebase/seed/`, `schemas.js` and `check-seed.js` until every teammate has merged this.** `main`'s `DailyPuzzle.wordGuess` is required, and `seed.js` replaces whole docs, so removing it from the seed now would stop Today loading on older branches. The app ignores the extra field.

- [x] 1. Today: Word Guess card, preview, route, info and DEBUG options removed; the counter is x/2 (`V1Games.keys` = Connections, Word Cookies). (`d0a818a`)
- [x] 2. Deleted `Features/Games/WordGuess/` and `WordGuessGameTests.swift` (33 tests). Nothing else used them. (`747b625`)
- [x] 3. Removed the Word Guess half of `GameRules` (`LetterResult`, `normalize`, `feedback`, `isSolved`), `ProgressRules.wordGuessScore` and `GameMix.wordGuessAnswers`, plus 8 tests. `normalize` was only used by `wordGuessAnswers`. Kept `GameRules.blackSquares` (Crossword preview). (`fe63c56`)
- [x] 4. Removed `WordGuessPuzzle` and `DailyPuzzle.wordGuess`. Kept `GameResult.guesses` so older daily logs still decode. (`77bf53d`)
- [x] 5. Leftovers: DEBUG smoke test, comments, `ProgressTabRulesTests` example keys; the tab-bar height note moved into `WordCookiesView`. (`77bf53d`)
- [x] 6. Onboarding (Arielle's screen, agreed): the favourite-games step offers Word Cookies instead of Word Guess, and it's preselected. (`25a0d3f`)
- [x] 7. Docs: this section, `CLAUDE.md`, `app-guide.md`, `porting-guide.md`, `word-cookies-handoff.md`.
- [x] Final check: all tests pass (260 on Nov 29), then play Connections and Word Cookies and check the Crossword preview on the simulator.
- [x] Dec 10 (branch `cleanup/word-guess-leftovers`): removed `wordGuess` from `dailyPuzzles.json`, `dailyLog.json` (with `xpEarned` lowered to match), `schemas.js` and `check-seed.js`; Word Guess screenshots and doc mentions; the `wordGuess` comments and test key in Swift; `GameResult.guesses` (old logs in Firestore still decode, since unknown fields are skipped); the sample Word Guess card in `FriendsModel`.
- [ ] Re-seed `dailyPuzzles` and `dailyLog` so the live database matches. Not done yet: ask Sai first.

### Celebrations (started Dec 1, 2026, Sai)
Sounds, praise and confetti for every game and exercise, branch `animations`. Praise is in the language being learned, with the English underneath, so it teaches a little too.

**Three levels:**

| Level | When | What happens | Confetti | Toto |
|---|---|---|---|---|
| 1. Correct | Every right answer | Pop-up praise word (e.g. **¡Bien!** / Good!), two-note chime | No | No |
| 2. Combo _(was "Streak" until Dec 4)_ | Every 3rd right answer in a row (3, 6, 9…) | Bigger yellow pop-up with **COMBO ×3** above the word (**¡Genial!**, **¡Increíble!**…), three-note chime, heavy haptic | No | No (peek only if approved, see below) |
| 3. Finish | The activity is done | `CelebrationOverlay`: confetti, dancing Toto, **¡Lo lograste!** (or **¡Perfecto!** for a perfect run), arpeggio | Yes | Dancing |

- **Wrong answer:** soft two-note "bloop", and the combo starts again. The game keeps its own shake. Nothing negative is said.
- **What counts as one answer:** a word (Word Cookies, Mini Crossword across/down word), a group (Connections), a pair (Definition Match), an item (Fill in the Blank, Sentence Builder). The last answer of an activity gets level 3 instead of level 1/2.
- **Hints are neutral:** an answer solved with a hint gets no praise and doesn't reset the combo (Word Cookies: a word with a hint letter; Connections: a group whose hint was opened, or auto-solved; Exercises: a hinted item or pair). If it's the last answer, the activity still finishes, just not as perfect.
- **Perfect:** Word Cookies = no hints. Mini Crossword = no hints. Connections = no mistakes and no hints. Exercises = every answer right first try, no hints. Losing Connections gets no confetti.
- **How often:** confetti and the dancing Toto once per activity; combos 0–2 times.

| Activity | Level 1 | Level 2 max | Level 3 |
|---|---|---|---|
| Connections | 4 groups | 1 | 1 |
| Word Cookies | each word | ~1 per 3 words | 1 |
| Mini Crossword | each across/down word | ~1 per 3 words | 1 |
| Fill in the Blank / Sentence Builder | 3 / 4 / 5 items | 0–1 | 1 |
| Daily Vocab | none (a lesson, not a quiz) | none | 1 |

_Definition Match left this table on Dec 8 (it was 4 / 5 / 6 pairs, 1–2 combos, 1 finish). It has no praise levels now, only the finish; see below._

**Definition Match feedback (Dec 8, Sai):** user testing said the pop-ups were too much here, so there are no praise levels: a right pair gets no pop-up, no "well done" and no combo, only the two-note chime (`CelebrationSounds.play(.correct)`, so the Sound Effects switch still mutes it). The pair itself is the feedback: the word and its meaning slide together into one full-width row at the top of the board, shown in green (`success` at 25% with a `successEdge` border), and the tiles still to match close the gaps below. Solved rows stack in the order they were matched (newest just above the tiles still in play). Taps are off during the short slide so nothing moves under a finger. A hinted pair moves the same way, but with no chime, no success haptic and a neutral (`raised`) row instead of green, since hints are neutral. VoiceOver announces "*word* matched with *meaning*". Wrong answers are unchanged (board shake, error haptic, bloop). Confetti and Toto still play once on the last pair.

**Praise words** (`Services/CelebrationRules.swift`). They rotate in order, starting at a random point each game so games don't all open with the same word. Reworked Dec 1: correct words are short (1–3 words) and about the answer, so they're said before the pop-up fades; "keep it up" belongs to combos; "you've got this"-style lines were dropped because after a right answer they sound like doubt.

| | Correct (7) | Combo (6) | Finish | Perfect |
|---|---|---|---|---|
| en | Good! · Very good! · Correct! · Exactly! · That's it! · Well done! · That's the way! | Great! · Amazing! · Excellent! · Fantastic! · Keep it up! · What a combo! | You did it! | Perfect! |
| es | ¡Bien! · ¡Muy bien! · ¡Correcto! · ¡Exacto! · ¡Eso es! · ¡Bien hecho! · ¡Así se hace! | ¡Genial! · ¡Increíble! · ¡Excelente! · ¡Fantástico! · ¡Sigue así! · ¡Qué combo! | ¡Lo lograste! | ¡Perfecto! |
| fr | Bien ! · Très bien ! · C'est juste ! · Exactement ! · C'est ça ! · Bien joué ! · Voilà ! | Génial ! · Incroyable ! · Excellent ! · Fantastique ! · Continue comme ça ! · Quel combo ! | Tu as réussi ! | Parfait ! |
| it | Bene! · Molto bene! · Giusto! · Esatto! · Proprio così! · Ben fatto! · Così si fa! | Grande! · Incredibile! · Eccellente! · Fantastico! · Continua così! · Che combo! | Ce l'hai fatta! | Perfetto! |
| pt | Boa! · Muito bem! · Correto! · Exato! · Isso mesmo! · Mandou bem! · É isso aí! | Ótimo! · Incrível! · Excelente! · Fantástico! · Continue assim! · Que combo! | Você conseguiu! | Perfeito! |

**Exercises, end:** the confetti plays on the final answer. When it closes (Continue, a tap, or after 3.8s), the exercise saves and the recap opens, the same as tapping Finish (`finishRequest`).

**Sound:** tones are made in code (no audio files, nothing to license). Chimes only: the praise word used to be read aloud, but that was removed Dec 4 (the pop-up stays hidden from VoiceOver; the chime marks the answer). The audio session is set to `.ambient` only if nobody has chosen a category yet, so it mixes with the user's music; the "Sound in silent mode" item can still set `.playback`. **Mute:** everything checks `UserDefaults` `soundEffectsOn` (missing = on), set by the "Sound Effects" switch in Settings › Preferences. DEBUG: `-soundEffectsOn NO`.

**How long:** level 1 pop-ups stay 1.5s, combos 1.8s, the finish 3.8s (`Celebrations.correctSeconds` etc.; lengthened Dec 1 because they were easy to miss on a slow simulator). The audio engine and tones are prepared when a screen opens, so the first sound doesn't freeze the screen. A pop-up only belongs to its own answer: it's cleared once it fades, and moving to the next exercise question clears it straight away, so it never comes back on the next question.

**End screens:** Toto is the proud pose with `MascotView(lively: true)`: his head shakes side to side and his eyes glance left and right, on a loop. With Reduce Motion on he stays still. Used on the exercise recap, the Word Cookies end card and the vocab Session Review.

**Daily Vocab finish:** the Session Review opens with the level 3 celebration (title in the learning language). In the confetti pop-up, under the praise: **"Good job! Play games to practise these words."** It's a suggestion only: nothing opens by itself, and "Back to Today" stays the only button, so the player chooses what to do next. The line is always the same because the Daily Vocab will have to be done first (planned change, not built yet). The level-up sheet waits until the confetti is done.

**How a screen uses it** (`Components/Celebrations.swift`):
```swift
@State private var celebrations = Celebrations()
celebrations.correct()               // each right answer (not the last one)
celebrations.wrong()                 // each mistake
celebrations.finish(perfect: …)      // the activity is done
.celebrations(celebrations)          // on the screen's root view
```

**Steps:**
- [x] 1. This section.
- [x] 2. Rules: `CelebrationStreak` (renamed `CelebrationCombo` Dec 4), `Celebration.praise(in:)`. 7 tests in `CelebrationRulesTests.swift` (279/279 pass, Dec 1).
- [x] 3. Sounds: `CelebrationSounds` with the `soundEffectsOn` flag.
- [x] 4. Level 1/2 pop-up (`PraisePopup`), previews "Try it" and "Pop-ups".
- [x] 5. Toto peek: `TotoPeek`, **preview only** ("Toto peek"). Not used in any game until Sai approves it.
- [x] 6. Finish: reuses `CelebrationOverlay` from `ConfettiView.swift`.
- [x] 7. Word Cookies: found word → correct (neutral if it had a hint letter), last word → finish (perfect = no hints), "not on the list" / too short → wrong. Replaces the old "All words found!" overlay.
- [x] 8. Vocab Session Review: celebration, the "Good job! Play games…" line, level-up after confetti. (Sean's screen: tell him before merging.)
- [x] 9. Connections (Jessica's screen): group → correct (neutral if hinted or auto-solved), wrong / one away → wrong (the Toto toast stays), win → finish. Replaces the old win overlay.
- [x] 10. Exercises (Arielle's screens): the boards report each answer through `onAnswer(_:isFinal:)` (`ExerciseAnswer`: right / wrong / hinted) and `ExerciseView` turns them into celebrations; the final answer is the finish. Replaces the "+10 XP!" overlay (the recap still shows XP).
- [x] 11. Mini Crossword (Jessica's screen, Dec 3): a word that becomes all right (typed or with a hint) → correct, neutral if a hint filled one of its squares (`hintedCells`, `usedHint`); each word only once, and words already right when the screen opens don't count (`praisedWords`). One letter where two words cross gives two. The letter that makes the whole grid right gets no pop-up: Check & Solve gives the finish (perfect = no hints). A wrong Check & Solve → wrong (the "keep trying" toast stays). End card Toto is proud + `lively`. Rules in `MiniCrosswordGame` (`solvedSlots`, `newlySolvedSlots`), 6 tests in `MiniCrosswordGameTests.swift`. Also: `CelebrationSounds` falls back to `play()` / `connect` on iOS 26, since the crossword merge set the app's target to 26.0.
- [x] 12. Settings (Jessica's screen, Dec 4, branch `feature/celebration-sounds`): a "Sound Effects" row under Word Audio, bound to `@AppStorage(CelebrationSounds.enabledKey)`, reusing `toggleButton`. Same change: praise is no longer said aloud (chimes only).

**Ideas, not scheduled:** speech-to-text pronunciation practice (Speech framework + microphone permission); server-side XP checks with Cloud Functions.

### Progress simplification (started Dec 4, 2026, Arielle)
Users saw too many numbers (XP, CEFR level, weekly XP, streak, words, recall %, word status, quest day/tier), the quest wasn't real ("Day 28" was always today, `rewardXp` was never paid) and "streak" meant two things. Branch `feature/simplify-progress`. The Progress tab is Sai's screen: tell him before merging.

**Decisions (Dec 4):**
- **Two headline numbers: 🔥 Streak and 📚 Words.** Recall % is removed from the app (`reviewsCorrect`/`reviewsTotal` stay in the data so nothing breaks).
- **Levels are numbers based on words you know** (familiar + mastered): Level 1 0 · 2 5 · 3 15 · 4 30 · 5 50 · 6 75 (`ProgressRules.levelFloors`, sized for the 83 Spanish words). XP no longer changes the level; it fills the daily chart and the weekly leaderboard.
- **A level never drops.** New optional field `progress.bestWords` = the highest `wordsLearned` reached; the level uses `max(bestWords, wordsLearned)`. `progress.level` now stores the number as text (`"3"`).
- **Onboarding has no level question** (6 steps). Everyone starts at Level 1, 0 XP.
- **Quest Path → weekly XP line chart** (Mon–Sun, swipe between weeks; one dot per day joined by a line that stops at today). `quests/es_28day` stays in Firestore but the app stops reading it.
- **In-game streak → "combo".**
- **Word Log shows familiarity with colours. Recaps say what went up** (never what went down). **Rules sheet is 3 lines.**

**Progress:**
- [x] 1–3. Word-based levels: `ProgressRules.level(forWords:)`, `level(for:)`, `settlingLevel` (run in the `record` transaction after words change); `bestWords` on `LanguageProgress`; level text on the pill, level sheet, Progress bar, Session Review and game/exercise end screens; onboarding level step and `StartingLevel` removed. Tests: `LevelTests` (floors, never drops, old docs, XP alone doesn't level up).
- [x] 4. Progress stats: two cards, 🔥 Day streak (tap: streak cheer) and 📚 Words known (tap: level sheet). `recallLabel` and `LanguageProgress.recallRate` removed.
- [x] 5. "This Week" XP chart replaces the Quest Path: `ProgressTabRules.weeks(today:logs:)` → 8 `WeekChart`s (Mon–Sun `DayBar`s from `dailyLog.xpEarned`, future days empty), Swift Charts line in a paged `TabView` (swipe or ‹ ›), tap a day for "Tue · 45 XP · Vocab lesson · 1 game". `ProgressModel` loads `chartDays` (56) of logs and no longer reads `quests` (`FirestoreService.quest` removed; the `Quest` model stays for the DEBUG data check). Tests: `WeeklyChartTests`.
- [x] 6. Word Log: each row has a status-coloured bar and ●●○ strength dots (`ProgressTabRules.strength` = `ProgressRules.rank`), with a legend above the list.
- [x] 7. Combo: `CelebrationCombo`, `Celebration.combo`, `isCombo`, `Celebrations.comboSeconds`; the pop-up shows "COMBO ×3" (`Shown.inARow`). Last combo word: ¡Qué combo! / Quel combo ! / Che combo! / Que combo! / What a combo!
- [x] 8. Gains: `ActivityOutcome.newWords` / `strongerWords` / `streakExtended` (counted in the `record` transaction), `ProgressRules.gainSummary` → `Components/GainLine.swift` on the vocab Session Review, exercise recap and the Word Cookies, Mini Crossword and Connections end screens. Only gains; nothing on a replay. Tests: `GainSummaryTests`.
- [x] 9. Rules sheet: three lines (🔥 streak, 📚 words → level, ⭐ XP → leaderboard).
- [x] 10. Seed: `progress.json` levels from words + `bestWords` (Sofía 40 words → Level 4, Maya 62 → 5, Elena 22 → 3, Lucas 9 → 2; demo fake friends match), `schemas.js` has `bestWords: "int?"`, `check-seed.js` checks levels from words (`LEVEL_FLOORS` matches `ProgressRules.levelFloors`). `docs/sample-data.json` regenerated.
- [x] 11. Follow-ups (Dec 9): the **Rules button and sheet are removed** from Progress. The chart is titled **"Daily XP"** and has a y axis (4 gridlines with XP numbers) and no number above each point; the line is straight between days (not a smoothed curve) in the deeper orange `flameFill`; the line under it ("Today · 30 XP · Vocab lesson · 3 min") is gone. The **Word Log shows 10 words per page** (`ProgressTabRules.wordsPerPage`), most recently reviewed first.
- [x] 12. Today buttons (Dec 9): once the Daily Vocab lesson is done, its button turns dark blue ("Review", white text, no check mark) and the Play pills of **unfinished** games turn orange. A finished game is a light "Solved" pill with dark blue text (it still opens the game). Play is centred on Connections and Mini Crossword, whose previews are centred too (Word Cookies keeps Play on the right, with the preview, title and Play evenly spaced). The "Want more practice?" heading is now "Exercises". The "✓ Done" label on the vocab card is gone.

### How to Play popups (Dec 7, 2026, Sai)
One look and one rule for when the How to Play popup opens by itself. Branch `feature/word-cookies-clues-hints`.

- **Look:** `Components/HowToPlaySheet.swift` copies Connections' instructions sheet (serif title, one intro line, 4 icon rows ending in a trophy, "Got it!", medium sheet). Word Cookies and the 3 exercises use it; the old numbered exercise sheet is gone. Mini Crossword already had the same look.
- **Rule:** `.howToPlayOnFirstVisit(game, skip:)` opens it the first time each activity is opened on this phone, after the 350 ms slide-in wait. After that only "i" opens it. Flags are device-only `UserDefaults` keys `seenHowToPlay.<game>` (`connections`, `miniCrossword`, `wordCookies`, `fillBlank`, `sentenceBuilder`, `definitionMatch`). The three daily games skip a finished board without marking it seen. The old `seenWordCookiesHowToPlay` key is no longer read.
- **Reset:** Settings' Start From Scratch (`AppState.clearDeviceSettings`) calls `HowToPlaySheet.forgetSeen()`, so every popup shows again. Load Demo keeps the flags. Tests: `HowToPlayTests`.
- **Connections and Mini Crossword** switched to the shared rule on Dec 7 (Jessica agreed); they keep their own popup views, which already had the same look.

### Dynamic Type (Dec 9, 2026)
The app's text now follows the user's text-size setting (Settings → Display & Brightness → Text Size, and Accessibility → Larger Text). Before, all 268 `.font(.jakarta(…))` calls had a fixed size.

- **`AppFont`** (`DesignSystem/Fonts.swift`) replaces `Font.jakarta` / `Font.fraunces`. Write it as before: `.font(.jakarta(15, 700))`. The size is the one at the default setting; a view modifier scales it with `@ScaledMetric`, following the curve of the nearest Apple text style (`AppFont.scalesLike`), so headings grow less than small text. `TextStyle.font` (Typography) is an `AppFont` too.
- **Joined `Text`:** `Text(…) + Text(…)` can't use the modifier. Read `@ScaledMetric` yourself and call `AppFont.font(at:)` (see `ClueLine` in `MiniCrosswordView`), or use `AppFont.fixed` where scaling doesn't matter.
- **Cap:** `RootView` limits scaling to `.accessibility1` (`.dynamicTypeSize(...DynamicTypeSize.accessibility1)`). Raise it after checking layouts at the larger sizes on a device. `TactileButtonStyle`, the Play pills and the vocab button grow with the text (`minHeight`, two lines) instead of clipping; other fixed-height controls (about 40 `.frame(height:)` calls) still need checking at the larger sizes.
- **Not scaled:** SF Symbol sizes (`.font(.system(size:))`).
- `UIFont.brand` caches its fonts (`NSCache`), since views ask for the same few combinations on every redraw.

### Docs tidy (Dec 9, 2026, Arielle)
Branch `docs/repo-tidy`. Docs and file moves only, no app logic.
- [x] README rewritten as a public overview; developer setup and the Azure instructions moved to `docs/guides/getting-started.md`
- [x] New `docs/design-decisions.md`, `docs/tech-decisions.md`, `docs/testing.md` (testing layers, user testing, known issues)
- [x] Moved `app-guide.md` and `porting-guide.md` to `docs/guides/`, screenshots to `docs/screenshots/{design,firestore,api}/`, the finished Word Cookies handoff to `docs/archive/`, and the root `Tests/` Azure scripts to `Playgrounds/azure-checks/`
- [x] Removed junk: a stray `git diff` dump at the root, the duplicate root `package.json`/`package-lock.json` (use `scripts/`), and an empty `FluentIsh copy/` workspace

---

## Overview

Firestore stores everything the app owns: user profiles, progress, daily puzzle content, vocabulary and social posts. Azure Translator is only used for on-demand language help: meanings, example sentences and "what does this say?" translations. Results from Azure get cached into Firestore, so each word is looked up once rather than on every screen load.

| Layer | Holds | Screens |
|---|---|---|
| Firestore: user data | Profile, settings, per-language XP/level/streak, word mastery, daily results | Today, Progress, Settings |
| Firestore: content | Words, vocab lessons, daily puzzles, exercises, quests, daily prompts | Today, Progress, Friends |
| Firestore: social | Friends, posts, likes, leaderboard periods | Friends |
| Azure Translator | Dictionary lookups, example sentences, sentence translation, language detection | Today (info buttons, hints), Friends (prompt and posts) |
| On the device only | Active tab, search text, filters, and device preferences (dark mode, audio, reminder) in `@AppStorage` | All tabs |

The app is designed to support several Romance languages (Spanish, French, Italian, Portuguese per Settings). Every content collection carries a `language` field, and progress is stored per language.

## Firestore setup steps

The free Spark plan covers everything below. Azure is billed separately, so you don't need to upgrade Firebase.

1. **Create the project.** In the Firebase console, add a project, then add an iOS app using your Xcode bundle ID. Download `GoogleService-Info.plist` and drag it into the Xcode project.
2. **Add the SDK.** In Xcode, add the firebase-ios-sdk package with Swift Package Manager and select FirebaseAuth and FirebaseFirestore.
3. **Configure on launch.** Call `FirebaseApp.configure()` in your App init or AppDelegate.
4. **Create the database.** Go to Build > Firestore Database > Create. Pick a US location; this can't be changed later. Start in test mode while building, but replace those rules before test mode expires (see below).
5. **Turn on Authentication.** Enable Anonymous sign-in for now, and add Email or Sign in with Apple later. Use the signed-in user's uid as the document ID in `users`.
6. **Seed the content.** Add one real record per collection by hand in the console, or with a one-off seed script. The rubric requires at least one populated record in each collection.
7. **Add indexes when asked.** The leaderboard query (below) needs a composite index. Firestore's error message includes a link that creates it in one click.
8. **Show the TA the data.** Take a screenshot of each populated collection (saved in `docs/screenshots/firestore/`). The TA doesn't need Viewer access to the project.

## Starter security rules

These rules let users edit only their own data, let all signed-in users read shared content, and let the leaderboard read everyone's progress.

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    function signedIn() { return request.auth != null; }
    function isMe(uid) { return signedIn() && request.auth.uid == uid; }

    match /users/{uid} {
      allow read: if signedIn();
      allow write: if isMe(uid);
      match /progress/{lang} {
        allow read: if signedIn();          // leaderboards
        allow write: if isMe(uid);
      }
      match /{sub=**} { allow read, write: if isMe(uid); }
      match /friends/{friendId} {
        // Someone can drop an incoming request into my list, but only as themselves.
        allow create: if signedIn()
          && request.auth.uid == friendId
          && request.resource.data.friendId == request.auth.uid
          && request.resource.data.status == "incoming";

        // The person I asked can flip my pending request to accepted.
        allow update: if signedIn()
          && request.auth.uid == friendId
          && resource.data.status == "pending"
          && request.resource.data.status == "accepted"
          && request.resource.data.friendId == resource.data.friendId;
      }
    }
    match /{path=**}/progress/{lang} {     // collection-group leaderboard query
      allow read: if signedIn();
    }

    // Shared content: read-only in the app, edited in the console
    match /words/{id}              { allow read: if signedIn(); }
    match /vocabLessons/{id}       { allow read: if signedIn(); }
    match /dailyPuzzles/{id}       { allow read: if signedIn(); }
    match /exercises/{id}          { allow read: if signedIn(); }
    match /quests/{id}             { allow read: if signedIn(); }
    match /dailyPrompts/{id}       { allow read: if signedIn(); }
    match /leaderboardPeriods/{id} { allow read: if signedIn(); }

    match /posts/{postId} {
      allow read: if signedIn();
      allow create: if signedIn() && request.resource.data.authorId == request.auth.uid;
      allow update: if signedIn();          // likesCount; tighten in V2
      allow delete: if isMe(resource.data.authorId);
      match /likes/{likerId} {
        allow read: if signedIn();
        allow write: if isMe(likerId);
      }
    }
  }
}
```

Shared content is read-only in the app. The seed scripts write it with the Firebase Admin SDK, which bypasses these rules, so Azure results get cached into content at seed time rather than from the app. V1 friend lists are seeded the same way. Users can also add each other from Add Friends (Friends tab or Settings): a request writes `pending` into my own `friends` and `incoming` into the other person's. The `friends/{friendId}` rule (added in the console, copied here Dec 10) allows only *creating* that `incoming` doc as myself, and flipping `pending` → `accepted` (no Accept button yet). Sending the same request twice is an update, so it's denied; the Add sheet reads my `friends` list when it opens and shows Following / Friends instead of Add for anyone already in it. Reset only clears my own `friends`, so the other person's `incoming` doc can outlive it: `sendFriendRequest` writes the two docs separately and treats "permission denied" on theirs as "already requested", then writes my `pending`. In Settings, tapping Following (`pending` + `accepted`) or Followers (`incoming` + `accepted`) opens `FriendListSheet`, which reads each person's `users/{id}` (name, @username, avatar colour) with `FirestoreService.profiles(ids:)`; `accepted` people show in both lists, marked Friends. Read-only for now (no Accept or Unfollow).

## Collection structure

The design has a `users` collection with 4 subcollections, plus 8 top-level content and social collections. Date-based documents use `{language}_{date}` IDs (e.g. `es_2026-10-24`) so the app can fetch today's document directly without running a query.

| Collection | Document ID | Feeds these wireframe boxes |
|---|---|---|
| `users` | auth uid | Greeting, Settings profile, Preferences, Daily Goal target |
| `users/{uid}/progress` | language code (`es`) | Level, total XP, weekly XP, streak, Player Stats, leaderboard rank |
| `users/{uid}/wordProgress` | word ID | All-time word bank: review chips, words known (→ level), Word Log strength, least-familiar exercises |
| `users/{uid}/dailyLog` | `es_2026-10-24` | Daily Goal minutes ring, Today's Games 0/3 status, Recent Activity, Progress "This Week" XP chart |
| `users/{uid}/friends` | friend's uid | Friends leaderboard, Friend Highlights feed |
| `words` | slug, e.g. `w_sobremesa` | Word Log, vocab lesson cards, Definition Match |
| `vocabLessons` | `es_2026-10-24` | Daily Vocab card |
| `dailyPuzzles` | `es_2026-10-24` | Connections, Word Cookies, Mini Crossword |
| `exercises` | auto ID | Skill Exercises list (Easy/Medium/Hard) |
| `quests` | `es_28day` | Unused by the app since Dec 4 (the Quest Path became the weekly XP chart); kept in the seed |
| `dailyPrompts` | `es_2026-10-24` | Daily Spanish Prompt |
| `posts` (+ `likes` sub) | auto ID | Friend Highlights, prompt answers, likes |
| `leaderboardPeriods` | `2026-W43` | Weekly Cup label and dates |

## Sample records

```jsonc
// users/u_sofia
{
  "displayName": "Sofía Martínez",
  "username": "sofia",
  "avatarInitials": "SM",
  "avatarColor": "#E8743B",
  "nativeLanguage": "en",
  "targetLanguage": "es",
  "settings": {
    "dailyGoalMinutes": 10
  },
  "createdAt": "2026-09-10T14:00:00Z"
}

// users/u_sofia/progress/es
{
  "language": "es",
  "level": "6",                  // Level 1–6 from words known (was CEFR "B1" until Dec 4)
  "xp": 1245,
  "weeklyXP": 1245,
  "weekId": "2026-W43",
  "currentStreak": 14,
  "longestStreak": 14,
  "lastActiveDate": "2026-10-23",
  "wordsLearned": 312,
  "reviewsCorrect": 1780,
  "reviewsTotal": 2000,
  "displayName": "Sofía Martínez",
  "avatarInitials": "SM",
  "bestWords": 312               // highest wordsLearned ever (added Dec 4)
}

// users/u_sofia/wordProgress/w_sobremesa
{
  "wordId": "w_sobremesa",
  "language": "es",
  "status": "familiar",          // new | learning | familiar | mastered
  "timesSeen": 6,
  "timesCorrect": 5,
  "lastReviewed": "2026-10-22T19:05:00Z",
  "nextReview": "2026-10-25"
}

// users/u_sofia/dailyLog/es_2026-10-24
{
  "date": "2026-10-24",
  "language": "es",
  "vocabCompleted": true,
  "vocabScore": 0.9,
  "games": {
    "connections": { "status": "completed", "score": 0.96, "mistakes": 1, "solvedGroups": [0, 1, 2, 3] },
    "crossword":   { "status": "notStarted", "filledCells": [], "score": null }
  },
  "exercisesCompleted": ["ex_fill_001"],
  "exerciseResults": {              // optional (Dec 8): saved once, with the first finish
    "ex_fill_001": { "hintsUsed": 0, "items": [
      { "prompt": "Yo ___ café.", "answer": "bebo", "promptEn": "I drink coffee.", "firstTry": true }
    ] }
  },
  "xpEarned": 95,
  "minutesSpent": 12
}

// users/u_sofia/friends/u_maya
{
  "friendId": "u_maya",
  "status": "accepted",           // pending | accepted
  "since": "2026-09-15T00:00:00Z"
}

// words/w_sobremesa
{
  "language": "es",
  "term": "la sobremesa",
  "lemma": "sobremesa",
  "phonetic": "/la so.βɾeˈme.sa/",
  "gender": "f",
  "partOfSpeech": "noun",
  "definitionEn": "relaxed conversation at the table after a meal",
  "category": "Culture & Idioms",
  "level": "B1",
  "example": "La sobremesa duró dos horas.",
  "exampleEn": "The after-dinner chat lasted two hours.",
  "azure": { "translations": ["after-dinner conversation"], "fetchedAt": "2026-10-20T00:00:00Z" }
}

// vocabLessons/es_2026-10-24
{
  "language": "es",
  "date": "2026-10-24",
  "title": "La Sobremesa",
  "wordCount": 10,
  "newWordIds": ["w_sobremesa", "w_cortado", "w_merienda", "w_charlar", "w_compartir", "w_invitar", "w_taza", "w_cuenta", "w_propina", "w_brindis"]
}

// dailyPuzzles/es_2026-10-24
{
  "language": "es",
  "date": "2026-10-24",
  "connections": {
    "groups": [
      { "category": "Cosas del café", "words": ["cortado", "taza", "azúcar", "leche"], "difficulty": 1 },
      { "category": "Conectores", "words": ["además", "sin embargo", "aunque", "pues"], "difficulty": 2 },
      { "category": "Verbos sociales", "words": ["charlar", "compartir", "brindar", "invitar"], "difficulty": 3 },
      { "category": "Momentos del día", "words": ["merienda", "siesta", "madrugada", "sobremesa"], "difficulty": 4 }
    ]
  },
  "crossword": {
    "size": 5,
    "solution": ["TARDE", "A#I#N", "COSTE", "O#A#R", "SUSTO"],
    "cluesAcross": [
      { "number": 1, "row": 0, "col": 0, "clue": "Parte del día después del mediodía", "answer": "TARDE" },
      { "number": 4, "row": 2, "col": 0, "clue": "Lo que cuesta algo", "answer": "COSTE" },
      { "number": 5, "row": 4, "col": 0, "clue": "Lo que sientes al ver un fantasma", "answer": "SUSTO" }
    ],
    "cluesDown": [
      { "number": 1, "row": 0, "col": 0, "clue": "Comida mexicana con tortilla", "answer": "TACOS" },
      { "number": 2, "row": 0, "col": 2, "clue": "Nunca faltan en la sobremesa", "answer": "RISAS" },
      { "number": 3, "row": 0, "col": 4, "clue": "Primer mes del año", "answer": "ENERO" }
    ]
  }
}

// exercises/ex_fill_001
{
  "language": "es",
  "type": "fillBlank",          // fillBlank | sentenceBuilder | definitionMatch
  "title": "Fill in the Blank",
  "subtitle": "Completa la Frase",
  "difficulty": "medium",
  "items": [
    { "prompt": "Después de cenar, nos gusta ___.", "answer": "charlar", "choices": ["charlar", "correr", "dormir"],
      "promptEn": "After dinner, we like to chat." }   // promptEn optional; prompt has exactly one ___
  ]
}

// quests/es_28day
{
  "language": "es",
  "lengthDays": 28,
  "days": [
    { "day": 1, "title": "Primer café", "tier": "L1", "rewardXp": 20, "mascotMessage": "¡Vamos!" },
    { "day": 28, "title": "Toto's Quest", "tier": "L3", "rewardXp": 200, "mascotMessage": "¡14 días invictos!" }
  ]
}

// dailyPrompts/es_2026-10-24
{
  "language": "es",
  "date": "2026-10-24",
  "theme": "La Sobremesa",
  "text": "En nuestra sobremesa nunca falta ________.",
  "textEn": "Our after-meal chats are never missing ________."
}

// posts/p_123
{
  "authorId": "u_maya",
  "authorName": "Maya Lin",
  "authorHandle": "maya",
  "language": "es",
  "type": "promptResponse",      // promptResponse | achievement
  "promptId": "es_2026-10-24",
  "badge": "BEST FILL-IN OF THE DAY",
  "text": "En nuestra sobremesa nunca falta un cortado bien cargado y risas.",
  "likesCount": 18,
  "createdAt": "2026-10-24T13:32:00Z"
}

// posts/p_123/likes/u_sofia
{ "likedAt": "2026-10-24T14:00:00Z" }

// leaderboardPeriods/2026-W43
{
  "label": "Weekly Cup",
  "startDate": "2026-10-19",
  "endDate": "2026-10-25"
}
```

For the rubric's JSON document, remove the `//` comments, since real JSON doesn't allow them. The crossword grid is stored as one string per row, with `#` for black squares, because Firestore can't store an array inside an array.

## Key queries

- **Today screen:** read `vocabLessons/{selectedLanguage}_{today}`, `dailyPuzzles/{selectedLanguage}_{today}`, `users/{uid}/dailyLog/{selectedLanguage}_{today}`, and `users/{uid}/progress/{selectedLanguage}`.
- **Due review words:** query `wordProgress` where `language == "es"` and `nextReview <= today`. This needs a composite index on language + nextReview. Since Nov 22 the vocab deck no longer uses it; Skill Exercises will (word bank restructure, Phase 3).
- **Global leaderboard:** run a collection-group query on `progress` where `language == "es"` and `weekId == "2026-W43"`, ordered by `weeklyXP` descending. This needs a composite index. When a user earns XP and their `weekId` isn't the current week, the app first resets `weeklyXP` to 0 and updates `weekId`.
- **Friends leaderboard:** read the uids in `users/{uid}/friends`, then fetch `users/{friendId}/progress/{selectedLanguage}` for each friend.
- **Friend Highlights:** query `posts` where `authorId in [friend uids]`, ordered by `createdAt` descending. An `in` filter accepts up to 30 values, so split larger friend lists into batches.

## Swift structs

There is one Codable struct per document type, plus a struct for each nested object. `@DocumentID` fills in the document's ID when the app reads it. Dates stored as `"2026-10-24"` strings stay as `String`. Timestamps use `Date`, which Firestore converts automatically.

```swift
import FirebaseFirestore

// MARK: - User data

struct AppUser: Codable, Identifiable {
    @DocumentID var id: String?
    var displayName: String
    var username: String
    var avatarInitials: String
    var avatarColor: String
    var nativeLanguage: String
    var targetLanguage: String
    var settings: UserSettings
    var createdAt: Date
    var demo: Bool? = nil              // true for a demo account (see "Demo mode"); absent otherwise
}

struct UserSettings: Codable {
    var dailyGoalMinutes: Int
}

struct LanguageProgress: Codable, Identifiable {   // users/{uid}/progress/{lang}
    @DocumentID var id: String?
    var language: String
    var level: String
    var xp: Int
    var weeklyXP: Int
    var weekId: String
    var currentStreak: Int
    var longestStreak: Int
    var lastActiveDate: String
    var wordsLearned: Int
    var reviewsCorrect: Int
    var reviewsTotal: Int
    var displayName: String
    var avatarInitials: String
    var bestWords: Int? = nil         // highest wordsLearned ever; the level uses it (added Dec 4)

}

enum WordStatus: String, Codable { case new, learning, familiar, mastered }

struct WordProgress: Codable, Identifiable {        // users/{uid}/wordProgress/{wordId}
    @DocumentID var id: String?
    var wordId: String
    var language: String
    var status: WordStatus
    var timesSeen: Int
    var timesCorrect: Int
    var lastReviewed: Date?
    var nextReview: String
}

enum GameStatus: String, Codable { case notStarted, inProgress, completed }

struct GameResult: Codable {
    var status: GameStatus
    var score: Double?
    var mistakes: Int?
    var solvedGroups: [Int]?          // Connections
    var filledCells: [String]?        // Crossword
    var hintsUsed: Int?
    var personalGroup: ConnectionsGroup? = nil   // Connections: the group from the user's word bank (GameMix)
    var foundWords: [String]? = nil              // Word Cookies: normalized words found, e.g. "TAREA"
    var revealedLetters: [String]? = nil         // Word Cookies: hint cells as "WORD:index", e.g. "TAREA:0"
}

struct DailyLog: Codable, Identifiable {            // users/{uid}/dailyLog/{lang_date}
    @DocumentID var id: String?
    var date: String
    var language: String
    var vocabCompleted: Bool
    var vocabScore: Double?
    var games: [String: GameResult]   // "connections", "crossword", "wordCookies"
    var exercisesCompleted: [String]
    var xpEarned: Int
    var minutesSpent: Int
    var exerciseResults: [String: ExerciseResult]? = nil   // by exercise ID; logs before Dec 8 don't have it

    var gamesCompleted: Int { games.values.filter { $0.status == .completed }.count }
}

struct ExerciseResult: Codable { var hintsUsed: Int; var items: [ExerciseItemResult] }
struct ExerciseItemResult: Codable { var prompt: String; var answer: String; var promptEn: String?; var firstTry: Bool }

struct Friend: Codable, Identifiable {              // users/{uid}/friends/{friendId}
    @DocumentID var id: String?
    var friendId: String
    var status: String                // "pending" | "accepted"
    var since: Date
}

// MARK: - Content

struct AzureCache: Codable {
    var translations: [String]
    var fetchedAt: Date
}

struct Word: Codable, Identifiable {
    @DocumentID var id: String?
    var language: String
    var term: String
    var lemma: String
    var phonetic: String?             // IPA transcription, e.g. "/la so.βɾeˈme.sa/"
    var gender: String?               // "m" | "f" | nil
    var partOfSpeech: String
    var definitionEn: String
    var category: String
    var level: String
    var example: String?
    var exampleEn: String?
    var azure: AzureCache?
    var starter: Bool? = nil          // true = a word almost everyone knows (hola, gracias), for new users
    var symbol: String? = nil         // SF Symbol name for the vocab card's picture hint (concrete words only)
}

struct VocabLesson: Codable, Identifiable {
    @DocumentID var id: String?
    var language: String
    var date: String
    var title: String
    var wordCount: Int
    var newWordIds: [String]             // The day's 10 themed words; each word is in one deck only
}

struct ConnectionsGroup: Codable {
    var category: String
    var words: [String]
    var difficulty: Int
}

struct ConnectionsPuzzle: Codable { var groups: [ConnectionsGroup] }

struct CrosswordClue: Codable {
    var number: Int
    var row: Int
    var col: Int
    var clue: String
    var clue_en: String? = nil        // English translation of the clue; the board falls back to `clue`
    var answer: String
}

struct CrosswordPuzzle: Codable {
    var size: Int
    var solution: [String]            // one string per row, "#" = black square
    var cluesAcross: [CrosswordClue]
    var cluesDown: [CrosswordClue]
}

struct WordCookiesWord: Codable {
    var word: String                  // as written, with accents: "área"
    var en: String                    // English shown when found: "area"
    var wordId: String? = nil         // words/{id}, if the word has a doc (updates the word bank)
}

struct WordCookiesPuzzle: Codable {
    var baseWordId: String            // the day's deck word: one word, 6–9 letters
    var letters: String               // its tiles, normalized (no accents, Ñ kept): "REGATEAR"
    var words: [WordCookiesWord]      // every answer, including the base word
}

struct DailyPuzzle: Codable, Identifiable {
    @DocumentID var id: String?
    var language: String
    var date: String
    var connections: ConnectionsPuzzle
    var crossword: CrosswordPuzzle
    var wordCookies: WordCookiesPuzzle? = nil   // optional so days seeded before Word Cookies still load
}

struct ExerciseItem: Codable {
    var prompt: String
    var answer: String
    var choices: [String]?
    var promptEn: String?             // fillBlank: English line under the sentence
}

struct Exercise: Codable, Identifiable {
    @DocumentID var id: String?
    var language: String
    var type: String                  // fillBlank | sentenceBuilder | definitionMatch
    var title: String
    var subtitle: String
    var difficulty: String            // easy | medium | hard
    var items: [ExerciseItem]
}

struct QuestDay: Codable {
    var day: Int
    var title: String
    var tier: String                  // L1 | L2 | L3
    var rewardXp: Int
    var mascotMessage: String
}

struct Quest: Codable, Identifiable {
    @DocumentID var id: String?
    var language: String
    var lengthDays: Int
    var days: [QuestDay]
}

struct DailyPrompt: Codable, Identifiable {
    @DocumentID var id: String?
    var language: String
    var date: String
    var theme: String
    var text: String
    var textEn: String?               // filled by Azure /translate at seed time
}

// MARK: - Social

struct Post: Codable, Identifiable {
    @DocumentID var id: String?
    var authorId: String
    var authorName: String
    var authorHandle: String
    var language: String
    var type: String                  // promptResponse | achievement
    var promptId: String?
    var badge: String?
    var text: String
    var likesCount: Int
    var createdAt: Date
}

struct Like: Codable, Identifiable {                // posts/{postId}/likes/{uid}
    @DocumentID var id: String?
    var likedAt: Date
}

struct LeaderboardPeriod: Codable, Identifiable {
    @DocumentID var id: String?
    var label: String
    var startDate: String
    var endDate: String
}
```

Reading a document looks like this: `let log = try await db.document("users/\(uid)/dailyLog/es_2026-10-24").getDocument(as: DailyLog.self)`. Writing a struct uses `try db.collection("posts").addDocument(from: post)`.

## Gaps in the current mapping

The wireframe annotations cover what's on screen, but several things underneath them aren't mapped. Items marked Fix are worth correcting before you submit, because the TA will compare the wireframes to the data. The rest should go on the V1/V2 feature list.

### Fix before submitting
- **Daily Goal "Updates" line.** The goal is now minutes only, so "Updates" should say "when minutes are logged from a game, lesson or exercise." The ring reads `dailyLog.minutesSpent` against `settings.dailyGoalMinutes`.
- **Word count mismatch.** Player Stats shows 312 words, while the Word Log says 10 words. Label the Word Log as "this week" or "recent," or add paging.
- **Recall % has no source.** 89% has to come from stored review counts (`reviewsCorrect / reviewsTotal`). Add those fields to the Player Stats box.

Already resolved: the second Daily Goal (0/3 games) is removed, the app uses XP everywhere (leaderboard ranks by `weeklyXP`), `audioURL` is removed in favor of on-device speech, and the Navigation Bar box is removed.

### Data the screens imply but nobody has mapped
Defaults for streaks, levels, review intervals and scoring are set in the Claude Code handoff section below, so building isn't blocked. Change them there if your team decides differently.

- **Onboarding.** V1 uses Anonymous auth, so there's no login screen, but a first-launch screen still has to set the display name, target language and starting level.
- **Streak rules.** Define what counts as an active day (any game? the daily goal?), and which time zone "today" uses. Store `lastActiveDate` and `currentStreak`, and update them when the first activity of the day is logged.
- **Level thresholds.** "Next milestone: Level B2, 1,245 / 1,500 XP" needs a table of XP cutoffs per level, either hardcoded or in a config document.
- **The 70/30 review mix.** This needs spaced-repetition fields per word (`status`, `nextReview`) and a rule for when a word becomes "familiar" or "mastered."
- **In-progress games.** If a user leaves Connections halfway through, where do their guesses go? Save partial state in `dailyLog.games`.
- **Game scoring.** Recent Activity shows 96%, 91% and 88%. Define how each game turns into a percentage (mistakes, guesses used, hints taken).
- **Puzzle content itself.** Someone has to write a Connections set and a crossword grid with clues for every day and every language. Seed about 5 days per game for the demo.
- **Skill exercise content.** The boxes map the exercise title and difficulty, but not the actual questions, answers and choices inside each exercise.
- **Word categories.** The filter chips (Connector, Café & Dining, Daily Verb, Culture & Idioms, plus one topic per daily theme since Nov 22: Shopping, Around Town, Home, Celebrations, Work, Free Time) need a `category` field on each word and a fixed list of categories.
- **Quest Path state.** Map where each day's tier color (L1/L2/L3/Mastered) comes from. This plan derives it from `dailyLog`, plus quest definitions in `quests`.
- **Mascot speech bubbles.** "¡Un cafecito y a jugar!" and Toto's quest message aren't mapped. Store them in content documents or hardcode a rotating list.
- **Adding friends.** There's no screen for finding or adding friends, accepting requests, or showing usernames (@maya). Add it to V2 if it's out of scope for V1.
- **Likes and "Best Fill-in" badge.** Store likes per user so nobody can like a post twice. Also decide who awards the badge: the most likes, or a fixed rule.
- **Achievement posts.** Posts like "Conexiones 4/4" and "250 words mastered" have to be created automatically when the event happens. Define which events create a post.
- **Moderation.** Users can post free text to friends. At minimum, add a way to report or delete a post.
- **Language switching.** XP, word progress and daily logs are stored per language. The current and longest streak carry across languages when switching.
- **Daily reminder.** The opt-in Settings toggle schedules one repeating device-local notification at the selected time (noon by default). Its message includes the user's configured daily-goal minutes; changing the goal updates the reminder. The notification is not stored in Firestore.

## Azure Translator plan

The app uses 4 Translator endpoints. They're used in two ways: ahead of time, to fill in word meanings and examples when content is seeded, and on demand, for text the app can't know in advance (hints, friends' posts, prompt answers).

### Endpoints
All requests go to `https://api.cognitive.microsofttranslator.com` with `api-version=3.0`, as a POST with a JSON array body like `[{"Text": "..."}]`. Each request sends three headers: `Ocp-Apim-Subscription-Key`, `Ocp-Apim-Subscription-Region`, and `Content-Type: application/json`.

| Endpoint | What it returns | Used for |
|---|---|---|
| `/dictionary/lookup?from=es&to=en` | Alternate translations for one word or short phrase, with part of speech and confidence | Word meanings: vocab cards, info buttons, Word Log |
| `/dictionary/examples?from=es&to=en` | Example sentence pairs for a word plus a chosen translation | "See it in context" on vocab cards and exercises |
| `/translate?from=es&to=en` | A full sentence translation | Hints, prompt meaning, "translate" on friends' posts |
| `/detect` | The detected language with a score | Checking that a prompt answer is written in Spanish |

Dictionary Lookup and Examples only translate to or from English, which is fine for English-speaking learners. They can return an empty list for idioms (e.g. sobremesa). In that case, fall back to `/translate` or the `definitionEn` you wrote yourself.

### Where each screen uses it

| Screen | Feature | Endpoint | When it's called | Cached in |
|---|---|---|---|---|
| Today | Daily Vocab info button and lesson cards | Dictionary Lookup, then Examples | At seed time for lesson words | `words/{id}.azure`, `example`, `exampleEn` |
| Today | Connections hint ("show English for 1 word") | Dictionary Lookup | On tap, costs the player XP | Session only |
| Today | Mini Crossword: "translate this clue" | Translate | On tap | Session only |
| Today | Fill in the Blank / Sentence Builder hint | Translate (full sentence) | On tap | Session only |
| Today | Definition Match pairs | Dictionary Lookup | At seed time | `exercises.items` |
| Progress | Word Log definitions | None, reads `words` | — | Already in Firestore |
| Progress | Word Log search for a word not in the log | Dictionary Lookup | On search, optional V2 | Session only |
| Friends | Daily Prompt: "what does this mean?" | Translate | At seed time | `dailyPrompts.textEn` |
| Friends | Answer check before sharing | Detect | On submit | — |
| Friends | "Translate" button on a friend's post | Translate | On tap | Session only |
| Settings | Switching to French, Italian or Portuguese | Select the language; progress and content use its code (fr / it / pt) | — | `users.targetLanguage` |

Audio for words and the speech-audio toggle aren't part of Translator. Use `AVSpeechSynthesizer` on the device with the selected language's speech locale.

### Request and response shapes

```jsonc
// POST /dictionary/lookup?api-version=3.0&from=es&to=en
[{ "Text": "charlar" }]
// returns
[{
  "normalizedSource": "charlar",
  "displaySource": "charlar",
  "translations": [{
    "normalizedTarget": "chat",
    "displayTarget": "chat",
    "posTag": "VERB",
    "confidence": 0.62,
    "prefixWord": "",
    "backTranslations": [{ "normalizedText": "charlar", "displayText": "charlar", "numExamples": 15, "frequencyCount": 120 }]
  }]
}]

// POST /dictionary/examples?api-version=3.0&from=es&to=en
[{ "Text": "charlar", "Translation": "chat" }]   // Translation = normalizedTarget from the lookup
// returns
[{
  "normalizedSource": "charlar",
  "normalizedTarget": "chat",
  "examples": [{
    "sourcePrefix": "Nos gusta ", "sourceTerm": "charlar", "sourceSuffix": " después de cenar.",
    "targetPrefix": "We like to ", "targetTerm": "chat", "targetSuffix": " after dinner."
  }]
}]

// POST /translate?api-version=3.0&from=es&to=en
[{ "Text": "En nuestra sobremesa nunca falta un cortado." }]
// returns
[{ "translations": [{ "text": "Our after-dinner chats always include a cortado.", "to": "en" }] }]

// POST /detect?api-version=3.0
[{ "Text": "un cortado bien cargado y risas" }]
// returns
[{ "language": "es", "score": 1.0, "isTranslationSupported": true, "isTransliterationSupported": false }]
```

The values above show the response shape and are illustrative only. Copy real responses from your playground into the deliverable.

### Swift structs for Azure responses

```swift
struct DictionaryLookupResult: Codable {
    let normalizedSource: String
    let displaySource: String
    let translations: [DictionaryTranslation]
}

struct DictionaryTranslation: Codable {
    let normalizedTarget: String
    let displayTarget: String
    let posTag: String
    let confidence: Double
    let prefixWord: String
    let backTranslations: [BackTranslation]
}

struct BackTranslation: Codable {
    let normalizedText: String
    let displayText: String
    let numExamples: Int
    let frequencyCount: Int
}

struct DictionaryExampleResult: Codable {
    let normalizedSource: String
    let normalizedTarget: String
    let examples: [DictionaryExample]
}

struct DictionaryExample: Codable {
    let sourcePrefix: String, sourceTerm: String, sourceSuffix: String
    let targetPrefix: String, targetTerm: String, targetSuffix: String

    var sourceSentence: String { sourcePrefix + sourceTerm + sourceSuffix }
    var targetSentence: String { targetPrefix + targetTerm + targetSuffix }
}

struct TranslateResult: Codable { let translations: [TranslationText] }
struct TranslationText: Codable { let text: String; let to: String }

struct DetectResult: Codable {
    let language: String
    let score: Double
    let isTranslationSupported: Bool
    let isTransliterationSupported: Bool
}
```

## Azure setup, playground and checklist

### Azure setup
- [ ] One teammate signs up for Azure for Students with a school email (no credit card needed)
- [ ] Create a Translator resource in the Azure portal and choose the Free F0 pricing tier
- [ ] Write down the key, the region (e.g. eastus) and the endpoint from Keys and Endpoint
- [ ] Share the key and region privately with the team; don't commit them to a public repo

### Playground
Paste the Azure response structs above into the same playground, then add this code:

```swift
import Foundation
import PlaygroundSupport
PlaygroundPage.current.needsIndefiniteExecution = true

let key = "YOUR_KEY"
let region = "eastus"
let base = "https://api.cognitive.microsofttranslator.com"

func post<T: Decodable>(_ path: String, _ body: [[String: String]], as: T.Type) async throws -> T {
    var req = URLRequest(url: URL(string: base + path)!)
    req.httpMethod = "POST"
    req.setValue(key, forHTTPHeaderField: "Ocp-Apim-Subscription-Key")
    req.setValue(region, forHTTPHeaderField: "Ocp-Apim-Subscription-Region")
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    req.httpBody = try JSONSerialization.data(withJSONObject: body)
    let (data, response) = try await URLSession.shared.data(for: req)
    if let http = response as? HTTPURLResponse, http.statusCode != 200 {
        print("HTTP \(http.statusCode):", String(data: data, encoding: .utf8) ?? "")
    }
    return try JSONDecoder().decode(T.self, from: data)
}

Task {
    do {
        // 1. Dictionary lookup: word meaning
        let lookup = try await post("/dictionary/lookup?api-version=3.0&from=es&to=en",
                                    [["Text": "charlar"]], as: [DictionaryLookupResult].self)
        guard let best = lookup.first?.translations.first else { print("No dictionary entry"); return }
        print("charlar →", best.displayTarget, "(\(best.posTag))")

        // 2. Examples for that word + translation
        let ex = try await post("/dictionary/examples?api-version=3.0&from=es&to=en",
                                [["Text": "charlar", "Translation": best.normalizedTarget]],
                                as: [DictionaryExampleResult].self)
        ex.first?.examples.prefix(2).forEach { print("  ", $0.sourceSentence, "→", $0.targetSentence) }

        // 3. Full-sentence translation (Daily Prompt)
        let tr = try await post("/translate?api-version=3.0&from=es&to=en",
                                [["Text": "En nuestra sobremesa nunca falta ________."]],
                                as: [TranslateResult].self)
        print("Prompt:", tr.first?.translations.first?.text ?? "")

        // 4. Detect language of a user answer
        let det = try await post("/detect?api-version=3.0",
                                 [["Text": "un cortado bien cargado y risas"]], as: [DetectResult].self)
        print("Detected:", det.first?.language ?? "?", det.first?.score ?? 0)
    } catch {
        print("Error:", error)
    }
    PlaygroundPage.current.finishExecution()
}
```

- [ ] Run the playground and confirm all 4 calls print parsed values, not raw JSON
- [ ] Try one French or Italian word (`from=fr`, `from=it`) to show multi-language support
- [ ] Save a sample response from each endpoint for the deliverable
- [ ] Leave the key in the submitted playground, as the rubric asks, and tell the TA it's a free-tier key. **(Canvas copy only. The repo is public, so the GitHub copy must not contain the key.)**

### Firestore deliverables
- [x] Create the Firestore database and turn on Anonymous auth
- [x] Add at least one record to every collection in the table above, including the 4 user subcollections
- [x] Paste in the security rules
- [x] Write the JSON document with one clean sample per collection, without `//` comments (`docs/sample-data.json`)
- [x] Take screenshots of each populated collection (`docs/screenshots/firestore/`; the TA doesn't need Viewer access)
- [ ] Put all structs (Firestore and Azure) in one Models.swift file for the team

### Shared deliverables
- [ ] Fix the "Fix before submitting" items in the wireframe annotations
- [ ] Label each wireframe box's source with real names: a Firestore path, an Azure endpoint, or "local state"
- [ ] Move the unmapped items above into the V1 or V2 feature list
- [ ] Tell the TA that Internal API and SwiftData don't apply, so those rows count as full credit

## Claude Code handoff

This section tells Claude Code what to build for the Sprint 3 data deliverables and in what order. The doc is the source of truth: if a field name changes, update this doc and the models together.

### Locked decisions
- **Storage:** Firestore for all app data. No SwiftData, and no internal API.
- **Auth:** Firebase Anonymous auth in V1, with no login screen. Sign-in and cross-device sync come in V2 by linking the anonymous account.
- **Device-only state:** dark mode, audio toggle and reminder settings use `@AppStorage`. Tabs, search and filters are view state.
- **Pronunciation:** `AVSpeechSynthesizer` on the device. No stored audio.
- **Scoring currency:** XP is persistent (`xp` is lifetime XP and `weeklyXP` drives the leaderboard). The vocab session review also displays a local 100-point score derived from its 0–1 recall score; it is not stored separately.
- **Daily goal:** minutes only (`settings.dailyGoalMinutes` vs. `dailyLog.minutesSpent`).
- **Language codes:** es, fr, it, pt. Spanish has the full current seed set; French, Italian and Portuguese each have a curated starter content pack.
- **Content writes:** only the seed scripts (Admin SDK) write content collections. The app reads them.

### Defaults to implement
These are reasonable starting values so building isn't blocked. The team can change them later.

| Rule | Default |
|---|---|
| "Today" | Device local date, formatted `yyyy-MM-dd` |
| Week ID | ISO week, e.g. `2026-W43`, starting Monday |
| Streak | A day counts if any XP is earned. If `lastActiveDate` is yesterday, +1; if today, no change; otherwise reset to 1 |
| Level floors (words known) | Level 1 0 · 2 5 · 3 15 · 4 30 · 5 50 · 6 75. Uses the best word count ever, so it never drops (changed Dec 4, was CEFR by XP) |
| Word status | Seen once → learning; 3 correct → familiar; 6 correct → mastered; a wrong answer drops one status |
| Review interval | learning 1 day · familiar 3 days · mastered 7 days |
| Words learned | Count of words that are familiar or mastered ("Words known" on Progress; drives the level) |
| Daily deck | The day's 10 themed `newWordIds`, the same for everyone; no review mix (changed Nov 22, was 70/30). Words seen before show as review |
| XP | Vocab lesson 30 · each game 30 × score · each exercise 10 · each hint −5 |
| Connections score | `max(0, 1 − mistakes ÷ 4)` |
| Crossword score | `max(0, 1 − 0.1 × hintsUsed)` |
| Minutes | Time on a game, lesson or exercise screen, rounded up, added to `minutesSpent` |
| Exercises | Hints are free in V1. A wrong answer can be retried. Accuracy = items right on the first try ÷ items (a hinted item doesn't count). Easy content is A2: short present-tense sentences, 3 choices, no decoy tiles. Each exercise (type + difficulty) is played once a day; reopening it shows the saved results (`dailyLog.exerciseResults`). Fill in the Blank hides the English until "Tap to see English translation" is tapped; tapping is free (not a hint). On Easy and Medium it then stays; on Hard it opens as a pop-up over the question that must be closed ("Tap to close") before answering |

### What the team does first
Claude Code can't do these steps itself, because they need your accounts or Xcode's interface.
- [ ] Create a GitHub repo and clone it _(done: public repo, see decisions above)_
- [ ] In Xcode, create a SwiftUI iOS app named FluentIsh inside the repo, then add the firebase-ios-sdk package with FirebaseAuth and FirebaseFirestore
- [ ] Create the Firebase project, add the iOS app, put `GoogleService-Info.plist` in the Xcode project, create the Firestore database and enable Anonymous auth
- [ ] Download a service account key (Project settings > Service accounts > Generate new private key) and save it as `firebase/serviceAccount.json`
- [ ] Create the Azure Translator F0 resource and note its key and region
- [ ] Install Node.js and the Firebase CLI (`npm install -g firebase-tools`, then `firebase login`)

### Repo layout
_Updated Dec 9, 2026 to match the repo. `docs/guides/getting-started.md` has the same map with one line per folder._
```
FluentIsh/
  FluentIsh/                       the app: App, Components, DesignSystem, Features/<Screen>, Models, Services, Debug
  FluentIshTests/                  unit tests (Swift Testing + one XCTest file)
  Secrets.xcconfig                 gitignored: AZURE_KEY, AZURE_REGION
Playgrounds/
  AzureTranslator.playground       Azure deliverable (key from the environment)
  azure-checks/                    standalone Swift scripts for the Azure models
firebase/
  firebase.json, firestore.rules, firestore.indexes.json
  seed/*.json                      one file per collection
  serviceAccount.json              gitignored
scripts/                           Node: check-seed, seed, verify, test-rules, enrich-azure, demo-user, export-sample
  .env                             gitignored: AZURE_KEY, AZURE_REGION
design/ai-studio/src/              the React prototype (read-only reference)
docs/
  plan.md                          this doc
  design-decisions.md, tech-decisions.md, testing.md
  guides/                          getting-started, app-guide, porting-guide
  screenshots/                     design/, firestore/, api/
  archive/                         finished handoff notes
  sample-data.json                 rubric deliverable
README.md                          project overview
CLAUDE.md                          auto-loaded context for Claude Code
```

### Build tasks, in order
1. **Repo setup.** Add a `.gitignore` covering Xcode build files, `node_modules`, `serviceAccount.json`, `Secrets.xcconfig` and `.env`. Add `Secrets.example.xcconfig` and `.env.example` with placeholder values, plus a short README. _Done when:_ `git status` shows no secrets.
2. **Models.** Copy the Firestore structs into `FirestoreModels.swift` and the Azure response structs into `AzureModels.swift`. _Done when:_ the app builds.
3. **Rules and indexes.** Write `firebase.json`, `firestore.rules` (from this doc) and `firestore.indexes.json` (below), then run `firebase deploy --only firestore:rules,firestore:indexes`. _Done when:_ the deploy succeeds.
4. **Seed data.** Write Spanish seed JSON for every collection: 5 days (2026-10-24 to 10-28) of `dailyPuzzles`, `vocabLessons` and `dailyPrompts`; at least 30 words covering every word used in lessons and puzzles, with categories; 3 exercises (one per type); 1 `quests` document with all 28 days; 4 demo users (Sofía, Maya, Lucas, Elena) with progress, wordProgress, dailyLog and friends; several posts with likes; and the current `leaderboardPeriods` week. Every crossword must be valid, with all across and down answers being real Spanish words. Every referenced ID must exist. _Done when:_ a check script finds no missing IDs.
5. **Azure enrichment.** `scripts/enrich-azure.js` reads the words seed, calls Dictionary Lookup and Dictionary Examples, and fills in `azure`, `example` and `exampleEn`. It also calls `/translate` to fill in `dailyPrompts.textEn`. It keeps the handwritten `definitionEn` when a lookup comes back empty, and reads the key from `.env`. _Done when:_ every word has an example or a clear note that none was found.
6. **Seed script.** `scripts/seed.js` uses firebase-admin with the service account to write every collection and subcollection with fixed document IDs, so re-running it doesn't create duplicates. It must convert ISO date strings in `createdAt`, `since`, `lastReviewed`, `likedAt` and `azure.fetchedAt` into Firestore Timestamps; otherwise Swift can't decode them as `Date`. _Done when:_ every collection appears in the console, and running the script twice changes nothing.
7. **Verify.** `scripts/verify.js` reads one document from each collection and checks required fields. Also add a DEBUG-only check in the app that signs in anonymously and decodes one document of each type into its struct. _Done when:_ both report success.
8. **Azure service and playground.** Write `AzureTranslator.swift` with lookup, examples, translate and detect, reading the key from `Secrets.xcconfig`. Build `AzureTranslator.playground` from the playground code in this doc. _Done when:_ all 4 calls print parsed values.
9. **Deliverable export.** Generate `docs/sample-data.json` with one clean record per collection (valid JSON, no comments), plus screenshots of the populated collections. _Done when:_ the file passes a JSON validator.

### firestore.indexes.json
```json
{
  "indexes": [
    {
      "collectionGroup": "progress",
      "queryScope": "COLLECTION_GROUP",
      "fields": [
        { "fieldPath": "language", "order": "ASCENDING" },
        { "fieldPath": "weekId", "order": "ASCENDING" },
        { "fieldPath": "weeklyXP", "order": "DESCENDING" }
      ]
    },
    {
      "collectionGroup": "wordProgress",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "language", "order": "ASCENDING" },
        { "fieldPath": "nextReview", "order": "ASCENDING" }
      ]
    },
    {
      "collectionGroup": "posts",
      "queryScope": "COLLECTION",
      "fields": [
        { "fieldPath": "authorId", "order": "ASCENDING" },
        { "fieldPath": "createdAt", "order": "DESCENDING" }
      ]
    }
  ],
  "fieldOverrides": []
}
```

### Ground rules for Claude Code
- Never commit keys, `serviceAccount.json` or `GoogleService-Info.plist`. **This repo is public.** The playground copy with a real key goes to Canvas, not GitHub.
- Don't rename fields or collections without updating `docs/plan.md` and the models together.
- Keep date-based IDs as `{language}_{yyyy-MM-dd}`.
- No arrays inside arrays in Firestore data.
- Write Spanish content at B1 level, natural and Spain/Latin-America neutral where possible.
- Ask before building app screens. This sprint covers data, the API and seeding, not UI.
