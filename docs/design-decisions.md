# Design decisions

The choices that shape how Fluent·ish looks and feels, and why we made them. Each entry links to the section of [plan.md](plan.md) where the full details and history live.

## Principles

- **A game first, a lesson second.** Daily, bite-sized and finishable, like the NYT Games. Learning happens through play, not drills.
- **Show only gains.** Recaps say what went up (new words, stronger words, a longer streak), never what went down.
- **Few numbers.** If a number doesn't change what the player does next, we don't show it.
- **Teach a little everywhere.** Praise, greetings and clues use the language being learned, with English underneath.
- **Kind feedback.** A wrong answer gets a soft sound and a shake, never a scolding.

## Look and feel

**From prototype to native.** The UI was prototyped in Google AI Studio (React) and rebuilt screen by screen in SwiftUI (`design/ai-studio/src/`, [porting guide](guides/porting-guide.md)). We copied the look, not the behaviour. The prototype had pre-filled game boards, a Connections game you couldn't lose, exercises that never checked answers and a streak that never reset. None of that made it into the app. _(plan.md → "V1 app build")_

**Design system.** A warm cream canvas with ink text and bright accents (flame orange, purple, aqua, sunny yellow, success green, coral). Every colour has a light and dark version. Type is Plus Jakarta Sans for UI and Fraunces for serif headings, both open-licensed fonts bundled with the app. Buttons are chunky and "tactile" (3D, pressing down on tap) with haptics. A DEBUG style guide screen shows every token. ![Design system](screenshots/design/design-system-1.png)

**Toto the axolotl.** The mascot (renamed from Churro on Dec 9) is drawn in code from the prototype's SVG paths, so it scales and animates: 6 moods, blinking, breathing, a dance and a proud head shake on end screens. It holds still when Reduce Motion is on. Toto greets you on Today with a daily line in your target language.

## How the day is structured

**The same theme for everyone.** Each day has one themed deck of 10 words shared by all players, so friends are talking about the same puzzle, like Wordle. Seven themed days loop weekly. _(plan.md → "Word bank restructure")_

**But the games are partly yours.** In Connections, 3 groups come from the daily theme and the easiest group is swapped for **4 words from your own word bank** (starter words for new players). That's roughly ⅔ new and ⅓ review, in a format that still feels like one puzzle.

**Exercises target weak spots.** Skill exercises are built from the words you know *least*. Easy, medium and hard use different words, so playing one level doesn't give away the next. Each exercise is played once a day; reopening it shows your results.

**Fill in the Blank keeps English hidden** until you tap "Tap to see English translation". Wrong choices always come from a different category, so only one answer makes sense even without the English.

## The games

**Word Cookies replaced Word Guess** (Nov 28). Word Guess (a Wordle-style game) needed a full dictionary to reject non-words, and it tested spelling more than vocabulary. In Word Cookies you spell several real words from one themed base word, and each word you find shows its English. Everyone gets the same hand-picked puzzle. Clues (length + English) are free and unlimited. Up to 5 hints reveal a single letter, never a whole word. _(plan.md → "Word Cookies", "Word Guess removal")_

**Mini Crossword** shows each clue in the target language. Tapping the clue switches to English (ES/EN), so beginners aren't stuck.

**How to Play** opens by itself only the first time you open each activity on a phone, then only from the ⓘ button. All games share one sheet design. _(plan.md → "How to Play popups")_

## Celebrations

Three levels, so the app doesn't feel like a slot machine: _(plan.md → "Celebrations")_

| Level | When | What happens |
|---|---|---|
| Correct | each right answer | a short pop-up word (¡Bien! / Good!) + a two-note chime |
| Combo | every 3rd right answer in a row | a bigger "COMBO ×3" pop-up + a three-note chime |
| Finish | the activity is done | confetti, a dancing Toto, ¡Lo lograste! (or ¡Perfecto!) |

- **Praise in the target language**, with English underneath, so feedback teaches a few words too.
- **Hints are neutral:** a hinted answer gets no praise and doesn't break your combo.
- **Sounds are generated in code** (no audio files to license), mix with your music, and can be turned off in Settings.
- **"Combo", not "streak".** Inside a game it used to be called a streak, which clashed with the daily streak. We renamed it.

## Progress, simplified (Dec 4)

Early testers saw too many numbers: XP, CEFR level, weekly XP, streak, words, recall %, word status and a quest tier. The 28-day quest also wasn't real. We cut it down to: _(plan.md → "Progress simplification")_

- **Two headline numbers: 🔥 Streak and 📚 Words known.**
- **Levels come from words you know** (Level 2 at 5 words, 3 at 15, 4 at 30, 5 at 50, 6 at 75) instead of XP. Grinding XP doesn't level you up; learning words does. **A level never drops.**
- **XP still exists** for the daily chart and the friends leaderboard, where it suits friendly competition.
- **The quest path became a "Daily XP" line chart** (swipe between weeks).
- **The Word Log shows familiarity** as a coloured bar and ●●○ strength dots instead of status labels.
- **No starting-level question** in onboarding (6 steps). Everyone starts at Level 1, and the level grows from real progress.

## Changes from testing

**From user testing** (V1 sessions due Nov 16, V2 usability tests in early December):

| What testers said | What we changed |
|---|---|
| Progress showed too many numbers, and "streak" meant two things | the simplification above, plus "combo" for in-game streaks |
| Definition Match pop-ups were too much | right pairs only chime and slide to the top in green, with no pop-up or combo |

**From our own playtesting:**

| What we noticed | What we changed |
|---|---|
| Pop-ups were easy to miss | longer pop-ups (1.5 s / 1.8 s / 3.8 s) |
| 8 Word Cookies words felt like too much for one daily game | 5–6 words per day |
| Word Cookies could stall you | free tap-for-English clues, and 5 hints instead of 3 |
| Hard to see what was left to do today | Today's buttons change once something's done ("Review"/"Solved"), and unfinished games turn orange |

## Demo mode

Settings and the first onboarding page can load a ready-made account (Sofía: a 14-day streak and a full Word Log in all four languages) or reset to a brand-new one. That makes demos and usability tests repeatable without touching the database by hand. _(plan.md → "Demo mode")_

## Accessibility

- Every colour has a dark-mode version. Tuning the light palette to WCAG AA contrast is in progress (PR #49).
- Animations (Toto, confetti, flip cards, tile pops) stop or cross-fade under Reduce Motion.
- Word Cookies has a tap fallback for VoiceOver, and Definition Match announces each match (built, not yet tested with VoiceOver).
- Sounds respect a Settings switch and never carry information on their own.
