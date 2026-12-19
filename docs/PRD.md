# EditReady PRD

Product Requirements Document for a local-first AI video editor for macOS.

Version 1.0 · Status: Draft · Owner: EditReady

## 1. Overview

### Problem

Creators edit talking-head, interview and screen-recording footage. Cutting dead air, filler words and retakes by scrubbing a timeline is slow. Web AI editors solve this but upload raw footage to a server, charge per-credit, and run in a browser. Professional editors also want an editable timeline and interchange files, not a black-box render.

### Solution

EditReady is a native macOS video editor with on-device AI. Import footage, transcribe locally with Apple Speech, edit the transcript (delete words, clean fillers) and watch the timeline cut itself. Ask the built-in agent to make edits in plain language, with auto-apply or a review step. Keep full manual control on a multi-clip timeline. Export video, captions or an EDL for another NLE.

### Positioning

- Local-first: media never leaves the Mac for the core AI edit.
- Native: SwiftUI, AVFoundation, SwiftData. Fast launch, real macOS interactions.
- Editable: every AI change is a normal timeline edit, undoable and adjustable.
- Honest pricing: no credit meter for core editing.

## 2. Goals and non-goals

### Goals

- G1: Import, edit, preview and export a video end to end without leaving the app.
- G2: Text-based editing: transcript edits produce frame-accurate timeline cuts.
- G3: Captions generated from the transcript, previewable and exportable as SRT.
- G4: Interchange: export an EDL that opens in Resolve, Premiere or FCP.
- G5: A premium, uncluttered UI a first-time user can operate without a manual.
- G6: Offline by default. Network only for optional model or asset downloads.

### Non-goals (v1)

- Multi-user collaboration, cloud projects, accounts.
- Windows/Linux/web clients.
- Generative video or image models (later phase, via pluggable providers).
- Multi-track compositing, keyframed effects, color grading.
- Mobile capture.

## 3. Market and competitor research

### ChatCut (chatcut.io, researched 2026)

ChatCut is an AI video editor where an agent and a multi-track timeline share one workspace (desktop app, web app, agent plugin).

Core capabilities observed:

- Conversational agent edits the timeline in natural language.
- Text-based editing: word-level transcript with timing; deleting text cuts video and audio together.
- Multi-track timeline, media pool, library, viewer, captions track.
- Captions with word-level timing and styled presets.
- Motion graphics generated and editable as text.
- AI generation: video (Seedance, Kling, MiniMax, Gemini Omni), images (GPT Image, Nano Banana), music, voiceover, voice cloning, avatars, background removal, noise removal, lip sync, translation and dubbing.
- Skills marketplace for repeatable jobs: speech cleanup, long video to shorts, motion graphics styles, app promo, talking-head recreation.
- Agent plugins inside ChatGPT/Codex, Claude Code, Cursor, Antigravity, Grok Bot, Muse, Hermes.
- Export: video, audio, subtitles, graphics and XML to Resolve, CapCut, Premiere, Final Cut Pro.
- Platforms: macOS (Apple Silicon and Intel), Windows, Linux, web.
- Pricing: Free tier (1080p local export, 5 transcription hours), subscription tiers around $21-$141/month with credits, Business plan. Claims 400k+ creators.

### Adjacent competitors

- Descript: text-based editing and studio sound. Strong transcript model, weaker pro timeline.
- CapCut: consumer effects, templates, cross-platform. Weak long-form workflow.
- DaVinci Resolve: pro NLE and color. Steep learning curve.
- Adobe Premiere: industry standard. Heavy, subscription, AI features cloud-tied.
- Final Cut Pro: fast native mac editor. Weak transcript-based editing.

### Differentiation for EditReady

- Fully on-device transcript and caption pipeline, no upload.
- Native macOS speed and polish, not Electron.
- Editable timeline plus interchange export, not a render-only chatbot.
- Better UI: single dark canvas, zero modal clutter, keyboard-first, clear empty states, no credit anxiety.

## 4. Target users

