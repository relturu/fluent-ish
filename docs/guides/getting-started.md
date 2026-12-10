# Getting started (developers)

Everything you need to find your way around the repo, run the app and work with the data. For *why* things are built the way they are, see [design decisions](../design-decisions.md) and [tech decisions](../tech-decisions.md).

## Repo map

```
FluentIsh/                  Xcode project
  FluentIsh/                  the app
    App/                        AppState (sign-in, live listeners), RootView, tab bar
    Components/                 shared views: Toto, confetti, celebrations, sheets, top bar
    DesignSystem/               colours (light/dark), fonts, text styles, 3D buttons, haptics
    Features/<Screen>/          one folder per screen: Today, VocabDeck, Games/*, Exercises,
                                Progress, Friends, Settings, Onboarding
    Models/                     Codable structs that match the Firestore documents
    Services/                   FirestoreService (all reads/writes), pure rule enums,
                                AzureTranslator, demo mode
    Debug/                      DEBUG-only style guide and data smoke test
  FluentIshTests/             unit tests
firebase/                   Firestore rules, indexes and seed/*.json (one file per collection)
scripts/                    Node: validate, upload and check the seed data
design/ai-studio/src/       the React prototype the UI was ported from (reference only)
Playgrounds/                Azure Translator playground + standalone Azure model checks
docs/                       plan.md, decision docs, guides, screenshots
```

## Prerequisites

- Xcode with an **iOS 27** simulator (the deployment target)
- Node.js 18+ (for `scripts/`)
- Firebase CLI, only to deploy rules and indexes: `npm install -g firebase-tools`, then `firebase login`

## Secrets (this repo is public)

None of these are in git, and `.gitignore` keeps it that way. Ask a teammate for them **privately**:

| File | Used by |
|---|---|
| `FluentIsh/FluentIsh/GoogleService-Info.plist` | the app (Firebase iOS config) |
| `firebase/serviceAccount.json` | `scripts/` (Firebase Admin key) |
| `scripts/.env` | `scripts/` (copy `scripts/.env.example` and fill it in) |
| `FluentIsh/Secrets.xcconfig` | the app's Azure key (see below) |

Run `git status` before every commit. In Xcode, turn off **Settings → Source Control → "Add and remove files automatically"**: it stages gitignored files like `GoogleService-Info.plist`. A playground with a real Azure key goes on Canvas, never GitHub.

## Run the app

1. Put `GoogleService-Info.plist` in `FluentIsh/FluentIsh/`.
2. Open `FluentIsh/FluentIsh.xcodeproj`, pick an iOS 27 simulator, press **⌘R**.
3. On first launch the app signs in anonymously and shows onboarding. For a ready-made account, use **"Use demo instead"** on the first onboarding page or **Settings → Demo Mode**.

**⌘U** runs the unit tests. See [testing](../testing.md) for everything else.

## Work with the data

All content (words, lessons, puzzles, exercises) is handwritten JSON in `firebase/seed/`. Only these scripts write content to Firestore; the app only reads it.

```sh
cd scripts && npm install     # once
npm run check                 # validate the seed against the Swift models (run after any edit)
npm run seed:dry              # show what would change
npm run seed                  # upload (needs serviceAccount.json; never deletes)
npm run test:rules            # 12 allow/deny checks against the live security rules
node verify.js                # live database + indexed queries
```

Deploy rules and indexes with `cd firebase && firebase deploy --only firestore:rules,firestore:indexes`.

## Azure Translator

### Enriching the seed

Copy `scripts/.env.example` to `scripts/.env` and set `AZURE_KEY` and `AZURE_REGION`. `AZURE_ENDPOINT` is optional and defaults to Microsoft's public Translator endpoint. Then:

```sh
node scripts/enrich-azure.js   # --help for options
```

It adds dictionary translations and fills missing example pairs and prompt translations. Handwritten definitions and examples are kept, and a second run skips records that are already enriched. Run `npm run check` and `npm run seed` afterwards.

### Using it in the app

`AzureTranslator` has async `dictionaryLookup`, `dictionaryExamples`, `translate` and `detectLanguage`. Its configuration comes from Info.plist:

1. Create the gitignored `FluentIsh/Secrets.xcconfig` with `AZURE_KEY`, `AZURE_REGION` and optionally `AZURE_ENDPOINT`, and set it as the app target's Base Configuration.
2. In the target's build settings, map the values into Info.plist:
   ```text
   INFOPLIST_KEY_AZURE_KEY = $(AZURE_KEY)
   INFOPLIST_KEY_AZURE_REGION = $(AZURE_REGION)
   INFOPLIST_KEY_AZURE_ENDPOINT = $(AZURE_ENDPOINT)
   ```
3. Call it:
   ```swift
   let configuration = try AzureTranslator.Configuration.from(bundle: .main)
   let translator = AzureTranslator(configuration: configuration)
   let results = try await translator.dictionaryLookup(text: "charlar")
   ```

A key shipped inside an iOS app can be extracted, so this is fine for a class demo only. A production app would call Azure through its own backend.

### Standalone checks

`Playgrounds/azure-checks/` holds two Swift scripts that run without Xcode. For example, the decoding check:

```sh
swiftc -parse-as-library FluentIsh/FluentIsh/Models/AzureModels.swift \
  Playgrounds/azure-checks/AzureModelsDecodingTest.swift -o /tmp/azcheck && /tmp/azcheck
```

## Next

- [App guide](app-guide.md): folders, styling, `AppState`, `record(...)`, tests, DEBUG launch arguments
- [Porting guide](porting-guide.md): turning a prototype screen into SwiftUI
- [Data plan](../plan.md): every collection, field, rule and index
