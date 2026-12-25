# Feature gaps against OpenChatCut and OpenFilm

Research date 2026-12-25. Sources are the two repositories' README files
and docs, read from shallow clones. OpenChatCut core capabilities come from
its README table and `STUDIO-TOOLS.md`. OpenFilm capabilities come from its
README editors section, `plugins/film/SPEC.md`, and `plugins/README.md`.

Status is measured against this codebase, not against older planning docs.
`docs/FEATURE-COMPARISON.md` holds an earlier ChatCut comparison. Parts of
it predate multi-track timelines, MCP, and generation providers. Where the
two disagree, this file and the code win.

Policy: ideas and data shapes are reimplemented natively in Swift. Source
code is not copied. OpenChatCut is AGPL-3.0, so copying its code would
force AGPL terms on EditReady. OpenFilm is MIT, but its runtime is HTML
pages hosted by Node or a browser. EditReady has no such host today.

## OpenChatCut

| Capability | EditReady today | Status |
|---|---|---|
| Multitrack timeline, move, trim, split, undo, redo | V1, V2 overlays, title lane, and multiple audio tracks. Move, trim, split, delete, 50-step history, named versions | Present |
| Ripple edits and snapping | Sequential V1 makes delete ripple naturally. No ripple mode or snap grid | Partial |
| Keyframes | Caption and motion graphics animation only. No clip transform keyframes | Partial |
| Markers | Timeline markers with ruler diamonds, persistence, agent commands | Present |
| WebGL effects and custom shaders | None. Native motion graphics templates render instead | Missing |
| LUTs | Color presets (Balanced, Cinematic, Vivid, Warm, Cool, Bright, Muted) in the inspector and agent. No `.cube` files | Partial |
| Chroma key | None | Missing |
| Zoom effects | Timeline zoom only. No camera push or pull moves | Missing |
| Transitions | FCPXML carries transition references. No transition library or crossfade rendering | Partial |
| Multiple audio tracks, background music, sound effects | Multiple tracks from user media. No bundled library | Partial |
| Voice-over recording | None | Missing |
| Loudness measurement | None | Missing |
| Auto-ducking | Per-clip ducking toggle. Speech ranges come from caption cues. Volume ramps apply in preview and export | Present |
| Vocal isolation | None. Apple Speech transcription exists, enhancement does not | Missing |
| Transcription jobs, word-level editing, pause compression | Apple Speech, word editing, filler/pause/retake cleanup with review | Present |
| Transcript search and speakers | No dedicated search UI or speaker tools. Cleanup covers pauses and retakes | Partial |
| Automatic captions, named styles, overlays, SRT | Caption generation, style gallery, burn-in, SRT export | Present |
| Caption translation | None | Missing |
| Motion graphics templates and rendering | Built-in templates and styles, preview, export rendering | Present |
| Motion graphics sandbox and custom templates | No user script or HTML templates | Missing |
| AI generation jobs with progress | Provider protocol and registry exist. Concrete cloud providers are user-configured | Partial |
| Media folders and online search | Media pool with search over imported media. No folders or stock search | Partial |
| MP4, audio, and caption export | Video export, SRT, burn-in, file-size target | Present |
| FCPXML export | Export and import | Present |
| Project import and export | SwiftData projects on disk. No portable project package | Partial |
| Export history and queue | Queue with history and cancellation | Present |
| Hardware-aware H.264 acceleration | AVAssetExportSession uses platform encoding | Present |
| Publishing to social platforms | None | Missing |
| Built-in agent with shared tools | Deterministic parser plus model plan parser, about 45 typed commands | Present |
| Agent skills | No skills system. Agent memory and model settings exist | Missing |
| Proposal-based edits with review | Speech cleanup has a review step. General edit sessions with per-change approval do not exist | Partial |
| External Streamable HTTP MCP | MCP bridge for external agents. See `docs/AGENT_BRIDGE.md` | Present |
| Automatic timeline reviews | Inspection commands describe timeline, media, and transcript. No multi-role review orchestration | Partial |
| Visual geometry such as face-safe captions | None | Missing |
| Local-first projects and BYOK keys | Local SwiftData projects. Provider keys stay user configured | Present |

