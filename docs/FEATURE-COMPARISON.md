# ChatCut vs EditReady

> **Current state notice, 2026-12-25.** The capability inventory below
> predates multi-track timelines, the MCP bridge, generation providers,
> and color presets. It is kept as history. For the supported feature list
> read the [README](../README.md). For the measured comparison against
> OpenChatCut and OpenFilm read [FEATURE-GAPS.md](FEATURE-GAPS.md).

Feature comparison and how each product works. Compiled from https://chatcut.io/ and its published documentation (docs index and full docs, December 2026), plus this repository's code and PRD.

Legend: Supported = works in the product today. Partial = some of the capability exists. Not yet = planned with a linked ticket.

## How ChatCut works

ChatCut is a cloud-first AI video editor with a web app, desktop apps (macOS, Windows, Linux) and agent plugins.

1. You sign in, create a project and upload or generate media. Media lives in ChatCut's cloud, with local media supported in Desktop.
2. You ask the AI agent to edit in plain language, or edit manually on a multi-track timeline (V1, V2... video tracks above A1, A2... audio tracks). The agent reads project context, plans changes and applies them as normal, undoable timeline edits.
3. A transcript with word-level timings backs text-based editing. Deleting words cuts the matching video and audio. A project can hold several timelines in tabs, stacked as a Pancake workspace.
4. AI generation (video, image, motion graphics, voice, music, sound, avatars, lip sync, translation) runs on ChatCut-hosted models, paid with credits per generation.
5. Reusable Skills (100+) package common jobs (speech cleanup, shorts, ads, packaging) into one-click workflows.
6. Output goes to video (MP4 H.264, WebM VP8, ProRes 4444), audio, subtitles (SRT/TXT), transparent graphics or editable NLE projects (.prproj, .drp, .fcpxml, .xml, CapCut/Jianying drafts), or publishes directly to platforms.
7. ChatCut Desktop runs a local MCP server (`chatcut_desktop`) so external coding agents (Claude Code, Codex, Cursor, Antigravity, Hermes, Grok, Manus, Muse) can drive the editor.

## How EditReady works

EditReady is a native, local-first macOS editor built with SwiftUI, SwiftData, AVFoundation and Apple Speech.

1. Import media with the file picker. Access is persisted as security-scoped bookmarks in SwiftData, so the project reopens after relaunch without an account.
2. The media pool lists, searches and manages assets. Adding one appends a clip to the timeline.
3. The timeline is an ordered sequence of clips over one video/audio track. Clips split at the playhead, trim by dragging edges, reorder, and delete. Every mutation is undoable through a 50-step history.
4. Preview is an AVComposition rebuilt from the timeline's source ranges, played through AVPlayer. Seeking, 5-second skips, play/pause and zoom are supported.
5. Speech transcription runs on device with SpeechAnalyzer/SpeechTranscriber. The transcript shows word chips with source time ranges. Deleting a word cuts that source range out of every clip that uses it. Filler words can be removed in one step.
6. Captions are generated from the transcript, overlaid on the viewer, and exported as SRT. Video export can burn captions in through AVVideoComposition.
7. The built-in agent chat interprets prompts with a deterministic local parser and executes real editor commands (fillers, split, delete, move, trim, captions, transcribe, undo/redo). Settings control auto-apply and reply detail. No model or key is required.
8. Export renders the timeline with AVAssetExportSession. EDL export hands the cut to another NLE. Everything works offline; no account, credits or uploads.

Architecture is Clean Architecture plus MVVM: a pure Swift Domain (Timeline, captions, EDL, agent command parsing), Data adapters (SwiftData, AVFoundation, Speech, bookmarks, document export), an `@Observable` Presentation layer, and an App composition root. See `docs/PRD.md` and `AGENTS.md`.

### Capability inventory (researched)

| | ChatCut | EditReady |
| --- | --- | --- |
| Timeline | Multi-track V1/V2 + A1/A2, multiple timelines, pancake stack | One video/audio track, sequential clips |
| Captions | 49 built-in styles, animated, 100+ languages, translation track | Plain overlay cue, SRT export, optional burn-in |
| Transcript | Word-level editing, speakers, pauses, captions | Word-level editing, filler cleanup, caption source |
| Agent | Hosted AI agent plus local MCP server for external agents | Deterministic local command parser, no model required |
| Skills | 100+ marketplace skills | None yet |
| Media library | Music, 516 sound effects, effects, transitions, templates, LUTs | User-imported media only |
| Generation | 21 video/image models, voice, music, SFX, avatars, lip sync, translation | None yet |
| Effects | 104+ curated effects, 46 promo/packaging styles | Caption burn-in only |
| Export | MP4, WebM, ProRes 4444, SRT/TXT, NLE projects, CapCut drafts, publishing | MP4/MOV, SRT, EDL |
| Platforms | Web, macOS, Windows, Linux, agent plugins | macOS |
| Account | Required for cloud; free tier; credits for AI | None; fully local |


