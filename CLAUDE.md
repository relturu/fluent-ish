# Fluent·ish — notes for Claude Code

Fluent·ish is an iOS language-learning app with NYT-style games (SwiftUI + Firebase Firestore + Azure Translator), built for CMU 67-443.

**Before doing anything, read `docs/plan.md`.** It is the source of truth for the data model, rules, indexes and build tasks. Its top section, "Team decisions & progress", shows what's done and who owns what. Check it before starting, and tick boxes as you finish steps.

Where the other docs are:
- `README.md`: the public overview of the app (keep developer setup out of it)
- `docs/design-decisions.md`, `docs/tech-decisions.md`, `docs/testing.md`: the *why* behind the design and the code, how it's tested and known issues. Update them when a decision changes.
- `docs/guides/`: `getting-started.md` (repo map, secrets, setup, Azure), `app-guide.md` (building a screen), `porting-guide.md` (prototype → SwiftUI)
- `docs/screenshots/`, `docs/archive/` (finished handoff notes, kept for history)

If you're working on Azure Translator / API, see "Remaining Azure steps" in `docs/plan.md` and the Azure section of `docs/guides/getting-started.md`.

If you're touching how words are picked (vocab deck, games, exercises, `wordProgress`), read "Word bank restructure" in `docs/plan.md` first. In short:
- the daily theme is the same for everyone, and 7 seeded days loop by weekday
- each daily deck has 10 words that appear in no other deck
- in Connections, 3 groups are themed and 1 is a personal group from the user's bank (starter words for new users), saved in `GameResult.personalGroup`; Word Cookies is the same for everyone (Word Guess was removed on Nov 28, see "Word Guess removal" in `docs/plan.md`)
- exercises are built from the least familiar words
- every finished activity should send per-word results with `record(..., words:)`

## Ground rules
- **This repo is PUBLIC.** Never commit `serviceAccount.json`, `GoogleService-Info.plist`, `.env`, `Secrets.xcconfig` or any API key. Run `git status` before committing. A playground containing a real Azure key goes on Canvas, not GitHub.
- Don't rename fields or collections without updating `docs/plan.md` and the Swift models in the same change.
- Date-based document IDs are always `{language}_{yyyy-MM-dd}` (e.g. `es_2026-10-24`).
- No arrays inside arrays in Firestore data (the crossword grid is one string per row, with `#` for black squares).
- Only the seed scripts (Admin SDK) write content collections. The app only reads them.
- Spanish content is written at B1 level (easy exercises: A2) and stays neutral between Spain and Latin America where possible.
- Sprint 4 (V1) builds the app screens from the AI Studio design. Follow "V1 app build" in `docs/plan.md` one step at a time. Game, Progress, Friends and Settings screens belong to teammates: only build filler for them unless asked.
- The person you're working with wants to understand each step. Explain why, and give a test to run before moving on.
