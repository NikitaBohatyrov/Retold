# Retold architecture

Read this before adding or moving code. Agents: this file overrides generic defaults. When a decision changes, update this file in the same commit.

- **Screen pattern:** MVVM-C
- **Layers:** Clean Architecture: Domain, Data, Features, plus the composition root in `App/`
- **Baseline:** SwiftUI, iOS 26.0+, Swift 6 language mode, `@Observable` state, Swift Testing
- **Created:** 2026-12-29 with the `ios-architecture` skill

## Folders

| Folder | Holds | Never holds |
|---|---|---|
| `App/` | `@main`, `AppContainer` (builds live/mock dependencies), `AppCoordinator` (flows, tabs, cross-feature navigation), `RootView`, `DeepLink` | Business logic, screens |
| `Core/` | Feature-agnostic plumbing: `Navigation/Router`, extensions, logging, utilities | Business rules, feature types |
| `Domain/` | `Entities/` (values), `Repositories/` (protocols), `UseCases/`, `DomainError` | SwiftUI, UIKit, URLSession, persistence, DTOs |
| `Data/` | `Network/` (APIClient, transport, error mapping), `DTOs/`, `Persistence/`, `Repositories/` (`Live…`) | SwiftUI, UIKit, feature types |
| `Features/<Feature>/` | `<Feature>Coordinator` (+ `Dependencies`), `<Feature>Route`, `<Feature>FlowView`, one folder per screen | `Live…` types, other features' types |
| `DesignSystem/` | Colors, typography, spacing, reusable components | Feature logic |
| `PreviewSupport/` | `#if DEBUG` mock repositories and sample data for previews, tests and `-mock YES` | Production code |
| `Resources/` | Assets, `Localizable.xcstrings`, fonts | Code |
| `RetoldTests/` | Mirrors the app: `Domain/`, `Data/`, `Features/<Feature>/`, `TestSupport/` | |

## Dependency rules

- Domain imports Foundation only. Data imports Domain. Features import Domain, Core, DesignSystem and (in DEBUG) PreviewSupport. Only `App/` sees everything.
- Features never reference another feature. Cross-feature navigation goes out through a coordinator output (`onOpenSettings`) and the parent coordinator decides.
- Implementations are chosen only in `AppContainer` (`live()` / `mock()`). No singletons (`.shared`) outside `App/`.

## Screens

- One `@MainActor @Observable` view model per screen, owned by its view with `@State`. It exposes one `state` enum (loading / loaded / empty / failed) and intent methods.
- View models receive use cases or repository protocols plus output closures (`onSelect`) in `init`. They never import SwiftUI and never see the router.
- Screens without logic are plain views: values in, closures out.
- Child views take plain values and closures, not the view model.

## Navigation

- Each `NavigationStack` has one `Router<Route>` owned by its feature coordinator. Routes are `Hashable` enums carrying identifiers, never models.
- The coordinator's `view(for:)` builds every destination, pushed or modal. Screens report intents through closures; they never push, present or dismiss.
- Deep links are parsed once into `DeepLink` and handled by `AppCoordinator.handle(_:)`.

## Concurrency

- UI types (views, view models, coordinators, routers) are `@MainActor`.
- Domain and Data types are `nonisolated` and `Sendable`. Slow work (decoding, heavy mapping, persistence queries) runs in `@concurrent` functions or actors in Data.
- Async work starts from `.task` in views (auto-cancelled). No `Task {}` in initializers.

## Testing

- Use cases and repositories: Swift Testing with mock repositories / transports.
- View models: real use case + mock repository; assert `state` and the recorded output closures.
- Coordinators: drive outputs, assert `router.path`, `router.sheet`.
- Every screen has `#Preview`s for loaded, empty and failed states using `PreviewSupport` mocks.

## Adding things

```bash
# a feature (coordinator + route + flow + two screens + tests), with its Domain/Data files
python3 ~/projects/ios-agent-skills/ios-architecture/scripts/scaffold.py feature <Name> --entity <Entity> --pattern mvvmc --src Retold --tests RetoldTests --module Retold --with-domain
# one more screen inside a feature
python3 ~/projects/ios-agent-skills/ios-architecture/scripts/scaffold.py screen <ScreenName> --feature <Feature> --entity <Entity> --pattern mvvmc --src Retold
# check the boundaries
python3 ~/projects/ios-agent-skills/ios-architecture/scripts/audit.py Retold
```

## Decision log

Add a line whenever you choose something a newcomer would otherwise question.

| Date | Decision | Why |
|---|---|---|
| 2026-12-29 | MVVM-C screens on Clean Architecture layers | Default of the `ios-architecture` skill |
