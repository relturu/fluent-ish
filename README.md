# Fluent·ish

**Daily word games that quietly teach you a language.**

Fluent·ish is an iOS app for learning Spanish, French, Italian or Portuguese through short daily puzzles, in the spirit of the NYT Games. You learn ten new words each morning, play a couple of games built around them, and practise the words you're shakiest on. Toto the axolotl cheers you on. It takes about ten minutes a day, and it should feel like a game rather than homework.

Built by a four-person team for **CMU 67-443 (Mobile Application Design & Development), Fall 2026**.

> **📋 For graders: project documentation**
> | Deliverable | Where |
> |---|---|
> | Design decisions | [`docs/design-decisions.md`](docs/design-decisions.md) |
> | Tech decisions | [`docs/tech-decisions.md`](docs/tech-decisions.md) |
> | Testing & known issues | [`docs/testing.md`](docs/testing.md) |
> | Data model, Firestore sample data & screenshots | [`docs/plan.md`](docs/plan.md), [`docs/sample-data.json`](docs/sample-data.json), [`docs/screenshots/firestore/`](docs/screenshots/firestore/) |
> | Azure Translator API screenshots | [`docs/screenshots/api/`](docs/screenshots/api/) |

| Today | Connections | Exercises | Toto |
|---|---|---|---|
| ![Today screen](docs/screenshots/design/today-1.png) | ![Connections game](docs/screenshots/design/connections-1-playing.png) | ![Fill in the blank exercise](docs/screenshots/design/fill-blank-playing.png) | ![Toto the mascot](docs/screenshots/design/mascot.png) |

<sub>Design mockups from our prototype. The SwiftUI app follows them closely.</sub>

---

## How it works

1. **A shared daily theme.** Every day has a theme ("¡A Celebrar!", "En el Trabajo"…) with ten words, the same for every player, like a daily puzzle.
2. **Games mix the day's words with yours.** Three groups in Connections come from today's theme. The fourth is built from words *you've* already met, so the game reviews your own vocabulary.
3. **Practice targets your weak spots.** Skill exercises are generated from the words you know least, at easy, medium or hard.
4. **Progress you can feel.** Two numbers matter: your 🔥 day streak and the 📚 words you know. Knowing more words raises your level, and a level never goes down.
5. **A little social.** Friends share a weekly XP leaderboard, answer a daily fill-in-the-blank prompt and like each other's posts.

## Features

- **Daily Vocab**: ten themed words as flip cards, with pronunciation, examples and picture hints
- **Connections**: sort 16 words into 4 hidden groups
- **Word Cookies**: drag across letter tiles to spell every word hidden in the day's base word
- **Mini Crossword**: a small daily crossword with clues in the language you're learning
- **Skill Exercises**: Fill in the Blank, Sentence Builder and Definition Match, each at three difficulties
- **Progress**: streak, words known, level, a daily XP chart and a searchable Word Log showing how well you know each word
- **Friends**: leaderboard, daily prompt answers and a feed
- **Celebrations**: praise in the language you're learning (with the English underneath), combos, confetti and a dancing Toto, all respecting Reduce Motion and a sound switch
- **Four languages**, with separate progress for each, light and dark mode, and a daily reminder

## Built with

| | |
|---|---|
| App | Swift, SwiftUI, Swift Charts (iOS 27) |
| Backend | Firebase Firestore, Firebase Anonymous Auth |
| Language data | Azure AI Translator (dictionary lookups, examples, translation) |
| Content pipeline | Node.js scripts that validate and upload handwritten seed data |
| Tests | About 400 unit tests (Swift Testing and XCTest), plus seed, security-rule and live-database checks |
| Design | Prototyped in Google AI Studio (React), then rebuilt natively |

## Learn more

| Document | What's in it |
|---|---|
| [Design decisions](docs/design-decisions.md) | Why the app looks and behaves the way it does, and what changed after user testing |
| [Tech decisions](docs/tech-decisions.md) | Architecture, the data model, how words are picked, and the trade-offs we made |
| [Testing & known issues](docs/testing.md) | How the app is tested, what user testing found, and current limitations |
| [Getting started](docs/guides/getting-started.md) | For developers: repo map, setup, secrets, running and seeding |
| [Data plan](docs/plan.md) | The full Firestore schema, rules and the team's working log (source of truth) |

## Team

| | Focus |
|---|---|
| **Arielle** | Firebase and data, design system, Today, onboarding, exercises, word bank, progress |
| **Sean** | Azure Translator, Daily Vocab, Friends, languages, reminders |
| **Jessica** | Connections, Mini Crossword, Settings |
| **Sai** | Word Cookies, Progress tab, celebrations, exercise difficulty |

---

<sub>Want to contribute or run it yourself? Start with **[Getting started](docs/guides/getting-started.md)**. This repo is public, so never commit keys or config files (the guide lists them).</sub>
