# Pending tickets (ChatCut-phased plan)

Source: EditReady/docs/PRD.md sections 6, 9, 12 and Appendix A/B. Each ticket is a verifiable unit.

## R3 — Polish

### P3-1 Waveform display on timeline clips
**Goal:** Render per-clip audio waveform peaks inside `TimelineClipView` so users can see audio content visually.
**Scope:** Wire `waveforms` from `EditorViewModel` into `TimelineClipView`; draw low-overhead peak bars; handle silent/clipped assets; respect reduced motion.
**Blocking edges:** None. Depends on existing `WaveformService` and `waveforms` dictionary.
**Acceptance:** Clips with audio show waveform peaks; silent clips render flat; no main-thread jitter during scroll.
**Definition of done:** Unit test for waveform rendering + integration test against generated audio.

### P3-2 Multi-track audio support
**Goal:** Let users place audio clips on multiple audio tracks and prevent same-track overlap.
**Scope:** `Timeline.addAudioTrack`/`removeAudioTrack` (exists), UI to add/remove tracks, track selector in timeline, per-track enable/mute.
**Blocking edges:** None. `Timeline` audio-track model already exists.
**Acceptance:** Add/remove tracks via UI; clips cannot overlap on same track; audio persists across launches.
**Definition of done:** `TimelineAudioTrackTests` coverage maintained; UI test for track add/remove.

### P3-3 Project naming
**Goal:** User-settable project name persisted across launches.
**Scope:** `ProjectSettingsModel.projectName` exists; wire `ProjectNameField` (exists) to save on change; show in title bar.
**Blocking edges:** None.
**Acceptance:** Renaming project updates window title and survives restart.
**Definition of done:** `ProjectInspectionTests` cover rename persistence.

### P3-4 Accessibility audit
**Goal:** Full keyboard operation + VoiceOver labels for all controls.
**Scope:** Audit `EditorView`, `InspectorPanelView`, timeline, transport; add `accessibilityLabel`/`identifier` where missing; verify reduced motion.
**Blocking edges:** None.
**Acceptance:** Every interactive control reachable by keyboard; VoiceOver labels present; no glass effects.
**Definition of done:** Manual VoiceOver pass; a11y unit tests for key views.

### P3-5 Broader UI test coverage
**Goal:** Raise view-layer test coverage for remaining inspector panels and editor sheets.
**Scope:** Add SwiftUI rendering tests for `ColorInspectorView`, `SpeedInspectorView`, `CaptionStyleGalleryView`, `VersionsPanelView`.
**Blocking edges:** `SpeedInspectorView` now exists (this change).
**Acceptance:** Every inspector mode renders with empty and populated state.
**Definition of done:** `InspectorPanelViewTests` covers all 5 modes; coverage report shows no regression.

---

## R4 — Generation (pluggable providers, Phase 2 per PRD §9)

### P4-1 Generation provider protocol
**Goal:** Define `GenerationProvider` port in `Presentation/Services` for text-to-video/image/music/TTS.
**Scope:** Protocol with `generate(prompt:settings:)` returning a URL/progress; `GenerationProviderRegistry` (exists) wired to DI.
**Blocking edges:** `GenerationProviderFactory` exists; `GenerationConfigurationStore` exists.
**Acceptance:** App compiles with protocol; a stub provider can be registered and invoked.
**Definition of done:** Protocol in `Presentation/Services`; stub implementation + test.

### P4-2 User-supplied provider keys
**Goal:** Settings screen to enter API keys per provider; keys stored securely, never logged.
**Scope:** Key entry UI backed by keychain/secure store; provider selection; privacy notice that raw media leaves device only on explicit cloud generation.
**Blocking edges:** P4-1.
**Acceptance:** Key entry saves to secure store; provider uses key; no key in logs/UI text.
**Definition of done:** Secure store unit test; privacy UI renders.

### P4-3 Built-in media/SFX library
**Status:** Done 2026-12-25. `MediaLibraryCatalog` items generated deterministically on-device as WAV (`GenerateLibraryAudioUseCase`), `MediaLibraryView` sheet with preview via `AVPlayer` and Insert, toolbar Library button, `insertLibraryItem` places audio at playhead. Caches directory under `EditReadyLibrary`.
**Goal:** Local library of royalty-free music and SFX assets insertable to timeline.
**Scope:** Bundled asset catalog; media pool import for generated/local library items; preview before insert.
**Blocking edges:** Media import (`FR-M1`–`FR-M6`) exists.
**Acceptance:** User browses library, previews, inserts clip to audio track.
**Definition of done:** Integration test inserting library audio to timeline.

### P4-4 Audio ducking
**Status:** Done 2026-12-25. `AudioDuckingSettings` on `TimelineAudioClip`, `ComputeDuckingUseCase` plateaus from caption-cue speech ranges, volume-ramp automation in `AVCompositionBuilder` for preview and export, right-click toggle on audio clips. Ducked volume and fade are adjustable in the Audio inspector tab.
**Goal:** Auto-lower music under dialogue/voiceover.
**Scope:** Detect speech regions (from transcript or waveform envelope); gain automation on music clips; export applies ducking.
**Blocking edges:** Transcript word timings exist (`FR-A1`); audio tracks exist (P3-2).
**Acceptance:** Music volume dips during speech; export honors ducking; undoable.
**Definition of done:** Domain-level ducking calculation unit test; export integration test.

