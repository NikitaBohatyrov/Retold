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
| | `AIConnect` | TensorPass's AI Connect SDK as a `WritingAssistant`, and its "Connect your AI" screen |
| | `Library` | The recordings and books in memory, which every feature reads |
| | `DesignSystem` | Colours, spacing, shared components |
| | `Publishing` | A book as pages: cover, page layout, print PDF, web copy |
| `Features/` | `RecordingsFeature` | Recorder, list, one recording |
| | `BooksFeature` | Shelf, book, writing and review, reader |
| `Tools/` | `PreviewSupport` | Sample stories and played services, in debug builds only |

The app target holds the composition root (`AppContainer`), `AppCoordinator`, `RootView` and app resources.

## Rules

- A feature never imports another feature, `DataLayer` or `AIConnect`. It says what happened through its coordinator's
  `Outputs`, and `AppCoordinator` decides what comes next.
- A screen from another module is handed in as a view builder, as "Connect your AI" is to `BooksFeature`.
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
| 2026-12-29 | Books are Markdown files, not a database | The same text is what the AI reads and edits |
| 2026-12-29 | Stories are recorded as `.aac` streams, not `.m4a` | One that was cut short still plays up to its last packet |
| 2026-12-29 | Every pause ends a file, and the parts are joined afterwards | A recorder that a phone call stopped could write over its file |
| 2026-12-29 | A recording is on disk before it is told, and `save` never creates one | A closed app loses no story, and late work can't bring a deleted one back |
| 2026-12-29 | `RecordingStore` owns all work on recordings, one at a time | Leaving a screen stops nothing, and only one speech model is in memory |
| 2026-12-30 | Whisper is the only transcription engine | It was the more accurate in our comparison and knows about a hundred languages. Everyone downloads its 217 MB once |
| 2026-12-30 | Whisper's first load belongs to its download | It took 33 seconds on a Mac, and the first story shouldn't wait for that |
