# EditReady

EditReady is a native macOS video editor built with SwiftUI, SwiftData, and
AVFoundation. It is local-first. Projects and media stay on the machine, and
the built-in agent edits the real timeline through the same typed commands
that manual editing uses. Every agent edit is inspectable, undoable, and
saved to the project.

Research against
[OpenChatCut](https://github.com/0xsline/OpenChatCut) and
[OpenFilm](https://github.com/openfilm/openfilm) is summarized in
[docs/FEATURE-GAPS.md](docs/FEATURE-GAPS.md). Their ideas are reimplemented
natively in Swift. Their code is not copied. OpenChatCut is AGPL-3.0.

## Supported features

### Projects and media

- Local projects persisted with SwiftData. Security-scoped bookmarks keep
  access to user-selected files under the macOS sandbox.
- Media pool with search, thumbnails, selection, add, remove, and reveal in
  Finder. Thumbnails are cached per asset.

### Timeline

- Multiple timelines per project.
- V1 sequential video track. V2 overlay track for B-roll at absolute times.
  Title track above both.
- Multiple audio tracks with per-track enable and mute.
- Audio ducking per clip. Right-click an audio clip and choose Duck Under
  Speech, then tune ducked volume and fade in the Audio inspector tab. The
  clip drops under caption speech ranges and returns at full volume
  elsewhere, in preview and in export. One undo restores the change.
- Clip move, trim, split at playhead or at a time, delete, and reorder.
  Fifty-step undo and redo. Named versions with restore and delete.
- Clip speed and freeze frame, edited in the Speed inspector.
- Scene detection that splits a clip at detected cuts.
- Export range with in and out points.
- Timeline markers. Add a marker at the playhead from the header button or
  by asking the agent. Markers draw as diamonds on the ruler, sort by time,
  persist with the project, and shift correctly when the timeline is trimmed
  to a range.

### Playback and preview

- AVPlayer preview with playhead scrubbing and a visible playhead line.
- Per-clip waveform peaks on the timeline.
- Live agent feedback. When the agent performs an edit, the affected clip
  flashes with a heavier accent border for about 1.5 seconds, and color
  edits refresh the preview immediately. You watch the edit land instead of
  reading about it afterward.

### Transcript and captions

- On-device transcription through Apple Speech.
- Word-level transcript editing. Delete words by clicking or through the
  agent.
- Speech cleanup plans for filler words, pauses, silences, and retakes,
  with pacing choices and a review step before applying.
- Captions generated from transcripts, with a style gallery, named caption
  styles, overlay display, optional burn-in on export, and SRT export.

### Titles and motion graphics

- Title clips on the title track with editable text, color, and style.
- Motion graphics templates with multiple styles, previewed in the editor
  and rendered into exports.

### Color

- Per-clip exposure, contrast, saturation, and temperature in the Color
  inspector.
- Color match from a reference clip.
- Custom `.cube` LUTs. Import a LUT file in the Color inspector. It applies
  to the selected clip in preview and export, persists with the project,
  and clears in one click. Sizes 2 to 64 are supported.
- Color correction presets in the inspector and through the agent.
  Balanced, Cinematic, Vivid, Warm, Cool, Bright, and Muted. Asking for
  "cinematic color correction" or plain "color correction" applies the
  matching preset to the selected clip as one undoable edit.
- Reset to neutral in one action.

### Agent

- A deterministic local command parser. Common requests such as "remove
  filler words", "split at the playhead", "add a marker", "turn captions
  on", and "do the cinematic color correction" become typed commands with
  no model required.
- A model-backed path. An OpenAI-compatible interpreter can return a JSON
  edit plan, which is validated command by command before anything runs.
- About 45 typed commands covering inspection, editing, captions,
  transcription, color, markers, audio tracks, scene detection, speech
  cleanup, media management, and undo and redo.
- An MCP bridge so external coding agents can inspect and edit the open
  project. See [docs/AGENT_BRIDGE.md](docs/AGENT_BRIDGE.md).
- Unknown requests fail with an explicit capability message. The agent
  never fakes an edit.

### Generation

- A pluggable generation provider protocol with a registry, so text,
  image, video, music, speech, and sound-effect providers can be added
  behind one surface. Keys stay with the provider the user configured.

### Export and interchange

- MP4 and MOV export through AVAssetExportSession, with an optional maximum
  file-size target.
- Export queue with history, cancellation, and retry.
- SRT subtitle export and optional burned-in captions.
- EDL export.
- FCPXML export and import for Final Cut Pro, Premiere Pro, and DaVinci
  Resolve workflows.

### Editing comfort

- Editable keyboard shortcuts with conflict detection.
- Canvas size presets.
- Project naming that persists across launches.

## Not yet supported

These capabilities exist in OpenChatCut or OpenFilm and are tracked in
[docs/FEATURE-GAPS.md](docs/FEATURE-GAPS.md) as future work. They are not
claimed as shipped.

- WebGL or shader effects and a transitions library.
  Color scopes, wheels, and curves.
- Chroma key, background removal, stabilization, and motion tracking.
- Loudness measurement, vocal isolation, and voiceover recording.
- Caption translation, speaker tools beyond cleanup, and pancake timeline.
- Script shots in the OpenFilm `film.html` format. A WKWebView shot host is
  feasible. Frame logic measured cheap in a Node prototype. Viewport
  capture cost inside EditReady is still unproven.
- Edit-session proposals with per-change approval, skills marketplace, and
  a shared resource library.
- Direct publishing to social platforms.
- Web, Windows, and Linux clients. Multi-user collaboration.

## Build and test

```sh
xcodebuild -project EditReady.xcodeproj -scheme EditReady \
  -destination 'platform=macOS' build

# Run one suite by its Swift Testing struct name.
xcodebuild -project EditReady.xcodeproj -scheme EditReady \
  -destination 'platform=macOS' \
  -only-testing:EditReadyTests/ColorCorrectionPresetTests test
```

Swift Testing filters match struct names, not display names. The full test
run also selects UI tests, which hang in sandboxed environments. Run suites
in batches by struct name instead. Coverage needs the same per-suite runs
plus an `.xcresult` archive read-out.

## Architecture

Clean Architecture with MVVM. Dependencies point inward.

- `EditReady/Domain` holds pure Swift entities, repository protocols, and
  use cases. Timeline rules live on the `Timeline` entity.
- `EditReady/Data` implements the protocols with SwiftData, AVFoundation
  composition and export, Apple Speech, and security-scoped bookmarks.
- `EditReady/Presentation` holds `@Observable` view models and SwiftUI
  views. Views never touch repositories or `AVAsset` directly.
- `EditReady/App` is the composition root that wires concrete types.

Design tokens live in `Presentation/DesignSystem/Theme.swift`. Colors
follow a 60/30/10 proportion rule. Dominant surfaces, secondary text and
borders, and accent highlights. Typography helpers carry matching line
heights for headings, body text, and captions.