---

## R5 — Pro (interchange, color basics, plugin surface)

### P5-1 FCPXML interchange improvements
**Goal:** Robust FCPXML import/export for Resolve/Premiere/Final Cut Pro.
**Scope:** Existing `exportFCPXML` (FR-E equivalent) plus import edge cases: audio on lower lanes, clips past asset duration, gaps, titles not included warnings.
**Blocking edges:** FCPXML import exists (`beginFCPXMLImport`).
**Acceptance:** Round-trip timeline preserves clip ranges, audio lanes, and gaps.
**Definition of done:** FCPXML round-trip integration test.

### P5-2 Color basics
**Status:** Partial 2026-12-25. `.cube` LUT import per clip shipped (`CubeLUT` parser, sampler, CIColorCube rendering, inspector import/clear). Scopes, wheels, and curves still open.
**Goal:** Extend color correction beyond exposure/contrast/saturation/temperature; scopes.
**Scope:** Add color wheels/curves optionally; keep `ColorCorrection` struct; waveform/vectorscope preview.
**Blocking edges:** `ColorInspectorView` exists; `frameColorStatisticsProvider` exists.
**Acceptance:** Correction applied per clip; preview updates; persists.
**Definition of done:** `ColorCorrectionTests` extended; UI test for color panel.

### P5-3 Plugin surface
**Status:** Stub 2026-12-25. `PluginRegistry` (`@MainActor`) registers named command handlers executed against `EditorViewModel` returning `AgentActionOutcome`; tests cover register/execute/unregister. Discovery of plugin bundles still open.
**Goal:** Allow external plugins to register commands/providers.
**Scope:** Plugin registration port; discovery of plugin bundles; sandbox-safe loading.
**Blocking edges:** MCP server exists for external agents.
**Acceptance:** A plugin can register a command appearing in agent chat.
**Definition of done:** Plugin stub loads and executes a command.

---

## R6 — Accounts and distribution

### P6-1 Website and sign up/login
**Goal:** Marketing site + auth flow for accounts/subscription.
**Scope:** Out of app scope (web); deep link from app to site; account status in app settings.
**Blocking edges:** None (web work).
**Acceptance:** App links to site; sign-in state reflected in settings.
**Definition of done:** Settings shows signed-in/signed-out state.

### P6-2 License / subscription enforcement
**Status:** Stub 2026-12-25. `EntitlementProviding` protocol in Domain; `LocalEntitlementService` keeps generation enabled (user-supplied provider keys, no account). Account-backed service can replace it without touching callers.
**Goal:** Gate generation/R5 features behind subscription; local editing remains free.
**Scope:** Receipt validation / entitlement check; feature-gating in UI; no credit meter for core editing.
**Blocking edges:** P6-1.
**Acceptance:** Local export works without subscription; generation features prompt subscription.
**Definition of done:** Entitlement stub test; UI shows upgrade prompt.

### P6-3 Project file sync
**Goal:** Sync projects via iCloud Drive.
**Scope:** Store project files in iCloud container; conflict handling; offline-first.
**Blocking edges:** SwiftData `ModelConfiguration` with CloudKit.
**Acceptance:** Project edits on one Mac appear on another; conflicts resolved with last-write-wins or user prompt.
**Definition of done:** CloudKit sync test with two containers.

### P6-4 External coding-agent bridge (MCP)
**Goal:** Documented MCP surface so Claude Code/Codex/Cursor can drive edits.
**Scope:** Existing `MCPService`/`MCPToolRouter`; add `set_clip_speed`/`set_clip_freeze_frame` tools; document in `docs/AGENT_BRIDGE.md`.
**Blocking edges:** Speed inspector now exists.
**Acceptance:** External agent can set clip speed/freeze frame via MCP; errors surface clearly.
**Definition of done:** MCP tool tests for speed/freeze frame; docs updated.

---

## Non-goals (explicitly deferred, not tickets)

- Windows/Linux/web clients
- Multi-user collaboration / cloud projects / accounts beyond R6
- Generative video/image models beyond provider protocol (P4-1 defines the port only)
- Multi-track compositing / keyframed effects / color grading beyond basics
- Mobile capture
- Voice cloning, avatars, background removal, noise removal, lip sync, translation/dubbing
- Skills marketplace

## Suggested execution order

1. P3-1 Waveform (small, visual win, no new deps)
2. P3-2 Multi-track audio (builds on existing Timeline model)
3. P3-3 Project naming (trivial)
4. P3-4 Accessibility audit + P3-5 UI tests (polish before R4)
5. P4-1 Generation provider protocol (foundation for R4)
6. P4-2 Provider keys → P4-3 media library → P4-4 audio ducking
7. P5-1 FCPXML → P5-2 color → P5-3 plugin
8. P6-1 website → P6-2 entitlements → P6-3 sync → P6-4 MCP docs
