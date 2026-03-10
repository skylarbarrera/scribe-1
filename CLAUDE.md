# Whisker

Local meeting transcription with speaker identification. Native macOS menu bar app (Swift/SwiftUI) + Python ML server.

## Project Structure

```
Scribe/           → SwiftUI macOS app (menu bar popover, macOS 14+)
server/           → Python HTTP server on 127.0.0.1:7331 (ML, recording, OAuth)
scribe.py         → Core ML pipeline (senko diarization + parakeet transcription)
Scribe.xcodeproj/ → Xcode project (sign-to-run-locally)
docs/             → Architecture, data flows, API reference
```

## Running

```bash
uv run scribe-server    # Start Python server
# Then build & run Scribe.app from Xcode (or DerivedData)
```

Requires macOS 14+, Python 3.13+, Apple Silicon.

## Key Files

- `Scribe/Models/AppState.swift` — Central `@Observable` state, recording lifecycle, persistence
- `Scribe/API/ScribeAPI.swift` — HTTP client (actor) for all server endpoints
- `Scribe/ScribeApp.swift` — App entry, `NSStatusItem`, tray icon animation
- `server/handlers.py` — All endpoint handlers
- `server/recorder.py` — Mic recording (subprocess)
- `server/calendar.py` — Google OAuth + profile

## Docs

See `docs/` for detailed documentation:
- `docs/architecture.md` — System architecture and component overview
- `docs/data-flows.md` — Recording, transcription, enrollment, OAuth flows
- `docs/api-reference.md` — Server endpoint reference
- `docs/swift-app.md` — Swift app deep dive (state, views, patterns)
- `docs/server.md` — Server deep dive (ML pipeline, storage, gotchas)
