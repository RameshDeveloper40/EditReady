# EditReady Platform Strategy

How to ship EditReady on macOS, Windows and the browser from one shared core. Companion to `docs/PRD.md` and `docs/FEATURE-COMPARISON.md`.

Status: proposal. Internal details of ChatCut are not public; documented ChatCut behavior is cited as fact, everything else is our engineering judgment.

## Decision

Do not build three separate native editors. Share the core, not the binary:

- One project document format and one agent/MCP command surface.
- Native macOS client (the existing SwiftUI app) as the reference editor.
- One web editor codebase, shipped in the browser and wrapped with Tauri for Windows.
- Go native on Windows only if professional users demand it later.

Rationale: three native codebases triple maintenance and drift. A solo or small team cannot keep macOS, Windows and web parity. Web-first UI plus desktop wrappers gives reach with one UI codebase, while local render stays native where it matters.

## Target architecture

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

## Shared core

### 1. Project document (schema v1)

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

### 2. Agent and MCP protocol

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

## Platform clients

### macOS (exists)

- SwiftUI, SwiftData, AVFoundation, Apple Speech, sandbox with security-scoped bookmarks.
- Clean Architecture + MVVM, composition root, no singletons.
- Remains the reference implementation and the best local render performance.
- First refactor: move the project schema out of Swift-only types into the shared JSON Schema.

### Web (new)

- TypeScript, React or Svelte, HTML canvas timeline.
- Decode with WebCodecs, preview effects with WebGPU, fallback render with FFmpeg.wasm.
- Storage: IndexedDB for the project, OPFS for media cache.
- Collaboration later with Yjs.
- Export: browser render for 1080p; cloud render for 4K or when the browser cannot encode.

### Windows (new)

- Tauri 2 shell hosting the same web editor in WebView2.
- FFmpeg sidecar for local render and proxy generation.
- Native file dialogs and filesystem access through Tauri commands.
- Signed MSIX installer with auto-update.
- Swift core does not ship here; the JSON protocol is the contract.

### Mobile (later)

- PWA of the web editor with touch-friendly timeline first. Native only if retention justifies it.

## Cloud backend (optional until P4)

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

## Render strategy

- One render graph specification: ordered operations (trim, concat, overlay, caption burn, audio mix, effect), serialized as JSON.
- macOS executes it with AVFoundation. Windows and web use FFmpeg. Cloud workers use the same FFmpeg graph.
- Parity is proven by golden projects: fixed inputs, exported checksum or frame-hash comparison per platform.
- Local render is always attempted first. Cloud is a fallback with visible cost.

## Sync and collaboration

- Project document synced as a CRDT (Yjs/Automerge) when online.
- Media synced by content hash; original files upload only with explicit consent.
- Offline edits queue and merge on reconnect; conflicts resolve per field, never whole-file overwrite.
- Desktop keeps bookmarks, web keeps object keys; relink flow covers moved files.

## AI and agent

- Built-in deterministic parser: offline baseline (exists).
- LLM orchestration: tool calling over the MCP tools, memory store, prompt queue, approval cards.
- Keys: user-supplied provider keys in Keychain/Credential Manager, or hosted keys on paid plans.
- Every generation shows an estimate before submit and records actual usage.
- Never fake a generation or an edit: real provider call or explicit error.

## Security and privacy

- Desktop sandbox on macOS, AppContainer on Windows; access only to user-selected files plus bookmarks.
- Secrets in Keychain/Credential Manager, never in UserDefaults or logs.
- OAuth tokens encrypted at rest.
- No media upload without explicit user action.
- Agents get least-privilege tool access; sensitive tools always require confirmation by default.

## Repository layout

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

## Build, CI and release

- macOS: Xcode build, notarized DMG, Sparkle updates.
- Windows: Tauri build, code-signed MSIX, auto-update.
- Web: static build to CDN.
- CI matrix runs schema validation, Swift tests, TS tests, and golden export checks per platform.
- Versioning: the project schema is versioned separately from app versions.

## Testing strategy

- Schema contract tests: Swift and TS both round-trip the same fixture files.
- Timeline/domain tests: mirrored in Swift and TS.
- Golden render tests per platform with frame-hash tolerance.
- MCP tool contract tests: one request/response fixture per tool.
- UI tests: macOS XCUITest, web Playwright.
- Manual checklist for codecs and hardware acceleration.

## Phased plan

| Phase | Deliverable | Effort (guess) |
| --- | --- | --- |
| P0 | macOS editor core (done) | shipped |
| P1 | Shared schema, MCP server, external agents | 1-2 weeks |
| P2 | Web editor MVP: import, timeline, transcript, captions, 1080p export | 4-6 weeks |
| P3 | Windows Tauri shell + local FFmpeg render + installer | 2-3 weeks |
| P4 | Accounts, billing, cloud render, collaboration | 6-10 weeks |
| P5 | Generation providers, publishing, analytics, Skills | ongoing |

Estimates assume one experienced developer and are guesses, not measured.

## Open questions

- Is the primary audience creators (web-first) or professional editors (native-first)?
- Free local-only product with paid cloud, or subscription from day one?
- Do we license codecs or rely on platform-provided encoders?
- Does collaboration matter before generation?

## Risks

- Media parity across platforms (codecs, color, frame timing). Mitigate with FFmpeg as reference renderer and golden tests.
- Cloud cost per render minute and per generation. Keep local-first.
- Scope: ChatCut has years of surface area. Ship the local editor and agent bridge before the cloud.
- Two UI stacks (SwiftUI + web) if macOS stays native forever. Accept until the web editor proves itself.