- P1 Creator (primary): solo YouTuber or podcaster, 30-120 min of talking-head footage, wants a tight cut fast.
- P2 Editor: freelance editor who receives raw interviews, needs a searchable transcript and a clean timeline.
- P3 Marketer: product demos and social clips, wants captions and quick trims.
- P4 Student or researcher: lecture and interview cleanup on a laptop, possibly offline.

## 5. User journeys

### J1 First edit

1. Launch. Empty editor shows Media panel, black viewer with hint, empty timeline.
2. Import media. Files appear in Media with duration.
3. Add to timeline. Clip appears, preview plays.
4. Split at playhead, delete a bad take, trim edges.
5. Export video. Save panel, progress, reveal in Finder.

### J2 Transcript cleanup

1. Select a media item, choose Transcribe. Words appear in the Transcript panel with timings.
2. Delete a wrong word chip. The timeline shortens; preview refreshes.
3. Press Clean Fillers. All "um/uh/like" ranges cut in one undoable step.
4. Toggle captions, scrub, see caption text follow the playhead.
5. Export SRT.

### J3 Deliver to another NLE

1. Edit sequence.
2. Export EDL.
3. Open EDL in Resolve or Premiere; clips relink to source media.

## 6. Functional requirements

IDs are testable statements. Status reflects this repository.

### Media library

- FR-M1: Import video and audio via file importer. Multiple files per pick. (Done)
- FR-M2: Persist media across launches with security-scoped bookmarks. (Done)
- FR-M3: Show name, duration, media kind, frame rate. (Done)
- FR-M4: Search media by name. (Done)
- FR-M5: Remove an unused asset from the library; block removal while used by the timeline. (Done)
- FR-M6: Reveal a media file in Finder. (Done)

### Timeline

- FR-T1: Append a media asset as a clip with source range equal to its duration. (Done)
- FR-T2: Select a clip. (Done)
- FR-T3: Split at playhead, only inside a clip, minimum 50 ms fragments. (Done)
- FR-T4: Trim leading and trailing edges by drag, clamped to asset duration and 50 ms minimum. (Done)
- FR-T5: Reorder clips left and right. (Done)
- FR-T6: Delete a clip. (Done)
- FR-T7: Undo and redo every timeline mutation, 50 steps. (Done)
- FR-T8: Zoom the timeline 0.5x to 3x. (Done)
- FR-T9: Playhead follows playback; click or drag the ruler to seek. (Done)
- FR-T10: Persist the timeline across launches. (Done)

### Playback

- FR-P1: Composition preview of the timeline with video and audio. (Done)
- FR-P2: Play and pause with Space. (Done)
- FR-P3: Seek via slider, timeline click and playhead drag. (Done)
- FR-P4: Skip backward and forward 5 seconds. (Done)
- FR-P5: Preview rebuild preserves the playhead. (Done)

### Transcript and AI editing

- FR-A1: Transcribe a media asset on device using SpeechAnalyzer and SpeechTranscriber with word-level time ranges. (Done)
- FR-A2: Show words as selectable chips; click seeks to the word. (Done)
- FR-A3: Delete a word; every timeline clip using that source range is cut around it. (Done)
- FR-A4: Clean filler words in one undoable action. (Done)
- FR-A5: Surface unsupported locale, missing audio and model download errors in plain language. (Done)
- FR-A6: Transcription reports progress and leaves the UI responsive. (Done)

### Agent chat

- FR-AG1: A chat panel sits beside the timeline with the transcript as a sibling tab. (Done)
- FR-AG2: The agent interprets a prompt into real timeline commands: remove fillers, split, delete, move, trim, captions, transcribe, undo, redo. (Done)
- FR-AG3: Agent settings: auto-apply edits, detailed replies; persisted across launches. (Done)
- FR-AG4: When auto-apply is off, the agent proposes a plan with Apply and Discard. (Done)
- FR-AG5: Unsupported prompts get a helpful error, never a silent no-op. (Done)
- FR-AG6: Bring your own agent: external coding agents (Claude Code, Codex, Cursor) can drive the app through a plugin or MCP bridge. (Done)
- FR-AG7: Model-backed interpretation with a user-supplied provider key, keeping the deterministic parser as the offline fallback. (Done)

