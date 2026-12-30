# Retold architecture

Read this before adding or moving code. When a decision changes, update this file in the same commit.

- SwiftUI, iOS 26.1, Swift 6, `@Observable`, Swift Testing
- MVVM-C screens on Clean Architecture layers, split into modules
- One repository and one local package. Modules are folders in it, never repositories or submodules of their own.

## Modules

`Modules/Package.swift` has a target per module. Groups depend downwards only: App, Features, Shared, Core.

| Group | Module | Holds |
|---|---|---|
| `Core/` | `Domain` | Recordings, books, the manuscript format, the AI's editing rules, protocols for everything outside |
| | `Navigation` | `Router` |
| `Shared/` | `DataLayer` | Files, microphone, playback, transcription, summaries |
| | `AIConnect` | TensorPass's AI Connect SDK as a `WritingAssistant`, its "AI Connect" screen and its chat |
| | `Library` | The recordings and books in memory, which every feature reads |
| | `DesignSystem` | Colours, spacing, shared components |
| | `Publishing` | A book as pages: cover, page layout, print PDF, web copy |
| `Features/` | `OnboardingFeature` | The introduction, and what is needed before the first story |
| | `RecordingsFeature` | Recorder, list, one recording |
| | `BooksFeature` | Shelf, book, writing and review, reader, the chat about a book |
| `Tools/` | `PreviewSupport` | Sample stories and played services, in debug builds only |

The app target holds the composition root (`AppContainer`), `AppCoordinator`, `RootView` and app resources.

## Rules

- A feature never imports another feature, `DataLayer` or `AIConnect`. It says what happened through its coordinator's
  `Outputs`, and `AppCoordinator` decides what comes next.
- A screen from another module is handed in as a view builder, as "AI Connect" is to `BooksFeature`.
- Coordinators, routes and flow views are `public`. Screens and view models stay internal.
- Sources sit in a folder named after the target, with its tests beside it: `Domain/Domain`, `Domain/DomainTests`.
- A module exists when two others need it or the compiler has to hold a boundary. Until then it is a folder.
- Types are on the main actor by default in modules with screens, and nonisolated by default in `Domain`, `DataLayer`
  and `PreviewSupport`.
- `Retold.xctestplan` lists every test target. A new one runs only once it is there.

## Decisions

| Date | Decision | Why |
|---|---|---|
| 2026-12-29 | One package, many targets | The compiler holds the boundaries, with one manifest to read |
| 2026-12-29 | AI Connect's tests stay in the app's test target | A web view needs a running app |
| 2026-12-29 | `AppCoordinator`'s tests stay there too | They need the app's own types |
| 2026-12-29 | Books are Markdown files, not a database | The same text is what the AI reads and edits |
| 2026-12-29 | Stories are recorded as `.aac` streams, not `.m4a` | One that was cut short still plays up to its last packet |
| 2026-12-29 | Every pause ends a file, and the parts are joined afterwards | A recorder that a phone call stopped could write over its file |
| 2026-12-29 | A recording is on disk before it is told, and `save` never creates one | A closed app loses no story, and late work can't bring a deleted one back |
| 2026-12-29 | `RecordingStore` owns all work on recordings, one at a time | Leaving a screen stops nothing, and only one speech model is in memory |
| 2026-12-30 | Whisper is the only transcription engine | It was the more accurate in our comparison and knows about a hundred languages. Everyone downloads its 217 MB once |
| 2026-12-30 | Whisper's first load belongs to its download | It took 33 seconds on a Mac, and the first story shouldn't wait for that |
| 2026-12-30 | The AI account's private key stays in the web view's storage | AI Connect keeps it there and its store holds text, so a Keychain copy would still reach the page. iOS keeps the storage inside the app and locked with the phone. Only our own page can load, and only that page can call Swift |
| 2026-12-30 | Writing that stops early gives back a draft of what is done | Every step is paid for from the reader's own plan. They keep the finished part and continue with the rest |
| 2026-12-30 | "Talk to your book" is AI Connect's own React chat on our page | It shares the client and the sign-in with the writing. The Web Components build brings a client of its own. It is a separate script that loads when the chat opens |
| 2026-12-30 | The chat edits a draft in `BookTalk`, and a new style for a chapter is a writing task of its own | The chat has six steps and eight tool calls per answer, which a chapter does not fit in |
| 2026-12-30 | Rules and what the person typed in the chat are kept in the manuscript (`<!-- rule -->`, `chat:yes`) | Every later writing has to know them, and a retelling must not undo them. Older books simply have neither |
| 2026-12-30 | The recorder gets the microphone through `RecordingDevice` | Calls, full disks and stopped recorders can be played in a test. They decide how much of a story is kept |
| 2026-12-30 | A story goes on by itself after a phone that rang, and not after a call | Someone who lets it ring in their pocket goes on telling. After a call they may not be ready |
| 2026-12-30 | A speech model that doesn't load is no longer trusted | The next one who needs it has it checked, and downloaded again if that doesn't help. Otherwise only reinstalling the app would, and that deletes the stories |
| 2026-12-30 | The phone stays awake while the AI writes | A locked phone suspends the app, and the answer that was on its way would have to be paid for again |
| 2026-12-30 | What the person had taken out of a half-written recording is kept in the manuscript (`out`, `outt`) | Writing the rest would take it for forgotten and bring it back |
| 2026-12-30 | The sample book is in `Library`, with all its transcripts, and only an empty shelf offers it | It never mixes with someone's own stories unasked, and looking at it downloads nothing |
| 2026-12-31 | TensorPass is the only account the app offers | Retold is an app for AI Connect, and one account keeps the first run simple. Accounts in TensorPass's wallet cannot be reached from another app's web view |
| 2026-12-31 | A plan is paid for in Safari's own view inside the app | A card number belongs on a page Retold cannot read. The page looks at the plan again when that view closes |
