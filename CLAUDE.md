# Whisker (tob-scribe)

Local meeting transcription with speaker identification. Records audio, runs on-device ML for transcription + diarization, matches voices to enrolled speakers.

## Quick Orientation

```
tob-scribe/
├── Scribe/              # Native macOS SwiftUI app (menu bar popover)
├── server/              # Python HTTP server (ML + recording + OAuth)
├── scribe.py            # Core ML pipeline (transcription + diarization)
├── Scribe.xcodeproj/    # Xcode project (macOS 14+, sign-to-run-locally)
├── pyproject.toml       # Python deps (senko, parakeet, sounddevice)
└── tests/               # Python tests (pytest)
```

Two processes run: the **Python server** (`127.0.0.1:7331`) handles all ML/audio/OAuth, and the **Swift app** is a menu bar popover that talks to it over HTTP.

## Architecture

```
┌─────────────────────────────┐
│  Swift Menu Bar App         │
│  (NSStatusItem + NSPopover) │
│                             │
│  PopoverView                │
│   ├── MeetingsTab           │
│   ├── VoicesTab             │
│   └── AccountTab            │
│                             │
│  AppState (@Observable)     │
│   ├── health polling (3s)   │
│   ├── recording lifecycle   │
│   └── meeting persistence   │
│                             │
│  ScribeAPI (actor)          │
│   └── URLSession → :7331    │
└──────────┬──────────────────┘
           │ HTTP (13 endpoints)
┌──────────▼──────────────────┐
│  Python Server              │
│  (ThreadingHTTPServer)      │
│                             │
│  handlers.py → routes       │
│  recorder.py → mic capture  │
│  scribe.py   → ML pipeline  │
│  speakers.py → embeddings   │
│  calendar.py → Google OAuth │
└─────────────────────────────┘
```

## Data Flow

### Recording → Transcription

```
User clicks Record
  → Swift: POST /record/start
  → Server: spawns subprocess recording mic to WAV (16kHz mono PCM)
  → Swift: polls health every 3s, updates elapsed timer via RunLoop.main

User clicks Stop
  → Swift: sets stoppingRecording flag (prevents health poll race)
  → Swift: POST /record/stop
  → Server: signals subprocess, returns {wav_path, duration_sec}
  → Swift: creates Meeting (current user as first speaker), saves to disk
  → Swift: POST /transcribe-diarize (uploads WAV, 5min timeout)
  → Server: senko diarization → parakeet transcription → merge + speaker matching
  → Server: returns {segments: [{speaker, text, start, end}], speakers: [...]}
  → Swift: populates meeting segments, saves to disk
```

### Speaker Enrollment

```
User records voice clip (AVAudioRecorder, 16kHz WAV)
  → Swift: POST /speakers (multipart: audio + name metadata)
  → Server: compute_embedding (senko 192-dim) → save to speakers.json
  → Future recordings match new voice via cosine similarity
```

### OAuth (Google Calendar)

```
Swift: GET /calendar/auth-url → opens browser
  → User authorizes → browser hits /oauth/callback?code=...
  → Server: exchanges code → stores tokens + profile in ~/.config/scribe/
  → Swift: polls GET /calendar/status every 2s until connected
  → Swift: GET /calendar/profile → fetches name, email, picture URL
  → Swift: downloads profile image via URLSession (not AsyncImage — sandbox issue)
```

## Server Endpoints

| Method | Path | Purpose |
|--------|------|---------|
| GET | `/health` | Status + recording state + uptime |
| POST | `/record/start` | Start mic recording (subprocess) |
| POST | `/record/stop` | Stop recording, return WAV path |
| GET | `/record/status` | Current recording state |
| POST | `/transcribe` | Audio → text segments (no speakers) |
| POST | `/transcribe-diarize` | Audio → speaker-attributed segments |
| POST | `/compute-embedding` | Audio → 192-dim speaker embedding |
| GET | `/speakers` | List enrolled speaker names |
| POST | `/speakers` | Enroll speaker (multipart audio + name) |
| POST | `/speakers/enroll-embedding` | Enroll from pre-computed embedding |
| DELETE | `/speakers/{name}` | Remove enrolled speaker |
| GET | `/calendar/auth-url` | Google OAuth consent URL |
| GET | `/calendar/status` | Connection status + email |
| GET | `/calendar/profile` | Name, email, picture URL |
| POST | `/calendar/disconnect` | Revoke tokens |
| GET | `/oauth/callback` | Browser redirect (returns HTML) |

## Swift App Deep Dive

### State Management

`AppState` is the single `@Observable` source of truth, injected via `.environment()`:

- **Server state**: `serverOnline`, `recording`, `transcribing`
- **User profile**: `calendarEmail`, `profileName`, `profileImage` (NSImage)
- **Data**: `speakers: [Speaker]`, `meetings: [Meeting]`
- **Settings**: `savePath` (persisted via `@AppStorage`)

Health polling runs every 3s. A `stoppingRecording` flag prevents the health poll from racing with explicit stop calls.

### File Layout