## OpenFilm

| Capability | EditReady today | Status |
|---|---|---|
| Screening editor. Watch full size, point at anything | Preview player with scrubbing. Agent references can point at clips and selections, but there is no element pointing on the canvas | Partial |
| Edit editor with a full timeline | Timeline, inspector tabs for Chat, Transcript, Graphics, Color, and Speed, title and caption editing, export to NLE formats | Present |
| Canvas planning board | None | Missing |
| Color editor with scopes, wheels, curves, and `.cube` LUTs | Sliders for exposure, contrast, saturation, and temperature, presets, and match-to-clip. No scopes or wheels | Partial |
| Film as `film.html` shots with `frame(t)` | Native AVFoundation composition only | Missing |
| Per-element overrides that survive agent rewrites | Native per-clip properties. No HTML elements or override layer | Missing |
| In-shot element move, scale, rotate, retype, restyle, word animation | Title text, color, and style are editable. No element geometry editing | Partial |
| Clip trim, split, reorder, speed, volume, fades, crop, grade, cutout | Trim, split, reorder, speed, freeze, and grade exist. Volume fades, crop UI, and background cutout do not | Partial |
| Subtitle and voice-over editing | Captions and transcript editing exist. Voice-over recording does not | Partial |
| Shared library of linked folders, music, effects, voices, stickers | User media pool only. No bundled library | Partial |
| Community plugins, skills, assets, examples | MCP bridge exists. No plugin folder standard or marketplace | Missing |
| Live agent and human co-editing on the same film | Agent edits land on the real timeline. The edited clip flashes and the preview refreshes at once | Present |
| Export to Final Cut Pro, Premiere, and DaVinci Resolve | FCPXML interchange | Present |

## Script shots. Can EditReady use them in real time?

OpenFilm shots are web pages. A host serves the shot folder over HTTP,
freezes page clocks at the shot time, calls `frame(t)`, and captures the
viewport. The same `t` must draw the same picture on any machine.

Measured here with a Node prototype of a `frame(t)` scene function:

- 600 frames evaluated in 221 ms. That is 0.37 ms per frame of scene logic.
- Random access returned identical results for identical times.
- Verdict for control logic. Real time is plausible. Determinism holds.

Not measured. Viewport capture cost inside EditReady. EditReady has no
WKWebView shot host today. Snapshot capture at 30 fps for playback, and a
frame-by-frame capture loop for export, remain unproven. Treat script
shots as feasible with one open risk, not as shipped.

If pursued, the native path is one WKWebView host in the Data layer,
serving the shot folder locally, calling `frame(t)` on scrub and playback,
and capturing frames only for export. Native clips keep the AVFoundation
path. Nothing about the current timeline model changes.

## Shipped in the 2026-12-25 pass

- Color correction presets as a Domain registry, exposed in the Color
  inspector and through the agent. The chat prompts "do the cinematic
  color correction for video" and "do color correction to video" now
  perform a real, undoable edit instead of returning the capability list.
- Timeline markers end to end. Domain entity sorted by time, Codable with
  legacy decode, range trim shifting, view model actions, agent commands,
  header button, and ruler diamonds.
- Live agent highlight. A performed agent edit flashes the affected clip
  on the timeline while the preview stays current.

Each item landed with behavior tests in the same change and passed its
targeted suites before the next item started.

## Suggested order for what remains

1. WKWebView shot host prototype with measured capture cost.
2. `.cube` LUT loading on top of the preset registry.
3. Edit-session proposals with per-change approval for the agent.
4. Bundled music and sound-effect library behind the existing media pool.