### Captions

- FR-C1: Caption toggle overlays the active cue on the viewer.
- FR-C2: Cues map source-word times to timeline times after cuts.
- FR-C3: Cue grouping: max 8 words, 4 seconds, 0.6 second gap.
- FR-C4: Export SRT.

### Export

- FR-E1: Export the timeline as a movie file via AVAssetExportSession. (Done)
- FR-E2: Choose output location with a save panel. (Done)
- FR-E3: Show export progress and reveal the result in Finder. (Done)
- FR-E4: Export captions as SRT. (Done)
- FR-E5: Export an EDL with source and record timecodes. (Done)
- FR-E6: Cancel an in-flight export. (Done)

### UI

- FR-U1: Dark premium theme with design tokens only. (Done)
- FR-U2: Observable errors with alerts, never silent failures. (Done)
- FR-U3: Empty states for media, timeline and transcript. (Done)
- FR-U4: Keyboard shortcuts: Space, Cmd+B, Cmd+Delete, Cmd+Z, Shift+Cmd+Z, Cmd+I, Cmd+E, Cmd+Plus, Cmd+Minus. (Done)
- FR-U5: Every visible control performs its labeled action. (Ongoing)

## 7. UX and UI specification

### Layout

```
+---------------------------------------------------------------+
| EditReady   [Import] [Undo] [Redo]                  [Export v] |
+----------------+--------------------------------+-------------+
| MEDIA          |  Viewer (black, captions overlay)| CHAT |      |
| Search         |                                 | TRANSCRIPT  |
| Asset rows     +---------------------------------+ Agent chat  |
|                |  Transport: play, time, slider  | or words    |
|                +---------------------------------+ [Clean]     |
|                |  TIMELINE: ruler, clips, playhead| [SRT]       |
+----------------+--------------------------------+-------------+
```

Three panes in an HSplitView: media (220-360 pt), editor (min 620 pt), transcript (260-360 pt, collapsible).

### Visual language

- Dark charcoal surfaces, one accent color (olive by default), red playhead.
- Solid fills, 1 pt borders, 6-8 pt radius. No glass, no gradients for chrome.
- SF Pro system typography through Typography tokens; monospaced timecodes.
- 8 pt spacing grid. Icons from SF Symbols. No emoji.

### Interaction

- Hover reveals row actions; selection uses accent border.
- Drag handle on clip edges for trimming, cursor changes to resize.
- Playhead draggable, ruler click seeks.
- Short operations stay synchronous in the UI; long operations (transcription, export) show progress and stay cancellable.
- Destructive actions (remove media, delete clip) are undoable where possible, otherwise confirm.

### Accessibility

- VoiceOver labels for icon-only controls.
- Full keyboard operation of transport and editing commands.
- Respect reduced motion for animations.

## 8. Architecture and technical requirements

- Native macOS app, SwiftUI, SwiftData, AVFoundation, Speech, Swift 6 concurrency with default MainActor isolation.
- Clean Architecture plus MVVM:
  - Domain: pure Swift entities (`Timeline`, `TimelineClip`, `TimeRange`, `MediaAsset`, `TranscriptWord`, `CaptionCue`) and use cases. Framework-free.
  - Data: SwiftData models and mappers, AVFoundation composition/export, Speech transcription, security-scoped bookmarks, file document export.
  - Presentation: `EditorViewModel` (`@Observable`, MainActor), SwiftUI views, service ports for playback, export, transcription and document export.
  - App: `AppComposition` composition root, no singletons.
- Sandbox on. User-selected read-write files. Bookmarks persist access. Outgoing network only for Speech asset installation.
- SwiftData stores media metadata plus bookmarks and timeline clips.
- AVComposition built from source ranges each time the timeline changes; preview preserves playhead.
- Tests: Swift Testing. Domain 100 percent, view model behavior with stubs, AV pipeline integration with a generated movie.

### Domain model

```
MediaAsset   { id, name, duration, kind, frameRate }
TimelineClip { id, assetID, sourceRange }
TimeRange    { start, duration }
Timeline     { clips[ordered] }  append/delete/move/split/trim/cutSource
TranscriptWord { id, text, sourceRange }
CaptionCue   { text, range }
```

