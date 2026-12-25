# Agent Bridge

External coding agents (Claude Code, Codex, Cursor, or any shell-capable agent) drive EditReady edits through a local file bridge. No network port is opened.

## How it works

EditReady polls a folder while the editor is open:

- Inbox: `~/Library/Containers/<bundle id>/Data/Library/Application Support/EditReady/Agent Bridge/inbox`
  (outside the sandbox the path is `~/Library/Application Support/EditReady/Agent Bridge/inbox`)
- Outbox: the sibling `outbox` folder. Each response is `<request id>.json`.
- Token: the sibling `token` file (owner-only permissions). Every request must carry it.

Write a request as `<id>.json` into the inbox. EditReady consumes it within about a second, executes it, deletes the request and writes `<id>.json` into the outbox.

## Request format

```json
{
  "token": "<contents of the token file>",
  "confirmed": false,
  "commands": [
    { "type": "splitAtPlayhead" },
    { "type": "trimSelectedLeading", "seconds": 2 }
  ]
}
```

Command types include `removeFillerWords`, `splitAtPlayhead`, `deleteSelectedClip`, `moveSelectedClipLeft`, `moveSelectedClipRight`, `trimSelectedLeading`, `trimSelectedTrailing`, `undo`, `redo`, `showCaptions`, `hideCaptions`, `transcribeSelectedAsset`, `inspectTimeline`, `inspectMedia`, `inspectTranscript`, `seekPlayhead`, `splitAtTime`, `addTitle`, `selectClip`, `addClip`, `addAudio`, `setTitleText`, `setTitleColor`, `setTitleStyle`, `setClipExposure`, `setClipContrast`, `setClipSaturation`, `setClipTemperature`, `resetClipColor`, `applyColorCorrectionPreset`, `markIn`, `markOut`, `clearRange`, `selectAudioClip`, `moveSelectedAudioClip`, `trimSelectedAudioClip`, `createAudioTrack`, `deleteAudioTrack`, `detectScenes`, `matchColorToClip`, `cleanUpSpeech`, `selectMedia`, `removeMedia`, `deleteWord`, `addMarker`, `deleteMarker`, `setClipSpeed`, and `setClipFreezeFrame`. The MCP `tools/list` response is the authoritative surface with schemas for every tool.

`trimSelectedLeading` and `trimSelectedTrailing` take `seconds` between 0 and 30. `setClipSpeed` takes a positive `value` multiplier. `setClipFreezeFrame` takes `frozen` (true freezes on the first frame, false clears it). `applyColorCorrectionPreset` takes `preset` in `balanced`, `cinematic`, `vivid`, `warm`, `cool`, `bright`, or `muted`. Errors surface as skipped outcomes with a plain reason, for example "Select a clip first." or "Speed must be greater than zero."

Destructive or content-changing commands (`removeFillerWords`, `deleteSelectedClip`, the trims) are rejected unless the request sets `"confirmed": true`.

## Response format

```json
{
  "requestID": "my-request",
  "status": "executed",
  "message": "Split at the playhead. Turned captions on.",
  "executedCommands": ["splitAtPlayhead", "showCaptions"],
  "skippedCommands": [
    { "type": "moveSelectedClipLeft", "reason": "Select a clip first." }
  ]
}
```

`executedCommands` lists only the commands that actually ran. A command the editor could not perform appears in `skippedCommands` with its reason, and the `message` repeats the reason in prose. If every command was skipped, `status` is `rejected` instead of `executed`.

`status` is `executed`, `rejected` (bad token, missing confirmation, invalid command) or `failed` (unreadable request).

## Setup per agent

Claude Code, Codex and Cursor all can run shell commands, so the setup is the same snippet, saved by the agent as a scratch script:

```sh
BRIDGE="$HOME/Library/Containers/com.editready.EditReady/Data/Library/Application Support/EditReady/Agent Bridge"
ID="req-$(date +%s)"
TOKEN=$(cat "$BRIDGE/token")
cat > "$BRIDGE/inbox/$ID.json" <<EOF
{"token": "$TOKEN", "commands": [{"type": "splitAtPlayhead"}]}
EOF
while [ ! -f "$BRIDGE/outbox/$ID.json" ]; do sleep 0.5; done
cat "$BRIDGE/outbox/$ID.json"
```

- Claude Code: paste the snippet into a Bash tool call, or save it as `.claude/hooks/agent-bridge.sh`.
- Codex: run it through its shell tool; keep the JSON request in the task prompt.
- Cursor: run it from the terminal panel or an agent terminal command.

The token never leaves the machine. Treat it like a password: agents with read access to the bridge folder can edit the project, which is why destructive commands also require explicit confirmation.