```
Scribe/
├── ScribeApp.swift              # @main, AppDelegate, NSStatusItem, tray icon animation
├── API/
│   └── ScribeAPI.swift          # Actor-isolated URLSession client, all 13+ endpoints
├── Models/
│   ├── AppState.swift           # Central @Observable state, recording lifecycle, persistence
│   ├── Meeting.swift            # Meeting + TranscriptSegment (Codable)
│   └── Speaker.swift            # Speaker model + SpeakersResponse
├── Views/
│   ├── PopoverView.swift        # Tab container, header (logo + record/stop), tab bar
│   ├── MeetingsTab.swift        # NavigationStack list → MeetingDetail
│   ├── MeetingDetail.swift      # Transcript view, speaker assignment Picker, file path
│   ├── VoicesTab.swift          # Speaker list, enrollment form, recording
│   └── AccountTab.swift         # Profile, stats, save location, OAuth
├── ViewModels/
│   ├── MeetingsViewModel.swift  # Speaker assignment, date/duration formatting
│   ├── VoicesViewModel.swift    # Enrollment flow, recording state
│   └── AccountViewModel.swift   # NSOpenPanel for save location
├── Components/
│   ├── AvatarView.swift         # Circle avatar (initials or NSImage), AvatarStack
│   ├── StatBox.swift            # Numeric stat card
│   └── StatusBadge.swift        # Online/offline dot, RecordingBadge with blinking dot
└── Utilities/
    ├── AudioRecorder.swift      # AVAudioRecorder wrapper (16kHz WAV enrollment clips)
    └── AvatarColor.swift        # Deterministic name → color hash, initials extraction
```

### Key Patterns

- **No dock icon**: `LSUIElement = YES` in Info.plist, `NSApp.setActivationPolicy(.accessory)`
- **Popover**: `NSPopover` with `.transient` behavior, anchored to `NSStatusItem.button`
- **Frosted glass**: `NSVisualEffectView` inserted behind popover content
- **Tray animation**: Timer cycles through asset catalog frames (ListeningFrame1-3, WritingFrame1-3)
- **Navigation**: `NavigationStack` with `navigationDestination(for: UUID.self)` — custom back button because popover hides native toolbar
- **Meeting persistence**: JSON file at `{savePath}/meetings.json`, saved on create/transcribe/assign
- **Profile images**: Manual `URLSession.shared.data(from:)` — `AsyncImage` is unreliable outside sandbox
- **Recording race fix**: `stoppingRecording` flag blocks health poll from creating duplicate meetings

### Asset Catalog

Tray icons (22x22, template rendering):
- `TrayIcon` — idle state
- `ListeningFrame1`, `ListeningFrame2`, `ListeningFrame3` — recording animation (250ms)
- `WritingFrame1`, `WritingFrame2`, `WritingFrame3` — transcribing animation (300ms)

## Server Deep Dive

### File Layout

```
server/
├── __init__.py         # Package init, serve() entry point
├── app.py              # ThreadingHTTPServer, request routing, multipart parsing
├── handlers.py         # All endpoint handlers (recording, transcription, speakers, calendar)
├── recorder.py         # Mic recording via sounddevice subprocess
├── speakers.py         # Speaker enrollment storage (~/.config/scribe/speakers.json)
├── calendar.py         # Google OAuth flow, token storage (~/.config/scribe/calendar_tokens.json)
├── embeddings.py       # Senko diarizer + speaker embedding matching
└── types.py            # Shared type definitions
```

### ML Pipeline (`scribe.py`)

1. **Audio prep**: ffmpeg converts any input to 16kHz mono WAV
2. **Diarization**: senko (CoreML on Apple Silicon) → speaker segments with 192-dim centroids
3. **Transcription**: parakeet-mlx (MLX on Apple Silicon) → timestamped text
4. **Merge**: Align diarization segments with transcription segments
5. **Speaker matching**: Cosine similarity between meeting centroids and enrolled embeddings

### Storage Locations

| What | Where |
|------|-------|
| OAuth tokens + profile | `~/.config/scribe/calendar_tokens.json` |
| Enrolled speakers | `~/.config/scribe/speakers.json` |
| Meeting data | `{savePath}/meetings.json` (default `~/Documents/Scribe/`) |
| Recording WAVs | `$TMPDIR/scribe-server/recordings/` |
| Recording PID/state | `$TMPDIR/scribe-server/recorder.pid`, `recorder.json` |

### Running

```bash
uv run scribe-server              # Start server on 127.0.0.1:7331
open Scribe.app                   # Or build from Xcode
```

Requires: macOS 14+, Python 3.13+, Apple Silicon (for CoreML/MLX models).

## Known Gotchas

- **Transcription is synchronous**: The `/transcribe-diarize` endpoint blocks until complete. Long recordings can take 30s+. The Swift client uses a 5-minute timeout.
- **Single-threaded ML**: While transcription runs, the server's ML thread is busy. Health checks still work (ThreadingMixIn) but don't queue multiple transcriptions.
- **OAuth scopes**: If profile picture/name are missing, the user needs to disconnect and reconnect Google Calendar to pick up the `userinfo.profile` scope. The server auto-retries fetching profile data on each `/calendar/profile` call.
- **Recording subprocess**: Recording runs in a detached child process (not a thread) to avoid Python 3.13 GIL issues. Communicates via PID file and signal.
- **AsyncImage broken**: macOS `AsyncImage` doesn't work reliably for non-sandboxed apps. Profile images are fetched manually and stored as `NSImage`.
