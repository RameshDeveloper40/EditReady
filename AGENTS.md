# EditReady Agent Rules

macOS video editor built with SwiftUI, SwiftData and AVFoundation. Xcode 27 project (`project.xcproj` JSON, folder-based target membership: files added on disk are compiled automatically).

## Architecture: Clean Architecture + MVVM

Layers, dependencies pointing inward only:

- **Domain** (`EditReady/Domain`) - pure Swift, Foundation only. Entities, repository protocols, use cases. Rich timeline logic lives on the `Timeline` entity, not in views.
- **Data** (`EditReady/Data`) - implements Domain protocols. SwiftData models, mappers, AVFoundation composition/export, security-scoped bookmarks. DTOs map to domain entities at this boundary.
- **Presentation** (`EditReady/Presentation`) - MVVM. SwiftUI views own no business logic; an `@Observable` view model owns UI state and calls use cases. UI-facing service ports (playback, export) live in `Presentation/Services`, are implemented in Data and injected by the composition root.
- **App** (`EditReady/App`) - composition root. `AppComposition` wires concrete implementations; no singletons, no service location.

Rules:

- A view never touches a repository, `ModelContext` or `AVAsset` directly.
- A view model never imports SwiftData and never constructs repositories.
- Cross-boundary policy goes in a use case; single-entity rules go on the entity.
- Protocols are small (interface segregation). One responsibility per type.
- New dependency: protocol first, implementation in the outer layer, injected from `AppComposition`.
- New capability: a small port in the layer that needs it (`Presentation/Services/TimelineServices.swift` for playback, export, transcription and document export), implementation in Data, injection from the composition root.
- Chat/agent: `AgentChatViewModel` owns chat state and settings; it executes parsed `AgentPlan`s through the `AgentEditorActions` port implemented by `EditorViewModel`. Prompt parsing is pure Domain logic (`InterpretAgentCommandUseCase`). Never fake an AI action: a command performs a real edit or returns an explicit error.
- SOLID: single-purpose types, protocol seams only where there is a real second implementation (SwiftData, AVFoundation, Speech, tests), exhaustive negative paths, no god view models. `EditorViewModel` is split by concern (media, timeline edits, history, transcript, export); extract a facet into its own type before it grows past ~350 lines.

## Swift style: KISS, YAGNI, clean code

- Write the simplest code that solves the problem in front of you. No speculative abstraction, configuration flags, or layers "for later".
- Delete before adding. A wrapper with one caller is not an abstraction, it is indirection.
- Descriptive names. No abbreviations, no `t`, `x`, `calc()`.
- Functions: one job, 20-30 lines max. Files: 500 lines max, split with `Type+Concern.swift`.
- Prefer `let`, value types, pure functions, and `guard` early exits.
- Handle every negative path: empty state, load failure, invalid input, missing file, permission denied. Surface errors in the UI, log details with OSLog, never swallow.
- No comments in code unless the *why* is non-obvious. No dead code, no commented-out code.
- No force unwraps or `try!` except where failure is truly unrecoverable (documented).
- Never use deprecated APIs. Use the async `load(...)` AVFoundation APIs and async export.

## Swift 6 concurrency (macOS best practices)

The app target uses `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` and `SWIFT_APPROACHABLE_CONCURRENCY = YES`.

- Rely on default MainActor isolation. Do not sprinkle `@MainActor` on app types.
- Mark **Domain** types and pure logic `nonisolated` so they can run anywhere.
- Opt out of the main actor only for real background work (`nonisolated`, `@concurrent`). Measure before adding concurrency.
- SwiftUI views and `@Observable` view models stay on the main actor. Keep view bodies synchronous; async work starts in `.task` or `Task` and writes state back synchronously.
- Cross isolation boundaries with `Sendable` value types only (`Item`, `TimelineClip`, `TimeRange`). No shared mutable class state.
- SwiftData: `ModelContext` is **not** `Sendable`. Keep each context on its actor (`mainContext` on the main actor). Never pass a context or a model object across actors; pass `PersistentIdentifier`. `ModelContainer` is `Sendable`.
- No `@unchecked Sendable`, no `MainActor.assumeIsolated`, no `Task.detached` unless there is a measured reason.
- Prefer structured concurrency (`async let`, task groups). Check `Task.isCancelled` in loops and cancel preview work when the timeline changes.
- In escaping closures that touch isolated state use `Task { @MainActor in ... }`, capture `[weak self]` for long-lived observers, and write `self.` explicitly.
- A `@MainActor` method can witness a nonisolated async protocol requirement only with explicit `@MainActor` on the witness. If the compiler reports a witness losing its actor, annotate it.
- Remove run-loop observers and cancel tasks in `tearDown()` called from `.onDisappear`.

## Design system

- All colors from `ColorPalette` tokens; all fonts from `Typography` helpers. No hardcoded colors or `.font(.system(...))` in feature views.
- Solid backgrounds, clean borders, no glass effects.

## Testing

- Swift Testing (`@Test`, `@Suite`, `#expect`). Test behavior, not implementation details.
- Stub at repository/service ports; one stub per port, in the test file that uses it.
- Every feature ships with unit tests for domain logic, use cases and view model plus an integration test against the real AV/SwiftData pipeline when the behavior depends on it.
- Verify before claiming done:
  `xcodebuild -project EditReady.xcodeproj -scheme EditReady -destination 'platform=macOS' build`
  `xcodebuild -project EditReady.xcodeproj -scheme EditReady -destination 'platform=macOS' -enableCodeCoverage YES test`

## macOS specifics

- Sandbox is on. User-selected files are read-write. Persist file access with security-scoped bookmarks and balance `startAccessingSecurityScopedResource()` / `stopAccessingSecurityScopedResource()`.
- AppKit interop (AVPlayerView, NSSavePanel, NSWorkspace, NSCursor) on the main actor.
- Use OSLog for diagnostics; no `print`.