## 9. AI strategy

Phase 1, on device and shipped in this app: speech transcription, filler detection, transcript-driven cuts, captions.

Phase 2, pluggable providers: text-to-video, image, music, TTS, motion graphics. The app defines provider protocols; users bring their own keys. No hidden credit system. Local models preferred when available.

Privacy rule: raw media and transcripts stay local unless the user explicitly invokes a cloud generation action.

## 10. Non-functional requirements

- NFR-1 Performance: 100 assets and 1,000 clips remain interactive; preview rebuild under 200 ms for a 10 minute sequence; transcription runs off the main actor.
- NFR-2 Reliability: no data loss on quit; autosave timeline mutations; export failures leave the project intact.
- NFR-3 Privacy: no analytics or uploads by default; network use is limited to explicit model installation.
- NFR-4 Accessibility: keyboard-complete, VoiceOver labels.
- NFR-5 Quality: builds warning-free, tests green with coverage reported.

## 11. Success metrics

- Activation: percent of installs that export a video in the first session.
- Core loop: percent of sessions using transcript cleanup before export.
- Time to first cut: median under 60 seconds from launch with footage.
- Quality: crash-free sessions above 99 percent.
- Satisfaction: SUS score above 80.

## 12. Release plan

- R1 Foundation (done): project scaffolding, media import with bookmarks, timeline model and edits, preview, movie export, dark UI.
- R2 AI edit (done): on-device transcription, transcript panel, word deletion, filler cleanup, captions overlay, SRT export, EDL export, undo/redo, zoom, shortcuts, media management, agent chat with configurable auto-apply and reply detail, burned-in caption export, thumbnails, export cancellation.
- R3 Polish: waveform, multi-track audio, project naming, accessibility audit, broader UI test coverage.
- R4 Generation: provider protocols, BYO-key video/image/music/TTS, motion graphics templates.
- R5 Pro: FCPXML interchange, color basics, plugin surface.
- R6 Accounts and distribution: website, sign up, login, license or subscription, sync of project files, and a bridge so users can drive the app from their own coding agents.

## 13. Risks and mitigations

- Speech model availability per locale: detect support, explain, fall back to manual editing.
- Speech asset download needs network: request only on explicit transcribe action, show progress.
- Long transcript performance: virtualize word chips, cache caption cues.
- AVFoundation export preset/file-type mismatch: choose supported type at runtime.
- Scope creep against studios: keep non-goals explicit.

## 14. Open questions

- Pricing model: one-time license, freemium or subscription for generation features?
- Should captions burn into the exported video or stay as a separate track?
- Multi-track audio before or after generation features?
- Sync across devices via iCloud Drive project files?

## Appendix A: ChatCut research notes

- Home: "Edit videos by telling AI what you want". Agent plus timeline plus canvas. 400k+ creators claimed.
- Docs: editor organized as AI panel, Media Pool/Library/Transcript, Viewer, Timeline, top bar with undo/version history/export.
- Text-based editing: dual transcription engines (AssemblyAI, Huoshan), 7 transcript operations (delete words, delete paragraphs, split, reorder, close gap, change speaker, edit text), real-time sync.
- Captions: word-level timestamps, 49 styles.
- Skills: speech cleanup, translation, captions, shorts, motion graphics styles, app promo, talking-head recreation.
- Plugins: ChatGPT/Codex, Claude Code, Cursor, Antigravity, Grok Bot, Muse, Hermes.
- Export to Resolve, CapCut, Premiere, Final Cut Pro via XML.
- Pricing: free tier with local 1080p export and 5 transcription hours; paid tiers by credits; Business plan.

## Appendix B: Research sources

- https://chatcut.io/
- https://chatcut.io/docs/what-is-chatcut
- https://chatcut.io/docs/editor-overview
- https://chatcut.io/docs/quickstart
- https://chatcut.io/features/ai-video-editor
- https://chatcut.io/features/text-based-editing
- Apple Speech framework interface (SpeechAnalyzer, SpeechTranscriber), macOS 27.2 SDK.