## Feature comparison

### Agent and AI workspace

| Capability | ChatCut | EditReady | Notes |
| --- | --- | --- | --- |
| Conversational agent edits the timeline | Supported | Partial | EditReady has a deterministic local command agent, no LLM yet (#25) |
| Model-backed interpretation with your own key | Supported (hosted models) | Not yet | #25, bring-your-own provider key |
| Selection references (clips, regions, times, transcript) | Supported | Not yet | #28 |
| @ mentions of projects and assets | Supported | Not yet | #29 |
| Website/product link ingestion | Supported | Not yet | #30 |
| Reusable characters and products | Supported | Not yet | #31 |
| Agent memory and model settings | Supported | Partial | EditReady persists auto-apply and reply detail settings only (#32) |
| Prompt queue and task controls | Supported | Not yet | #33 |
| Generation approval and auto-allow | Supported | Not yet | #34 |
| Voice library and cloning | Supported | Not yet | #35 |
| Multi-turn project-aware tools | Supported | Partial | Chat is multi-turn; no project inspection tools (#36) |
| External coding agents drive the app | Supported | Not yet | #26, MCP/CLI bridge |

### Editing and media

| Capability | ChatCut | EditReady | Notes |
| --- | --- | --- | --- |
| Media pool | Supported | Supported | EditReady has search, select, add, remove, reveal, thumbnails; no bins |
| Built-in music/SFX/effects/library | Supported | Not yet | #56 |
| Multi-track timeline | Supported | Not yet | Single track today (#37) |
| Multiple timelines per project | Supported | Not yet | #37 |
| Move, trim, split, delete clips | Supported | Supported | Plus reorder, 50-step undo |
| Scene detection split | Supported | Not yet | #39 |
| Export range (In/Out) | Supported | Not yet | #40 |
| Pancake timeline and focus mode | Supported | Not yet | #38 |
| Transcript editing | Supported | Supported | Word cuts and filler cleanup; no speaker/pause tools (#43) |
| Caption styles and animation | Supported | Partial | Overlay and SRT exist; no style gallery (#41) |
| Caption translation track | Supported | Not yet | #42 |
| Voiceover/camera/screen recording | Supported | Not yet | #44 |
| Versions and checkpoints | Supported | Partial | Undo/redo only (#45) |
| Shortcut editor | Supported | Partial | Fixed shortcuts, not editable (#46) |
| Clip inspector (transform, crop, speed, freeze) | Supported | Not yet | #47 |
| Color grading, LUTs, scopes | Supported | Not yet | #48 |
| Effects and transitions library | Supported | Not yet | #49 |
| Stabilization, tracking, face zoom | Supported | Not yet | #50 |
| Smart retouch | Supported | Not yet | #51 |
| Background removal | Supported | Not yet | #52 |
| Proxy playback and relink | Supported | Not yet | #53 |
| Multicam editor | Supported | Not yet | #54 |
| Canvas aspect presets | Supported | Not yet | #55 |
| Audio post (isolation, enhance, ducking) | Supported | Not yet | #57 |
| Project browser / multi-project home | Supported | Not yet | DaVinci-style project window (#58) |

### Generation

| Capability | ChatCut | EditReady | Notes |
| --- | --- | --- | --- |
| Video generation (multi-model) | Supported | Not yet | #10, provider protocol in #9 |
| Image generation | Supported | Not yet | #11 |
| Motion graphics generation | Supported | Not yet | #14 |
| Music and sound effects | Supported | Not yet | #12 |
| Text-to-speech voiceover | Supported | Not yet | #13 |
| Avatars/digital humans | Supported | Not yet | #59 |
| Lip sync | Supported | Not yet | #60 |
| Translation and dubbing | Supported | Not yet | #61 |
| Generation references | Supported | Not yet | #62 |
| Cost estimates and usage history | Supported | Not yet | #63, EditReady uses provider keys, not credits |

### Export, interchange and delivery

| Capability | ChatCut | EditReady | Notes |
| --- | --- | --- | --- |
| Video/audio export | Supported | Supported | Local AVAssetExportSession render |
| Subtitle export | Supported | Supported | SRT |
| Burned-in captions | Supported | Supported | Optional on video export |
| Editable NLE interchange | Supported | Partial | EDL out; FCPXML planned (#16), NLE import #64 |
| Premiere/FCP/Resolve import | Supported | Not yet | #64 |
| CapCut/Jianying drafts | Supported | Not yet | #65 |
| Transparent ProRes 4444 export | Supported | Not yet | #66 |
| Export queue and retries | Supported | Not yet | #67 |
| Target file size export | Supported | Not yet | #68 |
| Local 4K/HDR export | Supported | Partial | Export exists; no resolution options yet |

### Platforms, accounts and distribution

| Capability | ChatCut | EditReady | Notes |
| --- | --- | --- | --- |
| macOS app | Supported | Supported | Native SwiftUI |
| Web app | Supported | Not yet | #74 |
| Windows/Linux | Supported | Not yet | #74 |
| Mobile/touch editing | Supported (web) | Not yet | #74 |
| Accounts, sign up, login | Supported | Not yet | #21, website #20 |
| Subscriptions and credits | Supported | Different | EditReady has no credit meter; paid generation would use user keys |
| Collaboration and invite links | Supported | Not yet | #69 |
| Cloud storage/SMB connectors | Supported | Not yet | #70 |
| Direct publishing and scheduling | Supported | Not yet | #71 |
| Cross-platform analytics | Supported | Not yet | #72 |
| Scheduled agent tasks | Supported | Not yet | #73 |

### Skills

| Capability | ChatCut | EditReady | Notes |
| --- | --- | --- | --- |
| Skills marketplace and My Skills | Supported | Not yet | #77 |
| Speech cleanup (retakes, fillers, pauses) | Supported | Partial | Fillers only (#78) |
| Long video to shorts | Supported | Not yet | #79 |
| Auto screen demo recorder | Supported | Not yet | #80 |
| App promo styles | Supported | Not yet | #81 |
| Explainer styles | Supported | Not yet | #82 |
| Product ad and UGC styles | Supported | Not yet | #83 |
| TV commercial styles | Supported | Not yet | #84 |
| Motion graphics packaging styles | Supported | Not yet | #85 |
| Viral effects | Supported | Not yet | #86 |
| Product photo styles | Supported | Not yet | #87 |
| Recreate a reference video | Supported | Not yet | #88 |
| Apply a skill to an existing project | Supported | Not yet | #89 |

## Tech stack to build a ChatCut-equivalent product

ChatCut's internal stack is not public. The facts below come from its documentation (measured claims about behavior); the stack after them is a recommendation for EditReady (inferred engineering judgment, not a copy of ChatCut).

### What ChatCut's docs establish (facts)

- Surfaces: web app, native Desktop for macOS (Apple Silicon and Intel), Windows x64 and Linux x64, plus agent plugins. Desktop runs a local MCP server named `chatcut_desktop`.
- Web export renders in the browser when possible and falls back to cloud rendering, with MP4 H.264 or WebM VP8 output, 1080p on Free and 4K needing a paid plan and a capable browser.
- Desktop renders locally with resolution, bitrate, range, HDR and ProRes 4444 alpha options, and keeps an export queue with retries.
- Projects, uploads, credits, collaboration, publishing, analytics, scheduled tasks and hosted generation models live in the cloud. Free includes 5 transcription hours; paid plans add recurring credits and monthly transcription hours.
- One editing model spans surfaces: the same timeline can be edited in the browser, on Desktop, or by an external agent through MCP.

The design implication is one shared project document and one command surface, with heavy work (render, generation, transcription) split between the local machine and cloud workers.

### Recommended EditReady stack (inferred)

| Layer | Recommendation | Why |
| --- | --- | --- |
| Project document | Versioned JSON schema, stable UUIDs, CRDT-ready fields; `Codable` in Swift and the same schema in TypeScript | One format shared by macOS, Windows, web and agents |
| Agent command surface | MCP server exposing typed editor tools; `AgentCommand` plans serialized as JSON | Built-in and external agents use the same tools; no private backdoor |
| macOS client | Keep SwiftUI + AVFoundation + Apple Speech (current app) | Native performance, on-device AI, existing CA/MVVM code |
| Web editor | TypeScript + React or Svelte, WebCodecs for decode, WebGPU for preview effects, FFmpeg.wasm for fallback render | The only way to get browser editing; widely supported path |
| Windows client | Tauri shell hosting the shared web editor plus native FFmpeg/Media Foundation render | One UI codebase for web and Windows without giving up local render |
| Media engine | FFmpeg as the cross-platform render/transcode core; AVFoundation on macOS for hardware acceleration; Media Foundation on Windows | Consistent output across platforms, platform acceleration where available |
| Speech | Apple Speech on macOS; whisper.cpp or a cloud ASR provider on Windows/web | Keeps macOS on-device while covering other surfaces |
| Backend API | TypeScript or Go service with PostgreSQL, Redis queues and S3-compatible storage plus CDN | Boring, scalable base for projects, media and jobs |
| Auth | Email magic link plus Google and Apple OAuth; secure token storage (Keychain, Windows Credential Manager) | Matches ChatCut's sign-in shape without copying it |
| Billing | Stripe subscriptions plus a credits ledger and entitlement checks | Supports free tier, paid plans and generation costs |
| Collaboration | Yjs or Automerge CRDT over WebSocket for the project document | Real-time multi-user editing without lock-based conflicts |
| AI gateway | Provider adapters (OpenAI-compatible), job queue, cost estimate before submit, approval cards, user-supplied or hosted keys | Keeps generation pluggable and honest about cost |
| Agent orchestration | LLM tool calling over the MCP tools, memory store, prompt queue | Model-backed agent on top of the deterministic parser |
| Cloud render | Worker pool running the same render graph as local, with progress, retries and export history | Browser and thin clients can export without a fast GPU |
| Publishing | Platform OAuth APIs plus a scheduler | YouTube, TikTok, Instagram, X and Chinese platforms |
| Analytics | Product analytics (PostHog or similar) and OpenTelemetry plus Sentry for diagnostics | Measure activation and catch failures |
| Distribution | Notarized macOS DMG with Sparkle updates; signed Windows installer with an updater; web on a CDN | Users install and update without friction |
| Testing | Golden project fixtures and export checksum comparisons across surfaces; contract tests for MCP tools | Proves the same project renders the same cut everywhere |

### Decision

Do not build three separate native editors. Share the core, not the binary:

- One project document format and one agent/MCP command surface.
- Native macOS client (the existing SwiftUI app) as the reference editor.
- One web editor codebase, shipped in the browser and wrapped with Tauri for Windows.
- Go native on Windows only if professional users demand it later.

Rationale: three native codebases triple maintenance and drift. A small team cannot keep macOS, Windows and web parity. Web-first UI plus desktop wrappers gives reach with one UI codebase, while local render stays native where it matters.

### Target architecture

```
                +----------------------------+
                |      Shared project doc    |
                |  JSON schema + CRDT-ready  |
                +-------------+--------------+
                              |
          +-------------------+-------------------+
          |                   |                   |
   +------v------+     +------v------+     +------v------+
   | macOS client|     |  Web editor |     | Agent / MCP |
   | SwiftUI     |     | TypeScript  |     | tools       |
   | AVFoundation|     | WebCodecs   |     | JSON IR     |
   | Apple Speech|     | FFmpeg.wasm |     |             |
   +------+------+     +------+------+     +------+------+
          |                   |                   |
          +-------------------+-------------------+
                              |
                 +------------v-------------+
                 |  Optional cloud backend  |
                 |  API, storage, queue,    |
                 |  render workers, AI      |
                 +--------------------------+
```

Local-first rule: every client can open, edit and export a project without the cloud. The cloud adds accounts, sync, collaboration, hosted generation and heavy render.

### Shared core

#### Project document (schema v1)

Single versioned JSON document, `schemaVersion` integer, stable UUIDs. Swift `Codable` and TypeScript types generated from one JSON Schema file.

```json
{
  "schemaVersion": 1,
  "projectId": "UUID",
  "name": "My Edit",
  "canvas": { "width": 1920, "height": 1080, "frameRate": 30 },
  "media": [
    {
      "id": "UUID",
      "name": "take-01",
      "kind": "video",
      "duration": 123.4,
      "frameRate": 29.97,
      "source": { "type": "bookmark", "data": "base64" },
      "cloudKey": null,
      "contentHash": "sha256"
    }
  ],
  "timelines": [
    {
      "id": "UUID",
      "name": "Main",
      "tracks": [
        { "id": "UUID", "type": "video", "index": 0 },
        { "id": "UUID", "type": "audio", "index": 0 }
      ],
      "clips": [
        {
          "id": "UUID",
          "trackId": "UUID",
          "mediaId": "UUID",
          "sourceStart": 12.5,
          "sourceDuration": 4.0,
          "timelineStart": 0.0,
          "speed": 1.0,
          "volume": 1.0
        }
      ]
    }
  ],
  "transcripts": { "mediaId": [{ "id": "UUID", "text": "hello", "start": 1.2, "duration": 0.3 }] },
  "captions": [{ "id": "UUID", "text": "hello", "start": 1.2, "duration": 0.3 }],
  "agent": { "autoApplyEdits": true, "detailedReplies": false }
}
```

Rules:

- Media reference is either a desktop security-scoped bookmark or a cloud object key, never both required.
- Every edit is a document mutation with a stable clip ID, so CRDT merges and undo are well defined.
- Derived data (rendered previews, waveforms, thumbnails) is cached outside the document.

#### Agent and MCP protocol

One typed tool surface used by the built-in agent, external coding agents and the web client.

```json
{ "tool": "split_clip", "args": { "timelineId": "UUID", "time": 4.2 } }
```

Minimum tool set:

| Class | Tools |
| --- | --- |
| Read | `get_project`, `list_media`, `get_timeline`, `get_transcript`, `get_captions` |
| Write | `add_media`, `add_clip`, `move_clip`, `trim_clip`, `split_clip`, `delete_clip`, `reorder_clips` |
| Sensitive | `remove_media`, `export_video`, `generate_media`, `publish` |
| AI | `transcribe`, `remove_filler_words`, `apply_skill` |

Rules:

- Sensitive tools require explicit confirmation unless the user enabled auto-allow for that category.
- Every call returns a normal result or a typed error; no silent no-ops.
- The deterministic local parser stays as the offline fallback when no model is configured.
- Responses carry a document version so agents never edit stale state.

### Platform clients

#### macOS (exists)

- SwiftUI, SwiftData, AVFoundation, Apple Speech, sandbox with security-scoped bookmarks.
- Clean Architecture + MVVM, composition root, no singletons.
- Remains the reference implementation and the best local render performance.
- First refactor: move the project schema out of Swift-only types into the shared JSON Schema.

#### Web (new)

- TypeScript, React or Svelte, HTML canvas timeline.
- Decode with WebCodecs, preview effects with WebGPU, fallback render with FFmpeg.wasm.
- Storage: IndexedDB for the project, OPFS for media cache.
- Collaboration later with Yjs.
- Export: browser render for 1080p; cloud render for 4K or when the browser cannot encode.

#### Windows (new)

- Tauri 2 shell hosting the same web editor in WebView2.
- FFmpeg sidecar for local render and proxy generation.
- Native file dialogs and filesystem access through Tauri commands.
- Signed MSIX installer with auto-update.
- Swift core does not ship here; the JSON protocol is the contract.

#### Mobile (later)

- PWA of the web editor with touch-friendly timeline first. Native only if retention justifies it.

### Cloud backend (optional until P4)

| Service | Responsibility | Suggested tech |
| --- | --- | --- |
| API | Auth, projects, media, entitlements | TypeScript (Fastify) or Go, PostgreSQL |
| Object storage | Media and renders | S3-compatible (R2/S3) plus CDN |
| Job queue | Render, generation, transcription | Redis + BullMQ or Temporal |
| Render workers | FFmpeg workers, same render graph as local | Containerized FFmpeg, GPU optional |
| AI gateway | Provider adapters, cost estimates, approvals | OpenAI-compatible adapters, per-provider keys |
| Collab | Real-time project sync | Yjs + WebSocket server |
| Billing | Subscriptions and credits | Stripe |
| Publishing | Platform uploads and scheduling | OAuth per platform, cron scheduler |
| Analytics | Product and platform metrics | PostHog, OpenTelemetry, Sentry |

Data model outline: `users`, `projects` (document JSONB + version), `media_objects`, `render_jobs`, `generation_jobs`, `credit_ledger`, `subscriptions`, `publish_jobs`, `collaborators`.

### Render strategy

- One render graph specification: ordered operations (trim, concat, overlay, caption burn, audio mix, effect), serialized as JSON.
- macOS executes it with AVFoundation. Windows and web use FFmpeg. Cloud workers use the same FFmpeg graph.
- Parity is proven by golden projects: fixed inputs, exported checksum or frame-hash comparison per platform.
- Local render is always attempted first. Cloud is a fallback with visible cost.

### Sync and collaboration

- Project document synced as a CRDT (Yjs/Automerge) when online.
- Media synced by content hash; original files upload only with explicit consent.
- Offline edits queue and merge on reconnect; conflicts resolve per field, never whole-file overwrite.
- Desktop keeps bookmarks, web keeps object keys; relink flow covers moved files.

### AI and agent

- Built-in deterministic parser: offline baseline (exists).
- LLM orchestration: tool calling over the MCP tools, memory store, prompt queue, approval cards.
- Keys: user-supplied provider keys in Keychain/Credential Manager, or hosted keys on paid plans.
- Every generation shows an estimate before submit and records actual usage.
- Never fake a generation or an edit: real provider call or explicit error.

### Security and privacy

- Desktop sandbox on macOS, AppContainer on Windows; access only to user-selected files plus bookmarks.
- Secrets in Keychain/Credential Manager, never in UserDefaults or logs.
- OAuth tokens encrypted at rest.
- No media upload without explicit user action.
- Agents get least-privilege tool access; sensitive tools always require confirmation by default.

### Repository layout

```
EditReady/                Swift macOS app (current)
packages/
  project-schema/         JSON Schema + generated Swift and TS types
  editor-core/            Timeline operations, captions, EDL, agent parser (TS mirror)
  web-editor/             Browser editor UI
  desktop-shell/          Tauri Windows shell
  mcp-server/             Local + hosted MCP tool server
services/
  api/
  render-worker/
  ai-gateway/
docs/
```

The macOS app stays a single Xcode target until a second Swift consumer exists, per the YAGNI rule.

### Build, CI and release

- macOS: Xcode build, notarized DMG, Sparkle updates.
- Windows: Tauri build, code-signed MSIX, auto-update.
- Web: static build to CDN.
- CI matrix runs schema validation, Swift tests, TS tests, and golden export checks per platform.
- Versioning: the project schema is versioned separately from app versions.

### Testing strategy

- Schema contract tests: Swift and TS both round-trip the same fixture files.
- Timeline/domain tests: mirrored in Swift and TS.
- Golden render tests per platform with frame-hash tolerance.
- MCP tool contract tests: one request/response fixture per tool.
- UI tests: macOS XCUITest, web Playwright.
- Manual checklist for codecs and hardware acceleration.

### Phased plan

| Phase | Deliverable | Effort (guess) |
| --- | --- | --- |
| P0 | macOS editor core (done) | shipped |
| P1 | Shared schema, MCP server, external agents | 1-2 weeks |
| P2 | Web editor MVP: import, timeline, transcript, captions, 1080p export | 4-6 weeks |
| P3 | Windows Tauri shell + local FFmpeg render + installer | 2-3 weeks |
| P4 | Accounts, billing, cloud render, collaboration | 6-10 weeks |
| P5 | Generation providers, publishing, analytics, Skills | ongoing |

Estimates assume one experienced developer and are guesses, not measured.

### Open questions

- Is the primary audience creators (web-first) or professional editors (native-first)?
- Free local-only product with paid cloud, or subscription from day one?
- Do we license codecs or rely on platform-provided encoders?
- Does collaboration matter before generation?

### Main risks

- Cross-platform media parity: codecs, color management and frame timing differ per OS. Mitigate with FFmpeg as the reference renderer and golden-file tests.
- Cost: cloud render and hosted generation burn money per minute. Keep local render first, price generation honestly.
- Scope: ChatCut has years of surface area. Ship the local editor + agent bridge first, then web, then Windows.
- Codec licensing: H.264, HEVC and ProRes have different legal constraints per platform.
- Two UI stacks (SwiftUI + web) if macOS stays native forever. Accept until the web editor proves itself.

## Summary

ChatCut is broad: cloud workspace, hosted generation, skills, publishing and account billing. EditReady is narrow and local: import, cut, transcript-clean, caption, export, with an on-device agent and no account or credit system. EditReady's differentiators are offline privacy, native macOS performance, an editable timeline with interchange, and a fully on-device speech pipeline. Its gaps are catalogued as GitHub issues #27-#89, with the roadmap epics in #2-#26.
