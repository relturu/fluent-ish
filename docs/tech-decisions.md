# Tech decisions

How Fluent·ish is built, and the trade-offs behind it. The full schema, security rules, indexes and sample records are in [plan.md](plan.md). Setup steps are in [getting started](guides/getting-started.md).

## Architecture at a glance

```
SwiftUI views (Features/<Screen>)
   │  read live state            │  call when an activity ends
   ▼                             ▼
AppState ──────────────▶ FirestoreService ──▶ Firestore
 (signed-in user, live     (every read and       ▲
  profile, progress,        write, transactions)  │ Admin SDK (seed scripts only)
  today's log)                                    │
   ▲                                      firebase/seed/*.json + scripts/
   │ pure functions, no I/O
ProgressRules · GameRules · ExerciseBuilder · GameMix · CelebrationRules …
```

- **Views stay thin.** Screens read from `AppState` (`@Observable`, injected through the environment) and call `FirestoreService` when something happens.
- **Rules are pure.** Scoring, XP, streaks, levels, word ranking, exercise generation and game mixing are `nonisolated enum`s with no Firebase or UI. That's why about 400 unit tests can run in seconds without a network.
- **Azure is an add-on.** The app works fully without it; Translator enriches content.

## Platform and stack

| Decision | Why |
|---|---|
| **SwiftUI, iOS 27**, Swift Charts, Swift Testing | Course platform. Modern Observation (`@Observable`) and charts with no third-party UI libraries. |
| **Firestore for all app data**, no SwiftData and no custom server | One source of truth across devices, real-time listeners for free, and no backend to host. |
| **Anonymous auth** | No sign-up wall before the first game. The catch: deleting the app loses the account. Linking to Sign in with Apple is the planned fix. |
| **Device-only preferences** in `@AppStorage`/`UserDefaults` | Dark mode, sound, reminders and "seen How to Play" flags are per-phone settings, so they don't need a network round trip. |
| **On-device speech** (`AVSpeechSynthesizer`) | Pronunciation in four languages with no audio files to store or license. |
| **Sounds synthesized in code** | Chimes are generated tones: nothing to license, tiny app size. |
| **Synchronized Xcode folders** | Files added under `FluentIsh/FluentIsh/` compile automatically, so there are fewer project-file merge conflicts in a team of four. |

## Data model rules

- **Per-user data lives under `users/{uid}`**: `progress/{lang}` (XP, streak, level), `wordProgress/{wordId}` (the word bank), `dailyLog/{lang}_{date}` (what was done today) and `friends`.
- **Content is shared and read-only**: `words`, `vocabLessons`, `dailyPuzzles`, `exercises`, `dailyPrompts`, `leaderboardPeriods`. Social: `posts` + `likes`.
- **Date-based IDs are `{language}_{yyyy-MM-dd}`** (e.g. `es_2026-10-24`), so a day's content is a direct document read, not a query.
- **No arrays inside arrays** (Firestore doesn't allow them). A crossword grid is one string per row with `#` for black squares, and hint cells are strings like `"TAREA:0"`.
- **Everything is per language.** Content carries a `language` field and progress is stored per language, so switching between Spanish, French, Italian and Portuguese never resets anything. The current streak carries across languages.
- **New fields are optional.** Older documents must still decode. A missing optional once broke the Today screen when a required English crossword clue was added (see [testing](testing.md)).
- **Models match documents exactly.** `Models/FirestoreModels.swift` mirrors plan.md and `scripts/schemas.js`, and `check-seed.js` compares the seed against both. Renaming a field means updating all three together. Models are `nonisolated Codable`, because the project defaults to MainActor isolation and decoding happens off the main actor.

### Security rules

Signed-in users can read shared content and each other's profiles and progress (for the leaderboard). They can only write their own `users/{uid}` tree, create and delete their own posts, and add or remove their own likes. (Any signed-in user can update a post so its like count can change. Tightening that is on the V2 list.) Content collections have **no write rule at all**: only the seed scripts, using the Admin SDK, can change them. `npm run test:rules` checks 12 allow/deny cases against the live rules.

## One write per activity: `record(...)`

Every finished game, exercise or lesson calls `appState.record(...)`, which runs **one Firestore transaction** that:

1. updates today's `dailyLog` (game result, exercise results, minutes),
2. awards XP (**0 on a replay**, so the same game can't be farmed),
3. extends or resets the streak,
4. updates each word's `wordProgress` (right/wrong, status, next review date),
5. settles the level (from words known) and returns what went up for the recap.

Because it's one transaction, a dropped connection can't leave XP awarded with no log entry, or a streak extended with no XP.

## How words are picked

- **Weekly content loop.** Seven handwritten days of content. Today uses the seeded day with the same weekday, so the app always has content without anyone writing a new puzzle every day.
- **Two word banks.** The *daily bank* is the day's 10 themed words (each in exactly one deck). The *all-time bank* is every word the user has met (`wordProgress`).
- **Spaced review.** Seen once → learning; 3 right → familiar; 6 right → mastered; a wrong answer drops one status. Reviews come back after 1 / 3 / 7 days.
- **`leastFamiliarFirst`** ranks the bank: due words, then lower status, lower accuracy, fewer sightings, longest since review. Exercises are built from the top of this list. Easy, medium and hard take turns down the list so they never share a word, and the day's order is saved so it doesn't reshuffle after a relaunch.
- **Seeded randomness.** Shuffles are seeded by day, type and difficulty, so an exercise is the same all day and the same for a test.
- **Fallbacks everywhere.** If there aren't enough words to build an exercise, the handwritten seeded one is used. New users get 24 starter words.

## Content pipeline

Content is **handwritten JSON** in `firebase/seed/` (one file per collection), written at B1 level (A2 for easy exercises) and kept neutral between Spain and Latin America.

```
edit seed JSON → check-seed.js → (enrich-azure.js) → seed.js → verify.js
```

- `check-seed.js` runs over 11,000 checks: fields vs the Swift models, every ID reference, crossword grids vs clues, Connections shape, Word Cookies letters, levels and review dates.
- `seed.js` is **idempotent**: it writes only changed documents, never deletes, and runs the checker first.
- Timestamps are ISO strings in JSON and become Firestore Timestamps on upload. Calendar days stay `yyyy-MM-dd` strings.

## Azure Translator

- **Used for:** dictionary lookups, example sentences, sentence translation and language detection.
- **Cached, not called live.** Results are written into the `words` and `dailyPrompts` seed at enrichment time, so each word is looked up once rather than on every screen load, and the free tier is enough.
- **Handwritten data comes first.** Enrichment never overwrites a handwritten definition or example, so the app has complete data even without Azure.
- **The key trade-off.** For in-app calls the key comes from a gitignored `Secrets.xcconfig` through Info.plist. A key inside an app binary can be extracted, which is acceptable for a class demo only. A production version would proxy through a backend (e.g. Cloud Functions).

## Repo hygiene

- **The repo is public.** `.gitignore` covers `GoogleService-Info.plist`, `serviceAccount.json`, `.env` and `Secrets.xcconfig`. The Azure playground with a real key is submitted on Canvas only.
- **`docs/plan.md` is the source of truth** for data and rules. This file and [design-decisions.md](design-decisions.md) summarise the *why*.
